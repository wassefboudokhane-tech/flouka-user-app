import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:flouka/core/l10n.dart';
import 'package:flouka/core/tokens.dart';
import 'package:flouka/data/api/api_client.dart';
import 'package:flouka/data/brand_repository.dart';
import 'package:flouka/state/flouka_state.dart';
import 'package:flouka/widgets/fk_icons.dart';
import 'package:flouka/widgets/fk_widgets.dart';

/// The brand space, at parity with the website's vendor space: a vendor
/// account (phone + password, or a code by e-mail), the shop, the products
/// and the creator program. Separate from the shopper / creator session.

const _maxImageBytes = 5 * 1024 * 1024;

String _message(Object e, L10n l) {
  if (e is ApiException) {
    if (e.status == 503 || e.code == 503) return l.bMailUnavailable;
    if (e.message.isNotEmpty && e.message != 'Server Error') return e.message;
  }
  return l.bError;
}

bool _isHttpUrl(String v) {
  final uri = Uri.tryParse(v.trim());
  return uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.contains('.');
}

/// "maison.tn" becomes "https://maison.tn", like the web form.
String _normalizeUrl(String v) {
  final t = v.trim();
  if (t.isEmpty || RegExp(r'^https?://', caseSensitive: false).hasMatch(t)) return t;
  return 'https://$t';
}

Future<({Uint8List bytes, String name})?> _pickImage(BuildContext context, L10n l) async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 90);
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > _maxImageBytes) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.bImageHelp)));
    return null;
  }
  return (bytes: bytes, name: file.name.isEmpty ? 'photo.jpg' : file.name);
}

Widget _error(String? text) => text == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(text, style: const TextStyle(color: FkTokens.err, fontSize: 12)),
      );

// ---- Sign-in, sign-up, e-mail code ----------------------------------------------------

enum _AuthMode { login, register, code }

class BrandAuthScreen extends StatefulWidget {
  const BrandAuthScreen({super.key});

  @override
  State<BrandAuthScreen> createState() => _BrandAuthScreenState();
}

class _BrandAuthScreenState extends State<BrandAuthScreen> {
  _AuthMode mode = _AuthMode.login;
  final phone = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  final name = TextEditingController();
  final email = TextEditingController();
  final website = TextEditingController();
  final code = TextEditingController();
  bool codeSent = false;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    for (final c in [phone, password, confirm, name, email, website, code]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function(FloukaState st) action, {String? failure}) async {
    final st = context.read<FloukaState>();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action(st);
    } catch (e) {
      if (mounted) setState(() => error = failure ?? _message(e, st.l));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _login() => _run((st) async {
        try {
          await st.brandRepo.login(phone.text, password.text);
        } on ApiException catch (e) {
          // A blocked account says why; anything else is a wrong phone or password.
          throw ApiException(e.message == 'Server Error' ? st.l.bSignInFailed : e.message, status: e.status, code: e.code);
        }
        await st.brandSignedInNow();
        if (mounted) context.go('/marque-studio');
      });

  Future<void> _register() async {
    final l = context.read<FloukaState>().l;
    final site = _normalizeUrl(website.text);
    if (site.isNotEmpty && !_isHttpUrl(site)) return setState(() => error = l.bInvalidUrl);
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(email.text.trim())) return setState(() => error = l.emailInvalid);
    if (password.text.length < 8) return setState(() => error = l.bPasswordShort);
    if (password.text != confirm.text) return setState(() => error = l.bPasswordMismatch);
    await _run((st) async {
      await st.brandRepo.register(
        name: name.text,
        phone: phone.text,
        email: email.text,
        password: password.text,
        website: site,
      );
      await st.brandSignedInNow();
      if (mounted) context.go('/brand/onboarding');
    });
  }

  Future<void> _sendCode() => _run((st) async {
        await st.brandRepo.sendEmailCode(email.text, st.l.code);
        if (mounted) setState(() => codeSent = true);
      });

