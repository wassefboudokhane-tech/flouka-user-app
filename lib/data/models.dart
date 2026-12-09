class Creator {
  const Creator({
    required this.handle,
    required this.nameFr,
    required this.nameAr,
    required this.taglineFr,
    required this.taglineAr,
    required this.photo,
    required this.productCount,
    this.instagram = '',
    this.tiktok = '',
    this.followers = '',
    this.noteFr = '',
    this.noteAr = '',
    this.id,
    this.status = 'approved',
    this.verified = false,
  });

  /// API id; null for the demo catalog.
  final int? id;
  final String handle;
  final String nameFr;
  final String nameAr;
  final String taglineFr;
  final String taglineAr;
  final String photo;
  final int productCount;
  final String instagram;
  final String tiktok;
  final String followers;
  final String noteFr;
  final String noteAr;
  /// pending | approved | blocked. A pending shop is public but earns nothing yet.
  final String status;
  final bool verified;

  /// A network URL or a bundled asset; empty means "show initials".
  bool get hasPhoto => photo.isNotEmpty;

  String name(bool ar) => ar ? nameAr : nameFr;
  String tagline(bool ar) => ar ? taglineAr : taglineFr;
  String note(bool ar) => ar ? noteAr : noteFr;
}

class Brand {
  const Brand({
    required this.slug,
    required this.nameFr,
    required this.nameAr,
    required this.categoryFr,
    required this.categoryAr,
    required this.city,
    required this.site,
    required this.partner,
    this.letter = 'M',
    this.logo = '',
    this.cover = '',
    this.bio = '',
    this.redirectUrl,
    this.productCount = 0,
  });

  /// The store id for API brands, a word for the demo catalog.
  final String slug;
  final String nameFr;
  final String nameAr;
  final String categoryFr;
  final String categoryAr;
  final String city;
  final Uri site;
  final bool partner;
  final String letter;
  final String logo;
  final String cover;
  final String bio;
  /// Signed API hop to the brand's site: logs the visit, then redirects.
  final Uri? redirectUrl;
  final int productCount;

  String name(bool ar) => ar ? nameAr : nameFr;
  String category(bool ar) => ar ? categoryAr : categoryFr;
}

class Product {
  const Product({
    required this.slug,
    required this.titleFr,
    required this.titleAr,
    required this.image,
    required this.brandSlug,
    required this.priceDt,
    required this.sourceUrl,
    this.noteFr = '',
    this.noteAr = '',
    this.descFr = '',
    this.descAr = '',
    this.recoCount = 0,
    this.available = true,
    this.gift = false,
    this.id,
    this.brandName = '',
    this.redirectUrl,
    this.linkDead = false,
    this.promoCode = '',
    this.promoLabel = '',
    this.collectionSlug = '',
    this.favorite = false,
    this.categoryName = '',
  });

  /// The product id as text for API products (routes use it), a word for demo ones.
  final String slug;
  final int? id;
  final String titleFr;
  final String titleAr;
  final String image;
  final String brandSlug;
  final String priceDt;
  final Uri sourceUrl;
  final String noteFr;
  final String noteAr;
  final String descFr;
  final String descAr;
  final int recoCount;
  final bool available;
  final bool gift;
  /// The brand's name as the API sends it; demo products look it up by [brandSlug].
  final String brandName;
  /// Signed `/go/{creator}/{product}/{mac}` hop: counts the click, tags and redirects.
  final Uri? redirectUrl;
  /// The brand page is gone: no button to the brand.
  final bool linkDead;
  final String promoCode;
  final String promoLabel;
  final String collectionSlug;
  final bool favorite;
  /// Catalog category, used by the home category tiles.
  final String categoryName;

  String title(bool ar) => ar ? titleAr : titleFr;
  String note(bool ar) => ar ? noteAr : noteFr;
  String desc(bool ar) => ar ? descAr : descFr;

  /// The same product, sent to the brand through a creator's signed link.
  Product withCreatorLink({Uri? redirectUrl, String promoCode = '', String promoLabel = ''}) => Product(
        slug: slug,
        titleFr: titleFr,
        titleAr: titleAr,
        image: image,
        brandSlug: brandSlug,
        priceDt: priceDt,
        sourceUrl: sourceUrl,
        noteFr: noteFr,
        noteAr: noteAr,
        descFr: descFr,
        descAr: descAr,
        recoCount: recoCount,
        available: available || redirectUrl != null,
        gift: gift,
        id: id,
        brandName: brandName,
        redirectUrl: redirectUrl ?? this.redirectUrl,
        linkDead: linkDead,
        promoCode: promoCode.isNotEmpty ? promoCode : this.promoCode,
        promoLabel: promoLabel.isNotEmpty ? promoLabel : this.promoLabel,
        collectionSlug: collectionSlug,
        favorite: favorite,
        categoryName: categoryName,
      );
}

class Collection {
  const Collection({
    required this.slug,
    required this.creatorHandle,
    required this.titleFr,
    required this.titleAr,
    required this.blurbFr,
    required this.blurbAr,
    required this.productSlugs,
    required this.tileImages,
    this.draft = false,
  });

  final String slug;
  final String creatorHandle;
  final String titleFr;
  final String titleAr;
  final String blurbFr;
  final String blurbAr;
  final List<String> productSlugs;
  final List<String> tileImages;
  final bool draft;

  String title(bool ar) => ar ? titleAr : titleFr;
  String blurb(bool ar) => ar ? blurbAr : blurbFr;
}

enum AccountRole { shopper, creator, brand }

class Session {
  const Session({
    required this.id,
    required this.role,
    this.displayName = '',
    this.handle = '',
    this.phone = '',
    this.email = '',
    this.provider = 'demo',
  });

  final String id;
  final AccountRole role;
  final String displayName;
  final String handle;
  final String phone;
  final String email;
  final String provider;
}

/// A creator's promo code at one brand, shown on their shop.
class PromoCode {
  const PromoCode({required this.storeName, required this.code, this.label = ''});
  final String storeName;
  final String code;
  final String label;
}

/// A creator's public shop: profile, picks and their collections.
class Shop {
  const Shop({
    required this.creator,
    required this.products,
    required this.collections,
    this.cover = '',
    this.promoCodes = const [],
    this.isOwner = false,
  });

  final Creator creator;
  final String cover;
  final List<Product> products;
  final List<Collection> collections;
  final List<PromoCode> promoCodes;
  final bool isOwner;

  Product? product(String slug) {
    for (final p in products) {
      if (p.slug == slug) return p;
    }
    return null;
  }

  List<Product> productsFor(Collection c) =>
      [for (final s in c.productSlugs) ?product(s)];
}

/// A brand's public page: the store, its products and the creators who pick it.
class BrandPage {
  const BrandPage({required this.brand, required this.products, this.creators = const []});
  final Brand brand;
  final List<Product> products;
  final List<Creator> creators;
}

/// Everything the home screen shows.
class HomeFeed {
  const HomeFeed({required this.creators, required this.brands, required this.products, this.collections = const []});
  final List<Creator> creators;
  final List<Brand> brands;
  final List<Product> products;
  final List<Collection> collections;
}

class SearchResults {
  const SearchResults({this.creators = const [], this.brands = const [], this.products = const []});
  final List<Creator> creators;
  final List<Brand> brands;
  final List<Product> products;
  bool get isEmpty => creators.isEmpty && brands.isEmpty && products.isEmpty;
}
