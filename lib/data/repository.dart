import 'package:flouka/data/api/api_client.dart';
import 'package:flouka/data/catalog.dart';
import 'package:flouka/data/categories.dart';
import 'package:flouka/data/creator_models.dart';
import 'package:flouka/data/mappers.dart';
import 'package:flouka/data/models.dart';

/// Everything the screens read or change. [ApiRepository] talks to the
/// Laravel API; [DemoRepository] serves the bundled demo catalog (tests,
/// offline builds without FLOUKA_API_BASE).
abstract class FloukaRepository {
  bool get isLive;

  // ---- Public catalog ---------------------------------------------------------
  Future<HomeFeed> home();
  /// Products per editorial category slug (for the "Bientôt" badges).
  Future<Map<String, int>> categoryCounts();
  Future<List<Product>> categoryProducts(String slug);
  Future<Shop?> shop(String handle);
  /// With [creator], the product carries that creator's signed `/go` link and
  /// promo code, so the tap is credited to them (web: `loadCreatorLinks`).
  Future<Product?> product(String slug, {String? creator});
  Future<BrandPage?> brand(String slug);
  Future<SearchResults> search(String query);

  /// Logs a tap to the brand when the product has no signed `/go` link
  /// (the signed link counts the click itself, so it is never logged twice).
  Future<void> logOutbound(Product product, {String? creatorHandle});

  // ---- Account ----------------------------------------------------------------
  Future<AccountUser> signInWithGoogle(String idToken, {String? name});
  Future<AccountUser> signInWithApple(String identityToken, {String? name, String? nonce});
  Future<void> sendEmailCode(String email, String lang);
  Future<AccountUser> checkEmailCode(String email, String code);
  Future<AccountUser?> profile();
  Future<void> signOut();
  Future<void> deleteAccount();

  // ---- Favorites and follows (signed in) ----------------------------------------
  Future<List<Product>> favorites();
  Future<void> toggleFavorite(Product product);
  Future<void> toggleFollow(Creator creator);

  // ---- Creator space ------------------------------------------------------------
  Future<CreatorProfile?> myCreatorProfile();
  Future<bool> handleAvailable(String handle);
  Future<CreatorProfile> applyAsCreator({required String handle, String? name, String? instagram, String? tiktok});
  Future<List<SelectionItem>> selection();
  Future<List<SelectionItem>> removeFromSelection(int productId);
  Future<List<SelectionItem>> reorderSelection(List<int> productIds);
  Future<CreatorDashboard> dashboard(int days);
  Future<PastePreview> resolveProductUrl(String url);
  Future<PasteResult> addProductFromUrl(String token, {String? title, List<int>? image, String? imageName});
  Future<CreatorProfile> updateCreatorAvatar(List<int> bytes, String filename);
}

/// Tunis: the API sorts stores by distance and needs a point.
const _city = {'lat': 36.8065, 'lng': 10.1815};

class ApiRepository implements FloukaRepository {
  ApiRepository(this.api, {required this.lang});

  final ApiClient api;
  final String Function() lang;
  Map<int, String>? _categories;

  @override
  bool get isLive => true;

  List<Map> _maps(Object? data) => [for (final v in FkMap.list(data)) if (v is Map) v];

  Future<Map<int, String>> _categoryNames() async {
    if (_categories != null) return _categories!;
    final data = await api.get('get_categories', auth: false);
    return _categories = {
      for (final c in _maps(data))
        if (FkMap.integer(c['id']) != null) FkMap.integer(c['id'])!: FkMap.categoryName(c['name'], lang()),
    };
  }

  /// Every page of `get_products` (the year-1 catalog is small).
  Future<List<Product>> _allProducts({String? search}) async {
    final names = await _categoryNames();
    final out = <Product>[];
    var pages = 1;
    for (var page = 1; page <= pages && page <= 30; page++) {
      final res = await api.postEnvelope('get_products', body: {..._city, 'page': page, 'search': search}, auth: false);
      out.addAll(_maps(res['data']).map((p) => FkMap.product(p, lang(), names)));
      pages = FkMap.integer(res['pages_count']) ?? 1;
    }
    return out;
  }

  @override
  Future<HomeFeed> home() async {
    final results = await Future.wait([
      api.get('get_creators', auth: false),
      api.post('get_stores', body: {..._city, 'page': 1}, auth: false),
      api.post('get_products', body: {..._city, 'page': 1}, auth: false),
      _categoryNames(),
    ]);
    final names = results[3] as Map<int, String>;
    return HomeFeed(
      creators: _maps(results[0]).map(FkMap.creator).where((c) => c.handle.isNotEmpty).toList(),
      brands: _maps(results[1]).map(FkMap.brand).toList(),
      products: _maps(results[2]).map((p) => FkMap.product(p, lang(), names)).toList(),
    );
  }