  Future<void> _checkCode() => _run((st) async {
        await st.brandRepo.checkEmailCode(email.text, code.text);
        await st.brandSignedInNow();
        if (mounted) context.go('/marque-studio');
      }, failure: context.read<FloukaState>().l.wrongCode);

  void _switch(_AuthMode next) => setState(() {
        mode = next;
        error = null;
        codeSent = false;
      });

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    final link = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      color: FkTokens.ink,
      fontFamily: st.rtl ? FkTokens.sansAr : FkTokens.sans,
    );
    final body = switch (mode) {
      _AuthMode.login => [
          FkField(label: l.bPhone, controller: phone),
          const SizedBox(height: 12),
          _Secret(label: l.bPassword, controller: password),
          _error(error),
          const SizedBox(height: 16),
          FkBtn(label: l.bSignIn, enabled: !busy, onTap: _login),
        ],
      _AuthMode.register => [
          FkSerif(l.bCreateBrandAccount, size: 26),
          FkMuted(l.bRegisterIntro, size: 12),
          const SizedBox(height: 12),
          FkField(label: l.bBrandName, controller: name),
          const SizedBox(height: 12),
          FkField(label: l.bPhone, controller: phone),
          const SizedBox(height: 12),
          FkField(label: l.bEmail, controller: email),
          const SizedBox(height: 12),
          FkField(label: l.bWebsite, controller: website, hint: l.bWebsiteHelp),
          const SizedBox(height: 12),
          _Secret(label: l.bPassword, controller: password, hint: l.bPasswordHelp),
          const SizedBox(height: 12),
          _Secret(label: l.bPasswordConfirm, controller: confirm),
          _error(error),
          const SizedBox(height: 16),
          FkBtn(label: l.bCreateAccount, enabled: !busy, onTap: _register),
        ],
      _AuthMode.code => [
          FkSerif(l.bCodeTitle, size: 26),
          const SizedBox(height: 12),
          FkField(label: l.bEmail, controller: email),
          if (codeSent) ...[
            const SizedBox(height: 12),
            FkMuted('${l.codeSentTo} ${email.text.trim()}', size: 12),
            FkMuted(l.codeExpiry, size: 11),
            const SizedBox(height: 8),
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: FkTokens.serif, fontSize: 28, letterSpacing: 8),
              decoration: InputDecoration(counterText: '', hintText: l.bCode, border: const OutlineInputBorder()),
            ),
          ],
          _error(error),
          const SizedBox(height: 16),
          FkBtn(label: codeSent ? l.bValidate : l.bSendCode, enabled: !busy, onTap: codeSent ? _checkCode : _sendCode),
          if (codeSent) TextButton(onPressed: busy ? null : _sendCode, child: Text(l.resendCode)),
        ],
    };
    return Scaffold(
      backgroundColor: FkTokens.white,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: GestureDetector(
                onTap: () => context.canPop() ? context.pop() : context.go('/'),
                child: const FkIcon(FkIconKind.close),
              ),
            ),
            const SizedBox(height: 16),
            const Center(child: FkSerif('Flouka', size: 48)),
            Center(child: FkCap(l.roleBrand, weight: FontWeight.w700)),
            const SizedBox(height: 6),
            Center(child: FkMuted(l.bIntro, size: 12)),
            const SizedBox(height: 20),
            ...body,
            if (busy)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: FkTokens.ink))),
              ),
            const SizedBox(height: 20),
            const Divider(color: FkTokens.line),
            const SizedBox(height: 8),
            if (mode == _AuthMode.login) ...[
              GestureDetector(onTap: () => _switch(_AuthMode.code), child: Text(l.bCodeLogin, style: link)),
              const SizedBox(height: 12),
              Wrap(
                children: [
                  FkMuted('${l.bNoAccount} ', size: 13),
                  GestureDetector(onTap: () => _switch(_AuthMode.register), child: Text(l.bCreateBrandAccount, style: link)),
                ],
              ),
            ] else
              GestureDetector(onTap: () => _switch(_AuthMode.login), child: Text(l.bBackToSignIn, style: link)),
          ],
        ),
      ),
    );
  }
}

