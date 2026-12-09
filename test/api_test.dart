import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flouka/data/api/api_client.dart';
import 'package:flouka/data/categories.dart';
import 'package:flouka/data/photos.dart';
import 'package:flouka/data/repository.dart';

/// Real answers from api.flouka.app, captured 2026-12-09.
String fixture(String name) => File('test/fixtures/$name.json').readAsStringSync();

http.Response ok(String body) =>
    http.Response.bytes(utf8.encode(body), 200, headers: {'content-type': 'application/json'});

/// Routes `/api/<path>` to a fixture and records every request.
class FakeApi {
  final requests = <http.Request>[];
  final Map<String, http.Response Function(http.Request)> routes = {};

  late final client = MockClient((req) async {
    requests.add(req);
    final path = req.url.path.replaceFirst('/api/', '');
    final route = routes[path];
    if (route != null) return route(req);
    for (final f in ['get_settings', 'get_creators', 'get_categories', 'get_stores', 'get_products', 'get_product_details', 'get_store_details']) {
      if (path == f) return ok(fixture(f));
    }
    if (path.startsWith('shop/')) return ok(fixture('shop'));
    return http.Response('{"data":null,"message":"Not found","code":404}', 404);
  });

  ApiRepository repo({TokenStore? tokens}) => ApiRepository(
        ApiClient(base: 'https://api.flouka.app', tokens: tokens ?? MemoryTokenStore(), httpClient: client, lang: () => 'fr'),
        lang: () => 'fr',
      );
}