  @override
  Future<Map<String, int>> categoryCounts() async {
    final products = await _allProducts();
    return {
      for (final c in FkCategories.covers)
        c.slug: products.where((p) => FkCategories.contains(c, categoryName: p.categoryName, title: p.title(false))).length,
    };
  }

  @override
  Future<List<Product>> categoryProducts(String slug) async {
    final cover = FkCategories.find(slug);
    if (cover == null) return const [];
    final products = await _allProducts();
    return products.where((p) => FkCategories.contains(cover, categoryName: p.categoryName, title: p.title(false))).toList();
  }

  @override
  Future<Shop?> shop(String handle) async {
    final slug = handle.trim().replaceFirst(RegExp(r'^@'), '');
    if (slug.isEmpty || RegExp(r'^\d+$').hasMatch(slug)) return null;
    try {
      final data = await api.get('shop/${Uri.encodeComponent(slug)}');
      if (data is Map) return FkMap.shop(data, lang());
    } on ApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
    // Same fallback as the web: a creator the shop route does not serve yet.
    try {
      final data = await api.get('get_creator', query: {'id': slug}, auth: false);
      return data is Map ? FkMap.shop(data, lang()) : null;
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  @override
  Future<Product?> product(String slug, {String? creator}) async {
    final id = int.tryParse(slug);
    if (id == null) return null;
    Product? found;
    try {
      // A missing product answers `data: ""`, not a 404.
      final data = await api.post('get_product_details', body: {..._city, 'product_id': id});
      if (data is Map) found = FkMap.product(data, lang(), await _categoryNames());
    } on ApiException catch (e) {
      if (e.isNotFound || e.status == 422) return null;
      rethrow;
    }
    if (found == null || creator == null || creator.trim().isEmpty) return found;
    // Only the creator's own hop credits them; a creator who does not list
    // the product leaves the marketplace link in place.
    try {
      final picked = (await shop(creator))?.product(slug);
      if (picked == null) return found;
      return found.withCreatorLink(
        redirectUrl: picked.redirectUrl,
        promoCode: picked.promoCode,
        promoLabel: picked.promoLabel,
      );
    } catch (_) {
      return found;
    }
  }

  @override
  Future<BrandPage?> brand(String slug) async {
    final id = int.tryParse(slug);
    if (id == null) return null;
    try {
      final data = await api.post('get_store_details', body: {..._city, 'store_id': id}, auth: false);
      if (data is! Map) return null;
      final brand = FkMap.brand(data);
      final products = await _allProducts();
      return BrandPage(brand: brand, products: products.where((p) => p.brandSlug == brand.slug).toList());
    } on ApiException catch (e) {
      // An unknown store fails validation (422), it is not a 404.
      if (e.isNotFound || e.status == 422) return null;
      rethrow;
    }
  }

  @override
  Future<SearchResults> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const SearchResults();
    final needle = FkCategories.normalize(q);
    bool match(String text) => FkCategories.normalize(text).contains(needle);
    final results = await Future.wait([
      _allProducts(search: q),
      api.get('get_creators', auth: false),
      api.post('get_stores', body: {..._city, 'page': 1}, auth: false),
    ]);
    return SearchResults(
      products: results[0] as List<Product>,
      creators: _maps(results[1])
          .map(FkMap.creator)
          .where((c) => match(c.nameFr) || match(c.handle) || match(c.instagram))
          .toList(),
      brands: _maps(results[2]).map(FkMap.brand).where((b) => match(b.nameFr)).toList(),
    );
  }

  @override
  Future<void> logOutbound(Product product, {String? creatorHandle}) async {
    if (product.redirectUrl != null || product.id == null) return;
    try {
      await api.post('track_click', body: {
        'product_id': product.id,
        'creator_ref': creatorHandle ?? '',
        'outbound': true,
        'source': 'app',
      });
    } catch (_) {
      // Never block the shopper on analytics.
    }
  }

  // ---- Account ----------------------------------------------------------------

  Future<AccountUser> _signedIn(Object? data) async {
    if (data is! Map) throw ApiException('Server Error');
    final user = AccountUser.fromJson(data);
    if (user.token.isEmpty) throw ApiException('Server Error');
    await api.tokens.write(user.token);
    return user;
  }

  @override
  Future<AccountUser> signInWithGoogle(String idToken, {String? name}) async => _signedIn(await api.post(
        'user/social_login',
        body: {'login_from': 'google', 'social_token': idToken, 'name': name},
        auth: false,
      ));

  @override
  Future<AccountUser> signInWithApple(String identityToken, {String? name, String? nonce}) async =>
      _signedIn(await api.post(
        'user/social_login',
        body: {'login_from': 'apple', 'social_token': identityToken, 'name': name, 'nonce': nonce},
        auth: false,
      ));

  @override
  Future<void> sendEmailCode(String email, String lang) async {
    await api.post('user/send_email_code', body: {'email': email.trim().toLowerCase(), 'lang': lang}, auth: false);
  }

  @override
  Future<AccountUser> checkEmailCode(String email, String code) async => _signedIn(await api.post(
        'user/check_email_code',
        body: {'email': email.trim().toLowerCase(), 'code': code.trim()},
        auth: false,
      ));

  @override
  Future<AccountUser?> profile() async {
    if ((await api.tokens.read()) == null) return null;
    try {
      final data = await api.get('user/get_profile');
      return data is Map ? AccountUser.fromJson(data) : null;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await api.tokens.write(null);
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await api.post('user/logout');
    } catch (_) {
      // The local session ends either way.
    }
    await api.tokens.write(null);
  }

  @override
  Future<void> deleteAccount() async {
    await api.post('user/delete_account');
    await api.tokens.write(null);
  }

  // ---- Favorites and follows --------------------------------------------------

  @override
  Future<List<Product>> favorites() async {
    final data = await api.post('user/get_favorite_products', body: {'page': 1});
    final names = await _categoryNames();
    return _maps(data).map((p) => FkMap.product(p, lang(), names)).toList();
  }

  @override
  Future<void> toggleFavorite(Product product) async {
    if (product.id == null) return;
    await api.post('user/update_favorite', body: {'product_id': product.id});
  }

  @override
  Future<void> toggleFollow(Creator creator) async {
    if (creator.id == null) return;
    await api.post('user/update_follow', body: {'type': 'creator', 'id': creator.id});
  }

  // ---- Creator space ------------------------------------------------------------

  List<SelectionItem> _selection(Object? data) => _maps(data).map(SelectionItem.fromJson).toList();

  @override
  Future<CreatorProfile?> myCreatorProfile() async {
    try {
      final data = await api.post('user/get_my_creator_profile');
      return data is Map ? CreatorProfile.fromJson(data) : null;
    } on ApiException catch (e) {
      if (e.isNotFound) return null;
      rethrow;
    }
  }

  @override
  Future<bool> handleAvailable(String handle) async {
    final data = await api.post('user/check_creator_handle', body: {'handle': handle});
    return data is Map && data['available'] == true;
  }

  @override
  Future<CreatorProfile> applyAsCreator({required String handle, String? name, String? instagram, String? tiktok}) async {
    final data = await api.post('user/apply_as_creator', body: {
      'handle': handle,
      'name': name,
      'instagram': instagram,
      'tiktok': tiktok,
    });
    if (data is! Map) throw ApiException('Server Error');
    return CreatorProfile.fromJson(data);
  }

  @override
  Future<List<SelectionItem>> selection() async => _selection(await api.post('user/get_my_selection'));

  @override
  Future<List<SelectionItem>> removeFromSelection(int productId) async =>
      _selection(await api.post('user/remove_from_selection', body: {'product_id': productId}));

  @override
  Future<List<SelectionItem>> reorderSelection(List<int> productIds) async =>
      _selection(await api.post('user/reorder_selection', body: {'product_ids': productIds}));

  @override
  Future<CreatorDashboard> dashboard(int days) async {
    final data = await api.post('user/get_creator_dashboard', body: {'days': days});
    if (data is! Map) throw ApiException('Server Error');
    return CreatorDashboard.fromJson(data);
  }

  @override
  Future<PastePreview> resolveProductUrl(String url) async {
    final data = await api.post('user/resolve_product_url', body: {'url': url.trim()});
    if (data is! Map) throw ApiException('Server Error');
    return PastePreview.fromJson(data);
  }

  @override
  Future<PasteResult> addProductFromUrl(String token, {String? title, List<int>? image, String? imageName}) async {
    final data = await api.multipart(
      'user/add_product_from_url',
      fields: {'token': token, if (title != null && title.trim().isNotEmpty) 'title': title.trim()},
      files: [if (image != null) ApiFile('image', image, imageName ?? 'photo.jpg')],
    );
    if (data is! Map) throw ApiException('Server Error');
    return PasteResult.fromJson(data);
  }

  @override
  Future<CreatorProfile> updateCreatorAvatar(List<int> bytes, String filename) async {
    final data = await api.multipart('user/update_my_creator_avatar', files: [ApiFile('avatar', bytes, filename)]);
    if (data is! Map) throw ApiException('Server Error');
    return CreatorProfile.fromJson(data);
  }
}

/// The bundled demo catalog. Sign-in and the creator space answer locally so
/// the app can be demoed and tested without a server.
class DemoRepository implements FloukaRepository {
  @override
  bool get isLive => false;