class _Secret extends StatefulWidget {
  const _Secret({required this.label, required this.controller, this.hint});
  final String label;
  final TextEditingController controller;
  final String? hint;

  @override
  State<_Secret> createState() => _SecretState();
}

class _SecretState extends State<_Secret> {
  bool hidden = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FkCap(widget.label, size: 10, weight: FontWeight.w700),
        const SizedBox(height: 6),
        TextField(
          controller: widget.controller,
          obscureText: hidden,
          decoration: InputDecoration(
            isDense: true,
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
              onPressed: () => setState(() => hidden = !hidden),
            ),
          ),
        ),
        if (widget.hint != null) ...[const SizedBox(height: 4), FkMuted(widget.hint!, size: 11)],
      ],
    );
  }
}

/// Every brand screen needs the vendor session; without it, the sign-in.
class _BrandGate extends StatelessWidget {
  const _BrandGate({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    return st.brandSignedIn ? child : const BrandAuthScreen();
  }
}

// ---- After sign-up: the creator commission ------------------------------------------

class BrandOnboardingScreen extends StatefulWidget {
  const BrandOnboardingScreen({super.key});

  @override
  State<BrandOnboardingScreen> createState() => _BrandOnboardingScreenState();
}

class _BrandOnboardingScreenState extends State<BrandOnboardingScreen> {
  double rate = 10;
  bool busy = false;
  String? error;

