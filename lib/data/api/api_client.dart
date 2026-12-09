import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// An API answer that is not a success: HTTP error, or an envelope whose
/// `code` is not 200. Mirrors `ApiError` on the web.
class ApiException implements Exception {
  ApiException(this.message, {this.status, this.code, this.payload});

  final String message;
  final int? status;
  final int? code;
  final Object? payload;

  bool get isUnauthorized => status == 401 || code == 401;
  bool get isNotFound => status == 404 || code == 404;

  @override
  String toString() => 'ApiException($status/$code): $message';
}

/// Where the shopper's JWT lives between launches.
abstract class TokenStore {
  Future<String?> read();
  Future<void> write(String? token);
}

class PrefsTokenStore implements TokenStore {
  const PrefsTokenStore([this.key = 'flouka_token']);

  /// `flouka_token` for the shopper, `flouka_vendor_token` for the brand.
  final String key;

  @override
  Future<String?> read() async => (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String? token) async {
    final prefs = await SharedPreferences.getInstance();
    if (token == null || token.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, token);
    }
  }
}

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.token]);
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String? value) async => token = value;
}

/// A file sent with a multipart request (creator photo, product photo).
class ApiFile {
  const ApiFile(this.field, this.bytes, this.filename);
  final String field;
  final List<int> bytes;
  final String filename;
}

/// Talks to the Laravel API the same way the web client does: `lang` header,
/// Bearer token, form-encoded bodies, `{data, message, code}` envelopes, and
/// one token refresh on a 401.
class ApiClient {
  ApiClient({
    required String base,
    required this.tokens,
    http.Client? httpClient,
    String Function()? lang,
    this.refreshable = true,
  })  : base = normalizeBase(base),
        _http = httpClient ?? http.Client(),
        _lang = lang ?? (() => 'fr');

  final String base;
  final TokenStore tokens;
  /// Shopper tokens are refreshed on a 401; brand (vendor) sessions just end.
  final bool refreshable;
  final http.Client _http;
  final String Function() _lang;

  /// `https://api.flouka.app` and `https://api.flouka.app/api/` both become
  /// `https://api.flouka.app/api/`.
  static String normalizeBase(String raw) {
    var b = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (b.isEmpty) return '';
    if (!b.endsWith('/api')) b = '$b/api';
    return '$b/';
  }

  Uri _uri(String path, [Map<String, Object?>? query]) {
    final uri = Uri.parse(base).resolve(path.replaceFirst(RegExp(r'^/'), ''));
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: {
      for (final e in query.entries)
        if (e.value != null) e.key: '${e.value}',
    });
  }

  Future<Map<String, String>> _headers(bool auth) async {
    final headers = {'Accept': 'application/json', 'lang': _lang()};
    if (auth) {
      final token = await tokens.read();
      if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Laravel reads `ids[0]=1&ids[1]=2` and `item[key]=v` as arrays.
  static Map<String, String> encodeForm(Map<String, Object?> body) {
    final out = <String, String>{};
    void put(String key, Object? value) {
      if (value == null) return;
      if (value is List) {
        for (var i = 0; i < value.length; i++) {
          put('$key[$i]', value[i]);
        }
      } else if (value is Map) {
        value.forEach((k, v) => put('$key[$k]', v));
      } else if (value is bool) {
        out[key] = value ? '1' : '0';
      } else {
        out[key] = '$value';
      }
    }

    body.forEach(put);
    return out;
  }

  Future<Object?> get(String path, {Map<String, Object?>? query, bool auth = true}) async =>
      (await _send(() async => _http.get(_uri(path, query), headers: await _headers(auth)), auth, path))['data'];

  Future<Object?> post(String path, {Map<String, Object?> body = const {}, bool auth = true}) async =>
      (await postEnvelope(path, body: body, auth: auth))['data'];

  /// The whole answer, for lists that also send `pages_count` and `total`.
  Future<Map<String, Object?>> postEnvelope(String path, {Map<String, Object?> body = const {}, bool auth = true}) =>
      _send(
        () async => _http.post(_uri(path), headers: await _headers(auth), body: encodeForm(body)),
        auth,
        path,
      );

  Future<Object?> multipart(
    String path, {
    Map<String, Object?> fields = const {},
    List<ApiFile> files = const [],
  }) async =>
      (await _send(() async {
        final req = http.MultipartRequest('POST', _uri(path))
          ..headers.addAll(await _headers(true))
          ..fields.addAll(encodeForm(fields));
        for (final f in files) {
          req.files.add(http.MultipartFile.fromBytes(f.field, f.bytes, filename: f.filename));
        }
        return http.Response.fromStream(await _http.send(req));
      }, true, path))['data'];

  Future<Map<String, Object?>> _send(Future<http.Response> Function() call, bool auth, String path) async {
    var res = await call();
    var json = _decode(res);
    if (auth && !refreshable && _unauthorized(res, json)) await tokens.write(null);
    final canRetry = auth && refreshable && !path.contains('refresh_token');
    if (canRetry && _unauthorized(res, json) && await _refresh()) {
      res = await call();
      json = _decode(res);
    }
    final code = json?['code'];
    final okHttp = res.statusCode == 200 || res.statusCode == 201;
    final okCode = code == null || code == 200;
    if (json == null || !okHttp || !okCode) {
      throw ApiException(
        parseMessage(json?['message']),
        status: res.statusCode,
        code: code is int ? code : int.tryParse('$code'),
        payload: json,
      );
    }
    return json;
  }

  static bool _unauthorized(http.Response res, Map<String, Object?>? json) =>
      res.statusCode == 401 || '${json?['code']}' == '401';

  static Map<String, Object?>? _decode(http.Response res) {
    try {
      final v = jsonDecode(utf8.decode(res.bodyBytes));
      return v is Map<String, Object?> ? v : null;
    } catch (_) {
      return null;
    }
  }

  /// Laravel sends a string, or `{field: [messages]}` for validation errors.
  static String parseMessage(Object? message) {
    if (message is String && message.isNotEmpty) return message;
    if (message is Map) {
      for (final v in message.values) {
        if (v is List && v.isNotEmpty) return '${v.first}';
        if (v is String && v.isNotEmpty) return v;
      }
    }
    if (message is List && message.isNotEmpty) return '${message.first}';
    return 'Server Error';
  }

  Future<bool> _refresh() async {
    final current = await tokens.read();
    if (current == null || current.isEmpty) return false;
    try {
      final res = await _http.post(
        _uri('refresh_token'),
        headers: {'Accept': 'application/json', 'lang': _lang()},
        body: {'token': current},
      );
      final data = _decode(res)?['data'];
      final next = data is String ? data : (data is Map ? data['token'] : null);
      if (next is String && next.isNotEmpty) {
        await tokens.write(next);
        return true;
      }
    } catch (_) {
      // Offline: keep the session, the next call can try again.
      return false;
    }
    // The server refused the token: the session is over.
    await tokens.write(null);
    return false;
  }
}
