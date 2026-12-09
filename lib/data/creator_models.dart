import 'package:flouka/data/mappers.dart';
import 'package:flouka/data/photos.dart';

/// The signed-in creator's own profile (`user/get_my_creator_profile`).
class CreatorProfile {
  const CreatorProfile({
    required this.id,
    required this.handle,
    required this.name,
    required this.status,
    this.avatar = '',
    this.instagram = '',
    this.tiktok = '',
    this.productsCount = 0,
  });

  final int id;
  final String handle;
  final String name;
  /// pending | approved | blocked
  final String status;
  final String avatar;
  final String instagram;
  final String tiktok;
  final int productsCount;

  bool get approved => status == 'approved';
  bool get pending => status == 'pending';
  bool get blocked => status == 'blocked';

  /// The public bio URL: the Instagram name when there is one, else the handle.
  String shopLink(String origin) {
    final slug = (instagram.isNotEmpty ? instagram : handle).replaceFirst(RegExp(r'^@'), '');
    return '${origin.replaceAll(RegExp(r'/$'), '')}/shop/${Uri.encodeComponent(slug)}';
  }

  factory CreatorProfile.fromJson(Map raw) => CreatorProfile(
        id: FkMap.integer(raw['id']) ?? 0,
        handle: FkMap.str(raw['handle']),
        name: FkMap.str(raw['name']),
        status: FkMap.str(raw['status']).isEmpty ? 'pending' : FkMap.str(raw['status']),
        avatar: FkPhotos.avatar(raw),
        instagram: FkMap.str(raw['instagram']),
        tiktok: FkMap.str(raw['tiktok']),
        productsCount: FkMap.integer(raw['products_count']) ?? 0,
      );
}

/// One product in the creator's selection (`user/get_my_selection`).
class SelectionItem {
  const SelectionItem({
    required this.productId,
    required this.title,
    required this.status,
    this.price = '',
    this.image = '',
    this.trackedLink,
  });

  final int productId;
  final String title;
  final String price;
  final String image;
  /// pending: waiting for the brand; approved: "Validé par la marque"; rejected: off the page.
  final String status;
  /// The creator's signed `/go` link to the brand page.
  final Uri? trackedLink;

  factory SelectionItem.fromJson(Map raw) => SelectionItem(
        productId: FkMap.integer(raw['product_id']) ?? 0,
        title: FkMap.str(raw['title']),
        price: FkMap.price(raw['price']),
        image: FkMap.str(raw['image']),
        status: FkMap.str(raw['status']).isEmpty ? 'pending' : FkMap.str(raw['status']),
        trackedLink: FkMap.httpUrl(raw['tracked_link']) ?? FkMap.httpUrl(raw['link']),
      );
}

/// Clicks and sales over 7, 30 or 90 days (`user/get_creator_dashboard`).
class CreatorDashboard {
  const CreatorDashboard({
    required this.days,
    required this.clicks,
    required this.clicksByDay,
    required this.orders,
    required this.topProducts,
    this.commissionEarned = 0,
    this.commissionPending = 0,
  });

  final int days;
  final int clicks;
  /// Oldest day first.
  final List<int> clicksByDay;
  final int orders;
  final List<({String title, int clicks})> topProducts;
  final num commissionEarned;
  final num commissionPending;

  factory CreatorDashboard.fromJson(Map raw) {
    final byDay = FkMap.map(raw['clicks_by_day']);
    final keys = byDay.keys.map((k) => '$k').toList()..sort();
    final month = FkMap.map(raw['this_month']);
    return CreatorDashboard(
      days: FkMap.integer(raw['days']) ?? 30,
      clicks: FkMap.integer(raw['clicks']) ?? 0,
      clicksByDay: [for (final k in keys) FkMap.integer(byDay[k]) ?? 0],
      orders: FkMap.integer(raw['orders']) ?? 0,
      topProducts: [
        for (final p in FkMap.list(raw['top_products']))
          if (p is Map) (title: FkMap.str(p['title']), clicks: FkMap.integer(p['clicks']) ?? 0),
      ],
      commissionEarned: FkMap.number(month['commission_earned']) ?? 0,
      commissionPending: FkMap.number(month['commission_pending']) ?? 0,
    );
  }
}

/// A pasted product link, read but not added yet (`user/resolve_product_url`).
class PastePreview {
  const PastePreview({
    required this.kind,
    required this.title,
    required this.brandName,
    required this.token,
    this.image = '',
    this.price = '',
    this.editable = false,
    this.alreadyInShop = false,
  });

  /// existing: already in the catalogue; new: read from the brand's page.
  final String kind;
  final String title;
  final String brandName;
  final String image;
  final String price;
  final bool editable;
  final bool alreadyInShop;
  /// Sealed by the API; sent back unchanged to confirm.
  final String token;

  factory PastePreview.fromJson(Map raw) => PastePreview(
        kind: FkMap.str(raw['kind']),
        title: FkMap.str(raw['title']),
        brandName: FkMap.str(FkMap.map(raw['brand'])['name']),
        image: FkMap.str(raw['image']),
        price: FkMap.price(raw['price']),
        editable: raw['editable'] == true,
        alreadyInShop: raw['already_in_shop'] == true,
        token: FkMap.str(raw['token']),
      );
}

/// The product once added, with the link to put in a bio or a story.
class PasteResult {
  const PasteResult({required this.productId, required this.title, this.trackedLink, this.linkActive = true});

  final int productId;
  final String title;
  final Uri? trackedLink;
  /// False while the shop itself waits for approval.
  final bool linkActive;

  factory PasteResult.fromJson(Map raw) => PasteResult(
        productId: FkMap.integer(raw['product_id']) ?? 0,
        title: FkMap.str(raw['title']),
        trackedLink: FkMap.httpUrl(raw['tracked_link']),
        linkActive: raw['link_active'] != false,
      );
}

/// The signed-in account (`user/get_profile`, sign-in answers).
class AccountUser {
  const AccountUser({required this.id, this.name = '', this.email = '', this.image = '', this.token = ''});

  final int id;
  final String name;
  final String email;
  final String image;
  final String token;

  factory AccountUser.fromJson(Map raw) => AccountUser(
        id: FkMap.integer(raw['id']) ?? 0,
        name: FkMap.str(raw['name']),
        email: FkMap.str(raw['email']),
        image: FkPhotos.usablePortrait(FkMap.str(raw['image'])),
        token: FkMap.str(raw['token']),
      );
}