  Future<void> _save() async {
    final st = context.read<FloukaState>();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await st.brandCall(() => st.brandRepo.updateProgram(rate: rate, autoApprove: false));
      st.brandCommission = rate;
      if (mounted) context.go('/marque-studio');
    } catch (e) {
      if (mounted) setState(() => error = _message(e, st.l));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    return _BrandGate(
      child: Scaffold(
        backgroundColor: FkTokens.white,
        body: SafeArea(
          child: ListView(
            children: [
              FkTopBar(title: l.brandOnboard, trailing: null),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FkSerif(l.commissionRate, size: 32),
                    const SizedBox(height: 8),
                    FkMuted(l.commissionHelp, size: 13),
                    const SizedBox(height: 8),
                    Center(child: FkSerif('${rate.round()} %', size: 64)),
                    Slider(
                      value: rate,
                      min: 0,
                      max: 50,
                      divisions: 50,
                      activeColor: FkTokens.ink,
                      onChanged: (v) => setState(() => rate = v),
                    ),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('0 %', style: TextStyle(fontSize: 10, color: FkTokens.muted)),
                        Text('50 %', style: TextStyle(fontSize: 10, color: FkTokens.muted)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      color: FkTokens.surface,
                      padding: const EdgeInsets.all(12),
                      child: Text(l.commissionExample, style: const TextStyle(fontSize: 13)),
                    ),
                    _error(error),
                    const SizedBox(height: 16),
                    FkBtn(label: l.continueLabel, enabled: !busy, onTap: _save),
                    TextButton(onPressed: () => context.go('/marque-studio'), child: Text(l.cancel)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Boutique ------------------------------------------------------------------------

class BrandDashboardScreen extends StatelessWidget {
  const BrandDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    return _BrandGate(
      child: FkScaffold(
        shell: FkShellKind.brand,
        active: 0,
        body: FkLoad<BrandShopInfo>(
          key: ValueKey('brand-shop-${st.lang}'),
          load: () => st.brandCall(st.brandRepo.shop),
          builder: (context, shop) => _ShopForm(shop: shop),
        ),
      ),
    );
  }
}

class _ShopForm extends StatefulWidget {
  const _ShopForm({required this.shop});
  final BrandShopInfo shop;

  @override
  State<_ShopForm> createState() => _ShopFormState();
}

class _ShopFormState extends State<_ShopForm> {
  late BrandShopInfo shop = widget.shop;
  late final name = TextEditingController(text: shop.name);
  late final bio = TextEditingController(text: shop.bio);
  late final website = TextEditingController(text: shop.website);
  ({Uint8List bytes, String name})? logo;
  ({Uint8List bytes, String name})? cover;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    bio.dispose();
    website.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final st = context.read<FloukaState>();
    final l = st.l;
    final site = _normalizeUrl(website.text);
    if (site.isNotEmpty && !_isHttpUrl(site)) return setState(() => error = l.bInvalidUrl);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final next = await st.brandCall(() => st.brandRepo.updateShop(
            name: name.text.trim(),
            bio: bio.text.trim(),
            website: site,
            logo: logo?.bytes,
            cover: cover?.bytes,
          ));
      if (!mounted) return;
      setState(() {
        shop = next;
        logo = null;
        cover = null;
        website.text = next.website;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.bSaved)));
    } catch (e) {
      if (mounted) setState(() => error = _message(e, l));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _image(String label, String url, Uint8List? picked, double ratio, VoidCallback onPick) {
    final l = l10nOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FkCap(label, size: 10, weight: FontWeight.w700),
        const SizedBox(height: 6),
        AspectRatio(
          aspectRatio: ratio,
          child: ColoredBox(
            color: FkTokens.surface,
            child: picked != null ? Image.memory(picked, fit: BoxFit.cover) : fkImage(url, fit: BoxFit.cover),
          ),
        ),
        TextButton(onPressed: busy ? null : onPick, child: Text(l.bChooseImage)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: FkSerif(l.bTabShop, size: 30)),
            GestureDetector(
              onTap: () async {
                await st.brandSignOut();
                if (context.mounted) context.go('/');
              },
              child: FkCap(l.bSignOut, color: FkTokens.err, weight: FontWeight.w700, size: 10),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (!shop.active)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            color: FkTokens.surface,
            child: FkMuted(l.bPendingReview, size: 12),
          ),
        FkField(label: l.bShopName, controller: name),
        const SizedBox(height: 12),
        FkField(label: l.bDescription, controller: bio),
        const SizedBox(height: 12),
        FkField(label: l.bWebsite, controller: website, hint: l.bWebsiteHelp),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _image(l.bLogo, shop.logo, logo?.bytes, 1, () async {
                final p = await _pickImage(context, l);
                if (p != null && mounted) setState(() => logo = p);
              }),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _image(l.bCover, shop.cover, cover?.bytes, 16 / 9, () async {
                final p = await _pickImage(context, l);
                if (p != null && mounted) setState(() => cover = p);
              }),
            ),
          ],
        ),
        FkMuted(l.bImageHelp, size: 11),
        _error(error),
        const SizedBox(height: 16),
        FkBtn(label: l.bSave, enabled: !busy, onTap: _save),
        const SizedBox(height: 24),
      ],
    );
  }
}

// ---- Produits ------------------------------------------------------------------------

class BrandProductsScreen extends StatefulWidget {
  const BrandProductsScreen({super.key});

  @override
  State<BrandProductsScreen> createState() => _BrandProductsScreenState();
}

class _BrandProductsScreenState extends State<BrandProductsScreen> {
  int reload = 0;

