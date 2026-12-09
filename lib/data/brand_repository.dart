import 'package:flouka/data/api/api_client.dart';
import 'package:flouka/data/mappers.dart';

/// The brand's own shop (`vendor/get_brand_shop`).
class BrandShopInfo {
  const BrandShopInfo({
    required this.name,
    this.bio = '',
    this.logo = '',
    this.cover = '',
    this.active = false,
    this.website = '',
    this.storeId,
  });

  final String name;
  final String bio;
  final String logo;
  final String cover;
  /// False until the Flouka team validates the brand: not on the site yet.
  final bool active;
  final String website;
  final int? storeId;

  factory BrandShopInfo.fromJson(Map raw) {
    final store = FkMap.map(raw['store']);
    return BrandShopInfo(
      name: FkMap.str(raw['name']),
      bio: FkMap.str(raw['bio']),
      logo: FkMap.httpUrl(raw['logo'])?.toString() ?? '',
      cover: FkMap.httpUrl(raw['cover'])?.toString() ?? '',
      active: raw['active'] == true || raw['active'] == 1,
      website: FkMap.str(store['website']),
      storeId: FkMap.integer(store['id']),
    );
  }
}

class BrandProductItem {
  const BrandProductItem({
    required this.id,
    required this.title,
    this.description = '',
    this.price = '',
    this.categoryId,
    this.sourceUrl = '',
    this.image = '',
    this.imageId,
  });

  final int id;
  final String title;
  final String description;
  /// As typed, e.g. "45" or "45.5".
  final String price;
  final int? categoryId;
  final String sourceUrl;
  final String image;
  final int? imageId;

  factory BrandProductItem.fromJson(Map raw) {
    final price = FkMap.number(raw['price']);
    return BrandProductItem(
      id: FkMap.integer(raw['id']) ?? 0,
      title: FkMap.str(raw['title']),
      description: FkMap.str(raw['description']),
      price: price == null ? '' : (price == price.roundToDouble() ? '${price.round()}' : '$price'),
      categoryId: FkMap.integer(raw['category_id']),
      sourceUrl: FkMap.str(raw['source_url']),
      image: FkMap.str(raw['image']),
      imageId: FkMap.integer(raw['image_id']),
    );
  }
}

class BrandProductInput {
  const BrandProductInput({
    required this.title,
    required this.price,
    required this.categoryId,
    this.sourceUrl = '',
    this.description = '',
    this.image,
    this.imageName,
  });

  final String title;
  final String price;
  final int categoryId;
  final String sourceUrl;
  final String description;
  final List<int>? image;
  final String? imageName;
}

/// Commission paid to creators (`vendor/get_creator_program`).
class CreatorProgram {
  const CreatorProgram({required this.defaultRate, this.autoApprove = false, this.canWorkWithCreators = false});
  final double defaultRate;
  final bool autoApprove;
  /// Auto-approval needs the brand's identity checks.
  final bool canWorkWithCreators;

  factory CreatorProgram.fromJson(Map raw) => CreatorProgram(
        defaultRate: (FkMap.number(raw['default_creator_rate']) ?? 10).toDouble(),
        autoApprove: raw['auto_approve_creators'] == true,
        canWorkWithCreators: raw['can_work_with_creators'] == true,
      );
}

/// A creator who added one of the brand's products to their shop.
class CreatorRequest {
  const CreatorRequest({
    required this.id,
    required this.status,
    required this.productTitle,
    required this.creatorName,
    required this.creatorHandle,
    this.rate,
  });

  final int id;
  /// pending | approved | rejected
  final String status;
  final String productTitle;
  final String creatorName;
  final String creatorHandle;
  final double? rate;

  factory CreatorRequest.fromJson(Map raw) {
    final product = FkMap.map(raw['product']);
    final creator = FkMap.map(raw['creator']);
    return CreatorRequest(
      id: FkMap.integer(raw['id']) ?? 0,
      status: FkMap.str(raw['status']),
      productTitle: FkMap.str(product['title']),
      creatorName: FkMap.str(creator['name']),
      creatorHandle: FkMap.str(creator['handle']),
      rate: FkMap.number(raw['commission_percentage'])?.toDouble(),
    );
  }
}

/// The brand space: a vendor account, separate from the shopper account
/// (web: `vendor-brand.ts` and `collab.ts`).
abstract class BrandRepository {
  Future<bool> get signedIn;

  Future<void> login(String phone, String password);
  Future<void> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    String website = '',
  });
  Future<void> sendEmailCode(String email, String lang);
  Future<void> checkEmailCode(String email, String code);
  Future<void> signOut();

  Future<BrandShopInfo> shop();
  Future<BrandShopInfo> updateShop({
    String? name,
    String? bio,
    String? website,
    List<int>? logo,
    List<int>? cover,
  });

  Future<List<BrandProductItem>> products();
  Future<List<({int id, String name})>> categories();
  Future<void> createProduct(BrandProductInput input);
  Future<void> updateProduct(int id, BrandProductInput input, {int? oldImageId});
  Future<void> deleteProduct(int id);

  Future<CreatorProgram> program();
  Future<CreatorProgram> updateProgram({required double rate, required bool autoApprove});
  Future<List<CreatorRequest>> creatorRequests();
  Future<List<CreatorRequest>> reviewRequest(int id, {required bool approve, double? rate});
}