void main() {
  group('ApiClient', () {
    test('both base spellings reach /api/', () {
      expect(ApiClient.normalizeBase('https://api.flouka.app'), 'https://api.flouka.app/api/');
      expect(ApiClient.normalizeBase('https://api.flouka.app/api/'), 'https://api.flouka.app/api/');
    });

    test('lists are form-encoded the way Laravel reads them', () {
      expect(ApiClient.encodeForm({'product_ids': [3, 1], 'outbound': true, 'skip': null}),
          {'product_ids[0]': '3', 'product_ids[1]': '1', 'outbound': '1'});
    });

    test('sends lang and the Bearer token', () async {
      final api = FakeApi();
      await api.repo(tokens: MemoryTokenStore('jwt-1')).selection().catchError((_) => <Never>[]);
      final req = api.requests.single;
      expect(req.headers['lang'], 'fr');
      expect(req.headers['Authorization'], 'Bearer jwt-1');
      expect(req.url.toString(), 'https://api.flouka.app/api/user/get_my_selection');
    });

    test('a 401 refreshes the token once and replays the call', () async {
      final api = FakeApi();
      var calls = 0;
      api.routes['user/get_my_selection'] = (req) {
        calls++;
        return req.headers['Authorization'] == 'Bearer fresh'
            ? ok('{"data":[],"message":"success","code":200}')
            : http.Response('{"data":null,"message":"Unauthenticated","code":401}', 401);
      };
      api.routes['refresh_token'] = (req) {
        expect(req.bodyFields['token'], 'stale');
        return ok('{"data":"fresh","code":200}');
      };
      final tokens = MemoryTokenStore('stale');
      expect(await api.repo(tokens: tokens).selection(), isEmpty);
      expect(calls, 2);
      expect(tokens.token, 'fresh');
    });

    test('a refused refresh ends the session', () async {
      final api = FakeApi();
      api.routes['user/get_profile'] = (_) => http.Response('{"code":401}', 401);
      api.routes['refresh_token'] = (_) => http.Response('{"data":null,"code":401}', 401);
      final tokens = MemoryTokenStore('stale');
      expect(await api.repo(tokens: tokens).profile(), isNull);
      expect(tokens.token, isNull);
    });

    test('an envelope code other than 200 is an error with the server message', () async {
      final api = FakeApi();
      api.routes['user/check_email_code'] = (_) => ok('{"data":null,"message":{"code":["Code invalide"]},"code":422}');
      expect(
        () => api.repo().checkEmailCode('a@b.tn', '000000'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Code invalide').having((e) => e.code, 'code', 422)),
      );
    });
  });

  group('public catalog from live payloads', () {
    test('a creator shop keeps the order, the signed /go links and the collections', () async {
      final shop = (await FakeApi().repo().shop('yasmine.tn'))!;
      final raw = jsonDecode(fixture('shop'))['data'] as Map;
      expect(shop.creator.handle, raw['handle']);
      expect(shop.products.map((p) => p.id), [for (final p in raw['products'] as List) p['id']]);
      final first = shop.products.first;
      expect(first.redirectUrl.toString(), contains('/go/${raw['handle']}/${first.id}/'));
      expect(first.priceDt, isNotEmpty);
      expect(first.brandName, 'Maison Bayu');
      expect(first.image, contains('.webp'));
      for (final c in shop.collections) {
        expect(shop.productsFor(c), isNotEmpty);
      }
    });

    test('the seeded demo portrait is not shown: the shop uses initials', () async {
      final shop = (await FakeApi().repo().shop('yasmine.tn'))!;
      expect(shop.creator.photo, isEmpty);
      expect(FkPhotos.initials(shop.creator.nameFr, shop.creator.handle), isNotEmpty);
    });

    test('home reads creators, brands and products', () async {
      final home = await FakeApi().repo().home();
      expect(home.creators, isNotEmpty);
      expect(home.brands.map((b) => b.nameFr), containsAll(['Maison Bayu', 'Ktita']));
      expect(home.brands.first.redirectUrl.toString(), contains('/go/flouka/store/'));
      expect(home.products.first.categoryName, isNotEmpty);
    });

    test('product details need the product_id and a point', () async {
      final api = FakeApi();
      final p = await api.repo().product('1');
      expect(p, isNotNull);
      final body = api.requests.firstWhere((r) => r.url.path.endsWith('get_product_details')).bodyFields;
      expect(body['product_id'], '1');
      expect(body.keys, containsAll(['lat', 'lng']));
    });

    test('a missing product (data: "") is null, not a crash', () async {
      final api = FakeApi();
      api.routes['get_product_details'] = (_) => ok('{"data":"","message":"Le produit n\'existe pas","code":200}');
      expect(await api.repo().product('999'), isNull);
    });

    test('an unknown shop is null', () async {
      final api = FakeApi();
      api.routes['shop/nobody'] = (_) => http.Response('{"data":null,"code":404}', 404);
      expect(await api.repo().shop('nobody'), isNull);
    });

    test('opened from a creator, the product carries that creator\'s signed link (commission)', () async {
      final api = FakeApi();
      final shopRaw = jsonDecode(fixture('shop'))['data'] as Map;
      final handle = shopRaw['handle'] as String;
      final listed = (shopRaw['products'] as List).first as Map;
      api.routes['get_product_details'] = (_) {
        final d = jsonDecode(fixture('get_product_details')) as Map;
        (d['data'] as Map)
          ..['id'] = listed['id']
          ..['redirect_url'] = 'https://api.flouka.app/go/flouka/${listed['id']}/marketplace';
        return ok(jsonEncode(d));
      };
      final repo = api.repo();
      final plain = await repo.product('${listed['id']}');
      expect(plain!.redirectUrl.toString(), contains('/go/flouka/'));
      final credited = await repo.product('${listed['id']}', creator: handle);
      expect(credited!.redirectUrl.toString(), listed['redirect_url']);
      expect(credited.redirectUrl.toString(), contains('/go/$handle/'));
    });

    test('a creator who does not list the product leaves the marketplace link', () async {
      final api = FakeApi();
      api.routes['get_product_details'] = (_) {
        final d = jsonDecode(fixture('get_product_details')) as Map;
        (d['data'] as Map)
          ..['id'] = 987654
          ..['redirect_url'] = 'https://api.flouka.app/go/flouka/987654/marketplace';
        return ok(jsonEncode(d));
      };
      final p = await api.repo().product('987654', creator: 'yasmine');
      expect(p!.redirectUrl.toString(), contains('/go/flouka/987654/'));
    });

    test('a product with a signed link is never logged twice', () async {
      final api = FakeApi();
      final repo = api.repo();
      final p = (await repo.shop('yasmine.tn'))!.products.first;
      await repo.logOutbound(p, creatorHandle: 'yasmine');
      expect(api.requests.where((r) => r.url.path.endsWith('track_click')), isEmpty);
    });
  });

  group('editorial categories (web parity)', () {
    test('mixed brand collections are split by title', () {
      final bougies = FkCategories.find('bougies')!;
      final brumes = FkCategories.find('brumes')!;
      expect(FkCategories.contains(bougies, categoryName: 'Outlet', title: 'Bougie Vanille'), isTrue);
      expect(FkCategories.contains(brumes, categoryName: 'Outlet', title: 'Bougie Vanille'), isFalse);
      expect(FkCategories.contains(brumes, categoryName: "Brume d’ambiance", title: 'Brume D’ambiance Orange'), isTrue);
    });

    test('a universe is the union of its sub-categories', () {
      final maison = FkCategories.find('maison')!;
      expect(FkCategories.contains(maison, categoryName: 'Couette', title: 'Couette premium'), isTrue);
      expect(FkCategories.contains(FkCategories.find('mode')!, categoryName: 'Couette', title: 'x'), isFalse);
    });
  });

  group('portraits (web parity)', () {
    test('Google photos are asked in 800px, default letters are dropped', () {
      expect(FkPhotos.usablePortrait('https://lh3.googleusercontent.com/a/abc=s96-c'),
          'https://lh3.googleusercontent.com/a/abc=s800-c');
      expect(FkPhotos.usablePortrait('https://lh3.googleusercontent.com/a/default-user=s96-c'), '');
      expect(FkPhotos.usablePortrait('https://api.flouka.app/storage/media/creators/x-demo-avatar/512.webp'), '');
    });

    test('initials come from the name, then the handle', () {
      expect(FkPhotos.initials('Yasmine Ben Ali'), 'YB');
      expect(FkPhotos.initials('', 'nour.demo'), 'ND');
      expect(FkPhotos.initials(null, null), 'F');
    });
  });
}