  Future<void> _delete(BrandProductItem p) async {
    final st = context.read<FloukaState>();
    final l = st.l;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l.bConfirmDelete),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.bDelete)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await st.brandCall(() => st.brandRepo.deleteProduct(p.id));
      if (mounted) setState(() => reload++);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(e, l))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    return _BrandGate(
      child: FkScaffold(
        shell: FkShellKind.brand,
        active: 1,
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FkSerif(l.bTabProducts, size: 30),
            const SizedBox(height: 12),
            FkBtn(
              label: l.bAddProduct,
              onTap: () async {
                await context.push('/marque-studio/produits/nouveau');
                if (mounted) setState(() => reload++);
              },
            ),
            const SizedBox(height: 12),
            FkLoad<List<BrandProductItem>>(
              key: ValueKey('brand-products-$reload'),
              load: () => st.brandCall(st.brandRepo.products),
              builder: (context, items) => items.isEmpty
                  ? FkMuted(l.bProductsEmpty)
                  : Column(
                      children: [
                        for (final p in items)
                          FkListRow(
                            lead: SizedBox(width: 48, child: FkPhoto(p.image)),
                            title: p.title,
                            sub: [
                              if (p.price.isNotEmpty) l.price(p.price),
                              p.sourceUrl.isNotEmpty ? p.sourceUrl.replaceFirst(RegExp(r'^https?://'), '') : l.bNoLink,
                            ].join(' · '),
                            trailing: PopupMenuButton<String>(
                              onSelected: (v) async {
                                if (v == 'edit') {
                                  await context.push('/marque-studio/produits/${p.id}', extra: p);
                                  if (mounted) setState(() => reload++);
                                } else {
                                  await _delete(p);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(value: 'edit', child: Text(l.bEdit)),
                                PopupMenuItem(value: 'delete', child: Text(l.bDelete)),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class BrandProductFormScreen extends StatefulWidget {
  const BrandProductFormScreen({super.key, this.product});
  /// Null to add a product.
  final BrandProductItem? product;

  @override
  State<BrandProductFormScreen> createState() => _BrandProductFormScreenState();
}

class _BrandProductFormScreenState extends State<BrandProductFormScreen> {
  late final title = TextEditingController(text: widget.product?.title ?? '');
  late final price = TextEditingController(text: widget.product?.price ?? '');
  late final link = TextEditingController(text: widget.product?.sourceUrl ?? '');
  late final description = TextEditingController(text: widget.product?.description ?? '');
  late int? categoryId = widget.product?.categoryId;
  ({Uint8List bytes, String name})? image;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    for (final c in [title, price, link, description]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final st = context.read<FloukaState>();
    final l = st.l;
    final url = _normalizeUrl(link.text);
    if (url.isNotEmpty && !_isHttpUrl(url)) return setState(() => error = l.bInvalidUrl);
    if (categoryId == null) return setState(() => error = '${l.bCategory} : ${l.bChoose}');
    final editing = widget.product;
    if (editing == null && image == null) return setState(() => error = l.bImageRequired);
    final input = BrandProductInput(
      title: title.text,
      price: price.text.replaceAll(',', '.'),
      categoryId: categoryId!,
      sourceUrl: url,
      description: description.text,
      image: image?.bytes,
      imageName: image?.name,
    );
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await st.brandCall(() => editing == null
          ? st.brandRepo.createProduct(input)
          : st.brandRepo.updateProduct(editing.id, input, oldImageId: editing.imageId));
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) setState(() => error = _message(e, l));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    return _BrandGate(
      child: Scaffold(
        backgroundColor: FkTokens.white,
        body: SafeArea(
          child: ListView(
            children: [
              FkTopBar(
                title: widget.product == null ? l.bAddProduct : l.bEditProduct,
                trailing: FkIconKind.close,
                onTrailing: () => context.pop(),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FkField(label: l.bProductTitle, controller: title),
                    const SizedBox(height: 12),
                    FkField(label: l.bPrice, controller: price),
                    const SizedBox(height: 12),
                    FkCap(l.bCategory, size: 10, weight: FontWeight.w700),
                    FkLoad<List<({int id, String name})>>(
                      key: ValueKey('cats-${st.lang}'),
                      load: () => st.brandRepo.categories(),
                      builder: (context, cats) => DropdownButton<int>(
                        isExpanded: true,
                        value: cats.any((c) => c.id == categoryId) ? categoryId : null,
                        hint: Text(l.bChoose),
                        items: [for (final c in cats) DropdownMenuItem(value: c.id, child: Text(c.name))],
                        onChanged: (v) => setState(() => categoryId = v),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FkField(label: l.bProductLink, controller: link, hint: l.bProductLinkHelp),
                    const SizedBox(height: 12),
                    FkField(label: l.bDescription, controller: description),
                    const SizedBox(height: 12),
                    FkCap(l.bProductImage, size: 10, weight: FontWeight.w700),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: 140,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: ColoredBox(
                          color: FkTokens.surface,
                          child: image != null
                              ? Image.memory(image!.bytes, fit: BoxFit.cover)
                              : fkImage(widget.product?.image ?? ''),
                        ),
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: busy
                            ? null
                            : () async {
                                final p = await _pickImage(context, l);
                                if (p != null && mounted) setState(() => image = p);
                              },
                        child: Text(l.bChooseImage),
                      ),
                    ),
                    FkMuted(l.bImageHelp, size: 11),
                    _error(error),
                    const SizedBox(height: 16),
                    FkBtn(label: l.bSave, enabled: !busy, onTap: _save),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Créateurs -----------------------------------------------------------------------

class BrandCreatorsScreen extends StatefulWidget {
  const BrandCreatorsScreen({super.key});

  @override
  State<BrandCreatorsScreen> createState() => _BrandCreatorsScreenState();
}

class _BrandCreatorsScreenState extends State<BrandCreatorsScreen> {
  CreatorProgram? program;
  List<CreatorRequest>? requests;
  double rate = 10;
  bool auto = false;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final st = context.read<FloukaState>();
    if (!st.brandSignedIn) return;
    try {
      final p = await st.brandCall(st.brandRepo.program);
      final r = await st.brandCall(st.brandRepo.creatorRequests);
      if (!mounted) return;
      setState(() {
        program = p;
        rate = p.defaultRate.clamp(0, 50).toDouble();
        auto = p.autoApprove;
        requests = r;
      });
    } catch (e) {
      if (mounted) setState(() => error = _message(e, st.l));
    }
  }

  Future<void> _saveProgram() async {
    final st = context.read<FloukaState>();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final p = await st.brandCall(() => st.brandRepo.updateProgram(rate: rate, autoApprove: auto));
      if (mounted) {
        setState(() => program = p);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(st.l.bSaved)));
      }
    } catch (e) {
      if (mounted) setState(() => error = _message(e, st.l));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _review(CreatorRequest r, bool approve) async {
    final st = context.read<FloukaState>();
    try {
      final next = await st.brandCall(() => st.brandRepo.reviewRequest(r.id, approve: approve, rate: approve ? rate : null));
      if (mounted) setState(() => requests = next);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(e, st.l))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    return _BrandGate(
      child: FkScaffold(
        shell: FkShellKind.brand,
        active: 2,
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            FkSerif(l.bTabCreators, size: 30),
            FkMuted(l.bCreatorsIntro, size: 12),
            const SizedBox(height: 12),
            if (program == null && error == null)
              const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: FkTokens.ink)))
            else if (program != null) ...[
              FkCap(l.bDefaultRate, size: 10, weight: FontWeight.w700),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: rate,
                      min: 0,
                      max: 50,
                      divisions: 50,
                      activeColor: FkTokens.ink,
                      onChanged: (v) => setState(() => rate = v),
                    ),
                  ),
                  FkSerif('${rate.round()} %', size: 24),
                ],
              ),
              if (program!.canWorkWithCreators)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: FkTokens.ink,
                  title: Text(l.bAutoApprove, style: const TextStyle(fontSize: 13)),
                  value: auto,
                  onChanged: (v) => setState(() => auto = v),
                ),
              FkBtn(label: l.bSave, outline: true, enabled: !busy, onTap: _saveProgram),
              const SizedBox(height: 16),
              if ((requests ?? []).isEmpty)
                FkMuted(l.bNoRequests)
              else
                for (final r in requests!)
                  FkListRow(
                    title: '${r.creatorName.isNotEmpty ? r.creatorName : '@${r.creatorHandle}'} · ${r.productTitle}',
                    sub: switch (r.status) {
                      'approved' => '${l.bStatusApproved}${r.rate == null ? '' : ' · ${r.rate!.round()} %'}',
                      'rejected' => l.bStatusRejected,
                      _ => l.bStatusPending,
                    },
                    trailing: r.status == 'pending'
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(onPressed: () => _review(r, true), child: Text(l.bApprove)),
                              TextButton(onPressed: () => _review(r, false), child: Text(l.bReject)),
                            ],
                          )
                        : null,
                    onTap: () => context.push('/shop/${r.creatorHandle}'),
                  ),
            ],
            _error(error),
          ],
        ),
      ),
    );
  }
}
