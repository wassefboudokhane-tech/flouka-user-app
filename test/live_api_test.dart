import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flouka/data/api/api_client.dart';
import 'package:flouka/data/repository.dart';

/// Read-only checks against the real API: `LIVE_API=https://api.flouka.app flutter test test/live_api_test.dart`.
void main() {
  final base = Platform.environment['LIVE_API'] ?? '';
  if (base.isEmpty) {
    test('live API checks opt-in via LIVE_API', () {});
    return;
  }
  late ApiRepository repo;
  setUpAll(() {
    // flutter_test answers every HTTP call with a 400 mock: this test wants the network.
    HttpOverrides.global = null;
    repo = ApiRepository(ApiClient(base: base, tokens: MemoryTokenStore(), lang: () => 'fr'), lang: () => 'fr');
  });

  test('home', () async {
    final home = await repo.home();
    expect(home.creators, isNotEmpty);
    expect(home.brands, isNotEmpty);
    expect(home.products, isNotEmpty);
    expect(home.products.every((p) => p.image.startsWith('https://')), isTrue);
  });

  test('every home creator has a shop, and the product page credits them', () async {
    for (final c in (await repo.home()).creators) {
      final shop = await repo.shop(c.instagram.isNotEmpty ? c.instagram : c.handle);
      expect(shop, isNotNull, reason: c.handle);
      if (shop!.products.isEmpty) continue;
      final listed = shop.products.first;
      expect(listed.redirectUrl.toString(), contains('/go/${shop.creator.handle}/${listed.id}/'));
      final page = await repo.product(listed.slug, creator: shop.creator.handle);
      expect(page!.redirectUrl, listed.redirectUrl);
      final plain = await repo.product(listed.slug);
      expect(plain, isNotNull);
    }
  });

  test('brands', () async {
    for (final b in (await repo.home()).brands) {
      final page = await repo.brand(b.slug);
      expect(page, isNotNull, reason: b.slug);
      expect(page!.products, isNotEmpty, reason: b.nameFr);
      expect(page.brand.redirectUrl.toString(), contains('/go/'));
    }
  });

  test('categories count the catalog like the website', () async {
    final counts = await repo.categoryCounts();
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    expect(total, greaterThan(0));
    expect(counts['bougies'], greaterThan(0));
    expect(counts['mode'], 0);
  });

  test('search', () async {
    final hit = await repo.search('bougie');
    expect(hit.products, isNotEmpty);
    expect((await repo.search('ktita')).brands, isNotEmpty);
  });

  test('unknown pages are null, not errors', () async {
    expect(await repo.shop('nobody-at-all-xyz'), isNull);
    expect(await repo.product('99999999'), isNull);
    expect(await repo.brand('99999999'), isNull);
  });
}
