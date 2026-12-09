import 'package:intl/intl.dart';
import 'package:flouka/data/models.dart';
import 'package:flouka/data/photos.dart';

/// JSON from the Laravel API to the app's models. The API already answers in
/// the language sent in the `lang` header, so one text fills both FR and AR.
/// Follows the web's `public-shop.ts` and the API's ShopContractTest.
class FkMap {
  static String str(Object? v) => v == null ? '' : '$v'.trim();
  static int? integer(Object? v) => v is int ? v : int.tryParse(str(v));
  static num? number(Object? v) => v is num ? v : num.tryParse(str(v));
  static Map map(Object? v) => v is Map ? v : const {};
  static List list(Object? v) => v is List ? v : const [];

  static Uri? httpUrl(Object? v) {
    final uri = Uri.tryParse(str(v));
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) return null;
    return uri;
  }

  /// Whole dinars, like the web's `formatPrice` (maximumFractionDigits: 0).
  static String price(Object? v) {
    final n = number(v);
    if (n == null) return '';
    return NumberFormat.decimalPattern('fr').format(n.round()).replaceAll(' ', ' ');
  }

  /// A category arrives as a string, `{name}`, or a `{fr, en, ar}` map.
  static String categoryName(Object? v, String lang) {
    if (v == null) return '';
    if (v is String || v is num) return '$v';
    if (v is Map) {
      if (v.containsKey('name')) {
        final named = categoryName(v['name'], lang);
        if (named.isNotEmpty) return named;
      }
      for (final key in [lang, 'fr', 'en', 'ar']) {
        final t = v[key];
        if (t is String && t.isNotEmpty) return t;
      }
    }
    return '';
  }

  static Creator creator(Map raw) {
    final name = str(raw['name']);
    final bio = str(raw['bio']).isNotEmpty ? str(raw['bio']) : str(raw['niche']);
    return Creator(
      id: integer(raw['id']),
      handle: str(raw['handle']),
      nameFr: name,
      nameAr: name,
      taglineFr: bio,
      taglineAr: bio,
      photo: FkPhotos.avatar(raw),
      productCount: integer(raw['products_count']) ?? list(raw['products']).length,
      instagram: str(raw['instagram']),
      tiktok: str(raw['tiktok']),
      status: str(raw['status']).isEmpty ? 'approved' : str(raw['status']),
      verified: raw['verified'] == true || raw['is_verified'] == true,
    );
  }

  /// [categories] maps category ids to names for lists that only send `category_id`.
  static Product product(Map raw, String lang, [Map<int, String> categories = const {}]) {
    final store = map(raw['store']);
    final vendor = map(store['vendor']);
    final brandName = [raw['brand'], store['name'], vendor['name']]
        .map(str)
        .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    final source = httpUrl(raw['source_url']) ?? httpUrl(raw['website']) ?? httpUrl(store['website']);
    final title = str(raw['title']);
    final desc = str(raw['description']);
    final amount = raw['offer_price'] ?? raw['final_price'] ?? raw['price'];
    final linkDead = raw['link_dead'] == true;
    final id = integer(raw['id']);
    return Product(
      id: id,
      slug: '${id ?? ''}',
      titleFr: title,
      titleAr: title,
      descFr: desc,
      descAr: desc,
      image: FkPhotos.product(raw),
      brandSlug: str(store['id']),
      brandName: brandName,
      priceDt: price(amount),
      sourceUrl: source ?? Uri(),
      redirectUrl: httpUrl(raw['redirect_url']),
      linkDead: linkDead,
      available: !linkDead && (httpUrl(raw['redirect_url']) != null || source != null),
      promoCode: str(raw['promo_code']),
      promoLabel: str(raw['promo_label']),
      collectionSlug: str(raw['collection_slug']),
      favorite: raw['is_favorite'] == true,
      categoryName: categoryName(raw['category'], lang).isNotEmpty
          ? categoryName(raw['category'], lang)
          : categories[integer(raw['category_id'])] ?? '',
    );
  }

  static Brand brand(Map raw) {
    final vendor = map(raw['vendor']);
    final name = str(raw['name']).isNotEmpty ? str(raw['name']) : str(vendor['name']);
    final site = httpUrl(raw['website']);
    final logo = [raw['logo'], vendor['logo'], raw['image']].map(str).firstWhere((s) => s.isNotEmpty, orElse: () => '');
    final city = str(raw['address']);
    return Brand(
      slug: str(raw['id']),
      nameFr: name,
      nameAr: name,
      categoryFr: '',
      categoryAr: '',
      city: city,
      site: site ?? Uri(),
      partner: site != null || httpUrl(raw['redirect_url']) != null,
      letter: FkPhotos.initials(name).substring(0, 1),
      logo: httpUrl(logo) != null ? logo : '',
      cover: [raw['cover'], vendor['cover']].map(str).firstWhere((s) => s.isNotEmpty, orElse: () => ''),
      bio: str(vendor['bio']),
      redirectUrl: httpUrl(raw['redirect_url']),
      productCount: integer(raw['products_count']) ?? integer(vendor['products_count']) ?? 0,
    );
  }

  /// A creator shop (`/shop/{handle}` or `get_creator`).
  static Shop shop(Map raw, String lang) {
    final creator = FkMap.creator(raw);
    final products = [for (final p in list(raw['products'])) if (p is Map) product(p, lang)];
    final byId = {for (final p in products) p.slug: p};
    final collections = <Collection>[];
    for (final c in list(raw['collections'])) {
      if (c is! Map) continue;
      final slug = str(c['slug']);
      final ids = <String>{
        for (final id in list(c['product_ids'])) '$id',
        for (final p in list(c['products'])) if (p is Map) str(p['id']),
        for (final p in products) if (p.collectionSlug == slug && slug.isNotEmpty) p.slug,
      }.where(byId.containsKey).toList();
      if (ids.isEmpty) continue;
      final title = str(c['title']);
      final blurb = str(c['subtitle']);
      collections.add(Collection(
        slug: slug,
        creatorHandle: creator.handle,
        titleFr: title,
        titleAr: title,
        blurbFr: blurb,
        blurbAr: blurb,
        productSlugs: ids,
        tileImages: [for (final id in ids) byId[id]!.image].where((i) => i.isNotEmpty).take(3).toList(),
      ));
    }
    final promos = [
      for (final p in list(raw['promo_codes']))
        if (p is Map && str(p['code']).isNotEmpty)
          PromoCode(storeName: str(p['store_name']), code: str(p['code']), label: str(p['label'])),
    ];
    return Shop(
      creator: creator,
      cover: FkPhotos.cover(raw),
      products: products,
      collections: collections,
      promoCodes: promos,
      isOwner: raw['is_owner'] == true,
    );
  }
}