/// Phone digits only, like the web form.
String cleanPhone(String raw) => raw.replaceAll(RegExp(r'\D+'), '');

class ApiBrandRepository implements BrandRepository {
  ApiBrandRepository(this.api, {required this.lang});

  /// A client with the vendor token store and `refreshable: false`.
  final ApiClient api;
  final String Function() lang;

  /// The API wants a device token on sign-in; "123" is its explicit "none".
  static const _noDevice = '123';

  @override
  Future<bool> get signedIn async => ((await api.tokens.read()) ?? '').isNotEmpty;

  Future<void> _keep(Object? data, [String? message]) async {
    final token = data is Map ? FkMap.str(data['token']) : '';
    if (token.isEmpty) throw ApiException(message ?? 'Server Error');
    await api.tokens.write(token);
  }

  @override
  Future<void> login(String phone, String password) async {
    // A blocked account answers 200 with its reason and no token.
    final res = await api.postEnvelope(
      'vendor/login',
      body: {'phone': cleanPhone(phone), 'password': password, 'token': _noDevice},
      auth: false,
    );
    final message = FkMap.str(res['message']);
    await _keep(res['data'], message.isNotEmpty && message != 'success' ? message : null);
  }

  @override
  Future<void> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    String website = '',
  }) async {
    await _keep(await api.post('vendor/register', body: {
      'name': name.trim(),
      'phone': cleanPhone(phone),
      'email': email.trim().toLowerCase(),
      'password': password,
      if (website.trim().isNotEmpty) 'website': website.trim(),
      'token': _noDevice,
    }, auth: false));
  }

  @override
  Future<void> sendEmailCode(String email, String lang) async {
    await api.post('vendor/send_email_code', body: {'email': email.trim().toLowerCase(), 'lang': lang}, auth: false);
  }

  @override
  Future<void> checkEmailCode(String email, String code) async {
    await _keep(await api.post(
      'vendor/check_email_code',
      body: {'email': email.trim().toLowerCase(), 'code': code.trim(), 'token': _noDevice},
      auth: false,
    ));
  }

  @override
  Future<void> signOut() async {
    try {
      await api.post('vendor/logout');
    } catch (_) {}
    await api.tokens.write(null);
  }

  BrandShopInfo _shop(Object? data) {
    if (data is! Map) throw ApiException('Server Error');
    return BrandShopInfo.fromJson(data);
  }

  @override
  Future<BrandShopInfo> shop() async => _shop(await api.get('vendor/get_brand_shop'));

  @override
  Future<BrandShopInfo> updateShop({String? name, String? bio, String? website, List<int>? logo, List<int>? cover}) async =>
      _shop(await api.multipart('vendor/update_brand_shop', fields: {
        'name': name,
        'bio': bio,
        'website': website,
      }, files: [
        if (logo != null) ApiFile('logo', logo, 'logo.jpg'),
        if (cover != null) ApiFile('cover', cover, 'cover.jpg'),
      ]));

  @override
  Future<List<BrandProductItem>> products() async {
    final data = await api.get('vendor/get_vendor_products');
    final list = data is List ? data : FkMap.list(FkMap.map(data)['data']);
    return [for (final p in list) if (p is Map) BrandProductItem.fromJson(p)];
  }

  @override
  Future<List<({int id, String name})>> categories() async {
    final data = await api.get('get_categories', auth: false);
    return [
      for (final c in FkMap.list(data))
        if (c is Map && FkMap.integer(c['id']) != null) (id: FkMap.integer(c['id'])!, name: FkMap.categoryName(c['name'], lang())),
    ];
  }

  Map<String, Object?> _fields(BrandProductInput p) => {
        'title': p.title.trim(),
        'price': p.price.trim(),
        'category_id': p.categoryId,
        'source_url': p.sourceUrl.trim(),
        'description': p.description.trim(),
      };

  @override
  Future<void> createProduct(BrandProductInput input) async {
    await api.multipart('vendor/create_product', fields: _fields(input), files: [
      if (input.image != null) ApiFile('images[0]', input.image!, input.imageName ?? 'photo.jpg'),
    ]);
  }

  @override
  Future<void> updateProduct(int id, BrandProductInput input, {int? oldImageId}) async {
    await api.multipart('vendor/update_product', fields: {
      'product_id': id,
      ..._fields(input),
      if (input.image != null && oldImageId != null) 'deleted_images[0]': oldImageId,
    }, files: [
      if (input.image != null) ApiFile('images[0]', input.image!, input.imageName ?? 'photo.jpg'),
    ]);
  }

  @override
  Future<void> deleteProduct(int id) async {
    await api.post('vendor/delete_product', body: {'product_id': id});
  }

  CreatorProgram _program(Object? data) => CreatorProgram.fromJson(FkMap.map(data));

  @override
  Future<CreatorProgram> program() async => _program(await api.get('vendor/get_creator_program'));

  @override
  Future<CreatorProgram> updateProgram({required double rate, required bool autoApprove}) async =>
      _program(await api.post('vendor/update_creator_program', body: {
        'default_creator_rate': rate,
        'auto_approve_creators': autoApprove,
      }));

  List<CreatorRequest> _requests(Object? data) =>
      [for (final r in FkMap.list(data)) if (r is Map) CreatorRequest.fromJson(r)];

  @override
  Future<List<CreatorRequest>> creatorRequests() async =>
      _requests(await api.post('vendor/get_creator_product_requests', body: {'status': 'all'}));

  @override
  Future<List<CreatorRequest>> reviewRequest(int id, {required bool approve, double? rate}) async =>
      _requests(await api.post('vendor/review_creator_product', body: {
        'id': id,
        'decision': approve ? 'approve' : 'reject',
        if (approve) 'commission_percentage': rate,
      }));
}