  final List<SelectionItem> _selected = [
    for (final p in DemoCatalog.products.take(4))
      SelectionItem(productId: DemoCatalog.products.indexOf(p) + 1, title: p.titleFr, price: p.priceDt, image: p.image, status: 'approved'),
  ];

  @override
  Future<HomeFeed> home() async => HomeFeed(
        creators: DemoCatalog.creators,
        brands: DemoCatalog.brands,
        products: DemoCatalog.products,
        collections: DemoCatalog.collections,
      );

  @override
  Future<Map<String, int>> categoryCounts() async => const {};

  @override
  Future<List<Product>> categoryProducts(String slug) async => DemoCatalog.products;

  @override
  Future<Shop?> shop(String handle) async {
    final creator = DemoCatalog.creator(handle);
    if (creator == null) return null;
    return Shop(
      creator: creator,
      products: DemoCatalog.products,
      collections: DemoCatalog.forCreator(creator.handle),
    );
  }

  @override
  Future<Product?> product(String slug, {String? creator}) async => DemoCatalog.product(slug);

  @override
  Future<BrandPage?> brand(String slug) async {
    final b = DemoCatalog.brand(slug);
    if (b == null) return null;
    return BrandPage(brand: b, products: DemoCatalog.byBrand(slug), creators: DemoCatalog.recommending(slug));
  }

