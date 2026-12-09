import 'package:flouka/core/l10n.dart';
import 'package:flouka/data/api/api_client.dart';

/// Pure creator-space rules, ported from the web (`creator-space.ts`,
/// `social.ts`, `paste-url.ts`) so both apps accept the same input.
class CreatorRules {
  /// Same as the API's Creator::REF_PATTERN.
  static final _ref = RegExp(r'^[a-z0-9_.\-]{2,40}$');
  static final _username = RegExp(r'^[A-Za-z0-9._]{1,30}$');

  /// The handle typed in the sign-up form, or null if it cannot be one.
  static String? cleanHandle(String raw) {
    final v = raw.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    return _ref.hasMatch(v) ? v : null;
  }

  static const _accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'î': 'i', 'ï': 'i', 'í': 'i', 'ô': 'o', 'ö': 'o', 'ó': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u',
  };

  static String _slug(String? raw) {
    if (raw == null) return '';
    final plain = raw.toLowerCase().split('').map((c) => _accents[c] ?? c).join();
    return plain
        .replaceAll(RegExp(r'[^a-z0-9]+'), '.')
        .replaceAll(RegExp(r'^\.+|\.+$'), '')
        .replaceAll(RegExp(r'\.{2,}'), '.');
  }

  /// A public handle from the Google name, or from the e-mail without a name.
  static String suggestHandle(String? name, String? email) {
    final fromName = _slug(name);
    if (fromName.length >= 2) return fromName.length > 40 ? fromName.substring(0, 40) : fromName;
    final fromEmail = _slug((email ?? '').split('@').first);
    if (fromEmail.length < 2) return '';
    return fromEmail.length > 40 ? fromEmail.substring(0, 40) : fromEmail;
  }

  static String normalizeSocial(String input) {
    var v = input.trim();
    final m = RegExp(r'(?:instagram\.com|tiktok\.com)/@?([^/?#]+)', caseSensitive: false).firstMatch(v);
    if (m != null) v = m.group(1)!;
    return v.replaceFirst(RegExp(r'^@+'), '');
  }

  static bool isValidSocial(String username) => username.isEmpty || _username.hasMatch(username);

  /// `tiktok.com/@x` is TikTok, `instagram.com/x` is Instagram, `@x` is unknown (Instagram by default).
  static ({String? network, String username}) detectSocial(String input) {
    final t = input.trim();
    final username = normalizeSocial(t);
    if (RegExp(r'tiktok\.com', caseSensitive: false).hasMatch(t)) return (network: 'tiktok', username: username);
    if (RegExp(r'instagram\.com', caseSensitive: false).hasMatch(t)) return (network: 'instagram', username: username);
    return (network: null, username: username);
  }

  /// The link inside a pasted caption or share message.
  static String? extractProductUrl(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final withScheme = RegExp(r'''https?://[^\s<>"']+''', caseSensitive: false).firstMatch(text);
    if (withScheme != null) return withScheme.group(0)!.replaceAll(RegExp(r'[),.;!?]+$'), '');
    final bare = RegExp(r'^(?:www\.)?[a-z0-9][a-z0-9-]*(?:\.[a-z0-9-]+)*\.[a-z]{2,}(?:[/?#]\S*)?$', caseSensitive: false);
    return bare.hasMatch(text) ? text : null;
  }

  static const _reasons = {
    'invalid_url', 'not_partner', 'not_product', 'fetch_failed', 'limit', 'expired', 'rejected', 'selection_full',
  };

  /// The API puts `{reason}` in `data`; a 429 is "too many".
  static String pasteReason(Object error) {
    if (error is ApiException) {
      final payload = error.payload;
      final data = payload is Map ? payload['data'] : null;
      final reason = data is Map ? data['reason'] : null;
      if (reason is String && _reasons.contains(reason)) return reason;
      if (error.status == 429) return 'too_many';
    }
    return 'unknown';
  }

  static String pasteMessage(L10n l, String reason) => switch (reason) {
        'invalid_url' => l.pasteInvalid,
        'not_partner' => l.pasteNotPartner,
        'not_product' => l.pasteNotProduct,
        'fetch_failed' => l.pasteFetchFailed,
        'limit' => l.pasteLimit,
        'expired' => l.pasteExpired,
        'rejected' => l.pasteRejected,
        'selection_full' => l.pasteFull,
        'too_many' => l.pasteTooMany,
        _ => l.pasteGeneric,
      };
}
