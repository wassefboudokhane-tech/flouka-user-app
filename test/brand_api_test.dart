import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flouka/data/api/api_client.dart';
import 'package:flouka/data/brand_repository.dart';

http.Response ok(Object? data, {String message = 'success'}) => http.Response.bytes(
      utf8.encode(jsonEncode({'data': data, 'message': message, 'code': 200})),
      200,
      headers: {'content-type': 'application/json'},
    );

void main() {
  late List<http.BaseRequest> requests;
  late Map<String, http.Response Function(http.Request)> routes;
  late MemoryTokenStore tokens;
  late ApiBrandRepository repo;

  setUp(() {
    requests = [];
    routes = {};
    tokens = MemoryTokenStore();
    final client = MockClient((req) async {
      requests.add(req);
      final path = req.url.path.replaceFirst('/api/', '');
      return routes[path]?.call(req) ?? http.Response('{"data":null,"code":404}', 404);
    });
    repo = ApiBrandRepository(
      ApiClient(base: 'https://api.flouka.app', tokens: tokens, httpClient: client, lang: () => 'fr', refreshable: false),
      lang: () => 'fr',
    );
  });

  test('login keeps the vendor token, with phone digits only', () async {
    routes['vendor/login'] = (req) {
      expect(req.bodyFields['phone'], '21629990001');
      expect(req.bodyFields['token'], '123');
      return ok({'id': 1, 'token': 'vendor-jwt'});
    };
    await repo.login('+216 29 990 001', 'secret123');
    expect(tokens.token, 'vendor-jwt');
    expect(await repo.signedIn, isTrue);
  });

  test('a blocked brand answers 200 without a token: the reason is shown', () async {
    routes['vendor/login'] = (_) => ok('', message: 'Ce compte est bloqué');
    await expectLater(repo.login('29990001', 'x'), throwsA(isA<ApiException>().having((e) => e.message, 'm', 'Ce compte est bloqué')));
    expect(tokens.token, isNull);
  });

  test('e-mail code sign-in goes to the vendor routes', () async {
    routes['vendor/send_email_code'] = (req) {
      expect(req.bodyFields, {'email': 'contact@brand.tn', 'lang': 'fr'});
      return ok(null);
    };
    routes['vendor/check_email_code'] = (req) {
      expect(req.bodyFields['code'], '123456');
      return ok({'id': 3, 'token': 'code-jwt'});
    };
    await repo.sendEmailCode(' Contact@Brand.tn ', 'fr');
    await repo.checkEmailCode('contact@brand.tn', '123456');
    expect(tokens.token, 'code-jwt');
  });

  test('no mailer in production is a 503 the screen can explain', () async {
    routes['vendor/send_email_code'] = (_) => http.Response('{"data":null,"message":"Une erreur est survenue","code":503}', 503);
    await expectLater(repo.sendEmailCode('a@b.tn', 'fr'), throwsA(isA<ApiException>().having((e) => e.status, 's', 503)));
  });

  test('a 401 ends the vendor session (no shopper refresh)', () async {
    tokens.token = 'old';
    routes['vendor/get_brand_shop'] = (_) => http.Response('{"code":401}', 401);
    await expectLater(repo.shop(), throwsA(isA<ApiException>()));
    expect(tokens.token, isNull);
    expect(requests.where((r) => r.url.path.contains('refresh_token')), isEmpty);
  });

  test('a new product is sent as multipart with images[0]', () async {
    tokens.token = 'jwt';
    late http.Request seen;
    final client = MockClient((req) async {
      seen = req;
      return ok({'id': 9});
    });
    final r = ApiBrandRepository(
      ApiClient(base: 'https://api.flouka.app', tokens: tokens, httpClient: client, refreshable: false),
      lang: () => 'fr',
    );
    await r.createProduct(const BrandProductInput(
      title: ' Bougie ',
      price: '45.5',
      categoryId: 3,
      sourceUrl: 'https://brand.tn/bougie',
      image: [1, 2, 3],
      imageName: 'b.jpg',
    ));
    expect(seen.url.path, '/api/vendor/create_product');
    expect(seen.headers['content-type'], startsWith('multipart/form-data'));
    final body = latin1.decode(seen.bodyBytes);
    expect(body, contains('name="images[0]"; filename="b.jpg"'));
    expect(body, contains('name="title"\r\n\r\nBougie'));
    expect(body, contains('name="category_id"\r\n\r\n3'));
    expect(seen.headers['Authorization'], 'Bearer jwt');
  });

  test('approving a creator sends the commission; rejecting does not', () async {
    tokens.token = 'jwt';
    final bodies = <Map<String, String>>[];
    routes['vendor/review_creator_product'] = (req) {
      bodies.add(req.bodyFields);
      return ok([
        {'id': 5, 'status': 'approved', 'commission_percentage': 12, 'product': {'title': 'Bougie'}, 'creator': {'name': 'Nour', 'handle': 'nour'}},
      ]);
    };
    final next = await repo.reviewRequest(5, approve: true, rate: 12);
    await repo.reviewRequest(6, approve: false);
    expect(bodies[0], {'id': '5', 'decision': 'approve', 'commission_percentage': '12.0'});
    expect(bodies[1], {'id': '6', 'decision': 'reject'});
    expect(next.single.rate, 12);
  });
}