  @override
  Future<SearchResults> search(String query) async {
    final hit = DemoCatalog.search(query);
    return SearchResults(creators: hit.creators, brands: hit.brands, products: hit.products);
  }

  @override
  Future<void> logOutbound(Product product, {String? creatorHandle}) async {}

  static const _demoUser = AccountUser(id: 1, name: 'Nour Démo', email: 'nour@demo.flouka.app', token: 'demo');

  @override
  Future<AccountUser> signInWithGoogle(String idToken, {String? name}) async => _demoUser;

  @override
  Future<AccountUser> signInWithApple(String identityToken, {String? name, String? nonce}) async => _demoUser;

  @override
  Future<void> sendEmailCode(String email, String lang) async {}

  @override
  Future<AccountUser> checkEmailCode(String email, String code) async =>
      AccountUser(id: 1, name: _demoUser.name, email: email, token: 'demo');

  @override
  Future<AccountUser?> profile() async => null;

  @override
  Future<void> signOut() async {}

  @override
  Future<void> deleteAccount() async {}

  @override
  Future<List<Product>> favorites() async => const [];

  @override
  Future<void> toggleFavorite(Product product) async {}

  @override
  Future<void> toggleFollow(Creator creator) async {}

  CreatorProfile? _profile;

  @override
  Future<CreatorProfile?> myCreatorProfile() async => _profile;

  @override
  Future<bool> handleAvailable(String handle) async => DemoCatalog.creator(handle) == null;

  @override
  Future<CreatorProfile> applyAsCreator({required String handle, String? name, String? instagram, String? tiktok}) async =>
      _profile = CreatorProfile(
        id: 1,
        handle: handle,
        name: name ?? 'Nour Démo',
        status: 'approved',
        instagram: instagram ?? '',
        tiktok: tiktok ?? '',
        productsCount: _selected.length,
      );

  @override
  Future<List<SelectionItem>> selection() async => List.of(_selected);

  @override
  Future<List<SelectionItem>> removeFromSelection(int productId) async {
    _selected.removeWhere((s) => s.productId == productId);
    return List.of(_selected);
  }

  @override
  Future<List<SelectionItem>> reorderSelection(List<int> productIds) async {
    _selected.sort((a, b) => productIds.indexOf(a.productId).compareTo(productIds.indexOf(b.productId)));
    return List.of(_selected);
  }

  @override
  Future<CreatorDashboard> dashboard(int days) async => CreatorDashboard(
        days: days,
        clicks: DemoCatalog.clicks.fold(0, (a, b) => a + b),
        clicksByDay: DemoCatalog.clicks,
        orders: 0,
        topProducts: [for (final p in DemoCatalog.products.take(3)) (title: p.titleFr, clicks: 40)],
      );

  @override
  Future<PastePreview> resolveProductUrl(String url) async => const PastePreview(
        kind: 'new',
        title: 'Brume Fleur d’oranger',
        brandName: 'Maison Démo',
        token: 'demo',
        price: '45',
        editable: true,
      );

  @override
  Future<PasteResult> addProductFromUrl(String token, {String? title, List<int>? image, String? imageName}) async {
    final name = title ?? 'Brume Fleur d’oranger';
    _selected.insert(0, SelectionItem(productId: 99, title: name, status: 'approved'));
    return PasteResult(productId: 99, title: name, trackedLink: Uri.parse('https://api.flouka.app/go/nour.demo/99/demo'));
  }

  @override
  Future<CreatorProfile> updateCreatorAvatar(List<int> bytes, String filename) async =>
      _profile ?? await applyAsCreator(handle: 'nour.demo');
}