/// Local brand space for demos and tests.
class DemoBrandRepository implements BrandRepository {
  bool _in = false;
  BrandShopInfo _shop = const BrandShopInfo(name: 'Maison Démo', bio: 'Bougies et brumes, Tunis.', website: 'https://maisondemo.tn', active: true);
  final List<BrandProductItem> _products = [
    const BrandProductItem(id: 1, title: 'Bougie jasmin', price: '45', categoryId: 1, sourceUrl: 'https://maisondemo.tn/bougie-jasmin'),
  ];
  CreatorProgram _program = const CreatorProgram(defaultRate: 10);
  final List<CreatorRequest> _requests = [
    const CreatorRequest(id: 1, status: 'pending', productTitle: 'Bougie jasmin', creatorName: 'Nour Démo', creatorHandle: 'nour.demo'),
  ];

  @override
  Future<bool> get signedIn async => _in;

  @override
  Future<void> login(String phone, String password) async => _in = true;

  @override
  Future<void> register({required String name, required String phone, required String email, required String password, String website = ''}) async {
    _shop = BrandShopInfo(name: name, website: website);
    _in = true;
  }

  @override
  Future<void> sendEmailCode(String email, String lang) async {}

  @override
  Future<void> checkEmailCode(String email, String code) async => _in = true;

  @override
  Future<void> signOut() async => _in = false;

  @override
  Future<BrandShopInfo> shop() async => _shop;

  @override
  Future<BrandShopInfo> updateShop({String? name, String? bio, String? website, List<int>? logo, List<int>? cover}) async =>
      _shop = BrandShopInfo(
        name: name ?? _shop.name,
        bio: bio ?? _shop.bio,
        website: website ?? _shop.website,
        active: _shop.active,
      );

  @override
  Future<List<BrandProductItem>> products() async => List.of(_products);

  @override
  Future<List<({int id, String name})>> categories() async => const [(id: 1, name: 'Bougies'), (id: 2, name: 'Brumes')];

  @override
  Future<void> createProduct(BrandProductInput input) async => _products.add(BrandProductItem(
        id: _products.length + 1,
        title: input.title,
        price: input.price,
        categoryId: input.categoryId,
        sourceUrl: input.sourceUrl,
        description: input.description,
      ));

  @override
  Future<void> updateProduct(int id, BrandProductInput input, {int? oldImageId}) async {
    final i = _products.indexWhere((p) => p.id == id);
    if (i < 0) return;
    _products[i] = BrandProductItem(
      id: id,
      title: input.title,
      price: input.price,
      categoryId: input.categoryId,
      sourceUrl: input.sourceUrl,
      description: input.description,
    );
  }

  @override
  Future<void> deleteProduct(int id) async => _products.removeWhere((p) => p.id == id);

  @override
  Future<CreatorProgram> program() async => _program;

  @override
  Future<CreatorProgram> updateProgram({required double rate, required bool autoApprove}) async =>
      _program = CreatorProgram(defaultRate: rate, autoApprove: autoApprove);

  @override
  Future<List<CreatorRequest>> creatorRequests() async => List.of(_requests);

  @override
  Future<List<CreatorRequest>> reviewRequest(int id, {required bool approve, double? rate}) async {
    final i = _requests.indexWhere((r) => r.id == id);
    if (i >= 0) {
      final r = _requests[i];
      _requests[i] = CreatorRequest(
        id: r.id,
        status: approve ? 'approved' : 'rejected',
        productTitle: r.productTitle,
        creatorName: r.creatorName,
        creatorHandle: r.creatorHandle,
        rate: approve ? rate : null,
      );
    }
    return List.of(_requests);
  }
}
