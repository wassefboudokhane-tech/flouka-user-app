import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flouka/core/analytics.dart';
import 'package:flouka/core/env.dart';
import 'package:flouka/core/l10n.dart';
import 'package:flouka/data/api/api_client.dart';
import 'package:flouka/data/brand_repository.dart';
import 'package:flouka/data/catalog.dart';
import 'package:flouka/data/creator_models.dart';
import 'package:flouka/data/models.dart';
import 'package:flouka/data/repository.dart';

enum ConsentChoice { unknown, accepted, refused }

class FloukaState extends ChangeNotifier {
  FloukaState({
    SharedPreferences? prefs,
    FkAnalytics? analytics,
    FkEnv? env,
    FloukaRepository? repository,
    BrandRepository? brandRepository,
  })  : _prefs = prefs,
        analytics = analytics ?? FkAnalytics(),
        env = env ?? FkEnv.instance {
    repo = repository ?? _defaultRepository();
    brandRepo = brandRepository ??
        (repo.isLive
            ? ApiBrandRepository(
                ApiClient(
                  base: this.env.apiBase,
                  tokens: const PrefsTokenStore('flouka_vendor_token'),
                  lang: () => l.code,
                  refreshable: false,
                ),
                lang: () => l.code,
              )
            : DemoBrandRepository());
  }

  SharedPreferences? _prefs;
  final FkAnalytics analytics;
  final FkEnv env;
  late final FloukaRepository repo;
  /// The brand space: a vendor account, separate from [session].
  late final BrandRepository brandRepo;
  bool brandSignedIn = false;

  /// Live API when FLOUKA_API_BASE is set, the demo catalog otherwise.
  FloukaRepository _defaultRepository() {
    if (env.apiBase.isEmpty || env.useDemoCatalog) return DemoRepository();
    return ApiRepository(
      ApiClient(base: env.apiBase, tokens: PrefsTokenStore(), lang: () => l.code),
      lang: () => l.code,
    );
  }

  AppLang lang = AppLang.fr;
  ConsentChoice consent = ConsentChoice.unknown;
  Session? session;
  /// The signed-in creator's profile, when they have applied.
  CreatorProfile? creator;
  final Set<String> favorites = {};
  /// Favorite products as the API sent them (live mode).
  final Map<String, Product> _favoriteItems = {};
  final Set<String> following = {};
  final List<String> hiddenSections = [];
  double brandCommission = 10;
  bool useVioletCta = false;
  String pendingOtp = '';
  AccountRole pendingRole = AccountRole.creator;

  L10n get l => L10n(lang);
  bool get rtl => lang == AppLang.ar;
  bool get analyticsAllowed => consent == ConsentChoice.accepted;
  bool get signedIn => session != null;
  bool get live => repo.isLive;

  Future<void> hydrate() async {
    _prefs ??= await SharedPreferences.getInstance();
    final code = _prefs!.getString('lang') ?? 'fr';
    lang = code == 'ar' ? AppLang.ar : AppLang.fr;
    final c = _prefs!.getString('consent');
    consent = switch (c) {
      'yes' => ConsentChoice.accepted,
      'no' => ConsentChoice.refused,
      _ => ConsentChoice.unknown,
    };
    favorites
      ..clear()
      ..addAll(_prefs!.getStringList('favorites') ?? const []);
    following
      ..clear()
      ..addAll(_prefs!.getStringList('following') ?? const []);
    useVioletCta = env.ctaVariant == 'violet';
    final sid = _prefs!.getString('session_id');
    if (sid != null) {
      session = Session(
        id: sid,
        role: AccountRole.values.firstWhere(
          (r) => r.name == (_prefs!.getString('session_role') ?? 'shopper'),
          orElse: () => AccountRole.shopper,
        ),
        displayName: _prefs!.getString('session_name') ?? '',
        handle: _prefs!.getString('session_handle') ?? '',
        phone: _prefs!.getString('session_phone') ?? '',
        email: _prefs!.getString('session_email') ?? '',
        provider: _prefs!.getString('session_provider') ?? 'demo',
      );
    }
    brandSignedIn = await brandRepo.signedIn;
    notifyListeners();
    if (live && session != null) await refreshAccount();
  }

  /// After a brand sign-in, sign-up or e-mail code.
  Future<void> brandSignedInNow() async {
    brandSignedIn = await brandRepo.signedIn;
    await analytics.event('marque_connectee');
    notifyListeners();
  }

  /// Runs a brand call; an expired vendor session signs the brand out.
  Future<T> brandCall<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        brandSignedIn = false;
        notifyListeners();
      }
      rethrow;
    }
  }

  Future<void> brandSignOut() async {
    await brandRepo.signOut();
    brandSignedIn = false;
    notifyListeners();
  }

  /// Checks the stored token with the API and reloads what depends on it.
  /// An expired session signs out; being offline keeps the local session.
  Future<void> refreshAccount() async {
    try {
      final user = await repo.profile();
      if (user == null) {
        await _clearSession();
        return;
      }
      creator = await repo.myCreatorProfile();
      await _syncFavorites();
      notifyListeners();
    } catch (_) {
      // Offline: try again on the next launch.
    }
  }

  Future<void> setLang(AppLang value) async {
    lang = value;
    await _prefs?.setString('lang', value == AppLang.ar ? 'ar' : 'fr');
    notifyListeners();
  }

  Future<void> setConsent(ConsentChoice value) async {
    consent = value;
    await _prefs?.setString('consent', value == ConsentChoice.accepted ? 'yes' : 'no');
    notifyListeners();
    if (value == ConsentChoice.accepted) {
      await analytics.start();
      await analytics.event('consent_accepted');
    }
  }

  bool isFavorite(Product p) => favorites.contains(p.slug);

  /// Saved on the account when signed in to the API, on the phone otherwise.
  Future<void> toggleFavorite(String productSlug, {Product? product}) async {
    final adding = !favorites.contains(productSlug);
    if (adding) {
      favorites.add(productSlug);
      if (product != null) _favoriteItems[productSlug] = product;
    } else {
      favorites.remove(productSlug);
      _favoriteItems.remove(productSlug);
    }
    await _prefs?.setStringList('favorites', favorites.toList());
    notifyListeners();
    if (live && signedIn && product != null) {
      try {
        await repo.toggleFavorite(product);
      } catch (_) {
        // Undo so the heart shows what the account really holds.
        if (adding) {
          favorites.remove(productSlug);
          _favoriteItems.remove(productSlug);
        } else {
          favorites.add(productSlug);
          _favoriteItems[productSlug] = product;
        }
        await _prefs?.setStringList('favorites', favorites.toList());
        notifyListeners();
      }
    }
  }

  Future<void> _syncFavorites() async {
    if (!live || !signedIn) return;
    final items = await repo.favorites();
    favorites
      ..clear()
      ..addAll(items.map((p) => p.slug));
    _favoriteItems
      ..clear()
      ..addEntries(items.map((p) => MapEntry(p.slug, p)));
    await _prefs?.setStringList('favorites', favorites.toList());
  }

  Future<void> toggleFollow(String handle, {Creator? creator}) async {
    final adding = !following.contains(handle);
    if (adding) {
      following.add(handle);
    } else {
      following.remove(handle);
    }
    await _prefs?.setStringList('following', following.toList());
    notifyListeners();
    if (live && signedIn && creator != null) {
      try {
        await repo.toggleFollow(creator);
      } catch (_) {}
    }
  }

  // ---- Sign-in ----------------------------------------------------------------

  /// Demo sign-in (no API). Live sign-ins go through [signedInWith].
  Future<void> signIn({
    required AccountRole role,
    String name = 'Nour Démo',
    String handle = 'nour.demo',
    String phone = '',
    String email = '',
    String provider = 'demo',
  }) async {
    session = Session(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      role: role,
      displayName: name,
      handle: handle,
      phone: phone,
      email: email,
      provider: provider,
    );
    await _saveSession();
    await analytics.event('inscription_etape', {'step': 'done', 'role': role.name, 'provider': provider});
    notifyListeners();
  }

  /// After Google, Apple or an e-mail code: the token is already stored by the repository.
  Future<void> signedInWith(AccountUser user, String provider) async {
    session = Session(
      id: '${user.id}',
      role: pendingRole,
      displayName: user.name,
      email: user.email,
      provider: provider,
    );
    await _saveSession();
    await analytics.event('inscription_etape', {'step': 'done', 'role': pendingRole.name, 'provider': provider});
    if (live) {
      try {
        creator = await repo.myCreatorProfile();
        await _syncFavorites();
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> signOut() async {
    if (live) await repo.signOut();
    await _clearSession();
  }

  Future<void> _clearSession() async {
    session = null;
    creator = null;
    _favoriteItems.clear();
    await _prefs?.remove('session_id');
    notifyListeners();
  }

  /// Apple guideline 5.1.1(v) — in-app account deletion. Live accounts are
  /// deleted on the server first; an error (e.g. open orders) is rethrown.
  Future<void> deleteAccount() async {
    if (live && signedIn) await repo.deleteAccount();
    session = null;
    creator = null;
    favorites.clear();
    _favoriteItems.clear();
    following.clear();
    await _prefs?.remove('session_id');
    await _prefs?.remove('session_role');
    await _prefs?.remove('session_name');
    await _prefs?.remove('session_handle');
    await _prefs?.remove('session_phone');
    await _prefs?.remove('session_email');
    await _prefs?.remove('session_provider');
    await _prefs?.setStringList('favorites', const []);
    await _prefs?.setStringList('following', const []);
    await analytics.event('account_deleted');
    notifyListeners();
  }

  Future<void> _saveSession() async {
    final s = session;
    if (s == null) return;
    await _prefs?.setString('session_id', s.id);
    await _prefs?.setString('session_role', s.role.name);
    await _prefs?.setString('session_name', s.displayName);
    await _prefs?.setString('session_handle', s.handle);
    await _prefs?.setString('session_phone', s.phone);
    await _prefs?.setString('session_email', s.email);
    await _prefs?.setString('session_provider', s.provider);
  }

  // ---- Creator space ------------------------------------------------------------

  Future<CreatorProfile> applyAsCreator({required String handle, String? instagram, String? tiktok}) async {
    final profile = await repo.applyAsCreator(
      handle: handle,
      name: session?.displayName.isNotEmpty == true ? session!.displayName : null,
      instagram: instagram,
      tiktok: tiktok,
    );
    creator = profile;
    await analytics.event('boutique_creee', {'status': profile.status});
    notifyListeners();
    return profile;
  }

  void setCreator(CreatorProfile profile) {
    creator = profile;
    notifyListeners();
  }

  /// The handle of the signed-in creator's public shop.
  String get myHandle => creator?.handle ?? session?.handle ?? '';

  List<Product> get favoriteProducts => live
      ? [for (final s in favorites) ?_favoriteItems[s]]
      : favorites.map(DemoCatalog.product).whereType<Product>().toList();

  List<Collection> get giftCollections =>
      DemoCatalog.collections.where((c) => c.slug == 'a-offrir' || c.titleFr.toLowerCase().contains('offrir')).toList();
}
