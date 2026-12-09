import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:flouka/core/creator_rules.dart';
import 'package:flouka/core/env.dart';
import 'package:flouka/core/l10n.dart';
import 'package:flouka/core/tokens.dart';
import 'package:flouka/data/api/api_client.dart';
import 'package:flouka/data/creator_models.dart';
import 'package:flouka/data/models.dart';
import 'package:flouka/data/photos.dart';
import 'package:flouka/state/flouka_state.dart';
import 'package:flouka/widgets/fk_icons.dart';
import 'package:flouka/widgets/fk_widgets.dart';

const _maxPhotoBytes = 5 * 1024 * 1024;

/// A photo from the gallery as bytes, or null (cancelled / too big: [onTooBig]).
Future<({List<int> bytes, String name})?> _pickPhoto(VoidCallback onTooBig) async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 90);
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > _maxPhotoBytes) {
    onTooBig();
    return null;
  }
  return (bytes: bytes.toList(), name: file.name.isEmpty ? 'photo.jpg' : file.name);
}

void _toast(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

String _apiMessage(Object e, String fallback) => e is ApiException && e.message != 'Server Error' ? e.message : fallback;

// ---- Sign-in ---------------------------------------------------------------------

/// Google, Apple (iOS) or a 6-digit code sent by e-mail, like the website. No SMS.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.brand = false, this.shopper = false});
  final bool brand;
  /// Opened from Favoris: sign in and come back, no creator onboarding.
  final bool shopper;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  late int role; // 0 creator, 1 brand
  final email = TextEditingController();
  final otp = List.generate(6, (_) => TextEditingController());
  String? error;
  bool codeSent = false;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    role = widget.brand ? 1 : 0;
  }

  @override
  void dispose() {
    email.dispose();
    for (final c in otp) {
      c.dispose();
    }
    super.dispose();
  }

  AccountRole get _role => widget.shopper
      ? AccountRole.shopper
      : role == 1
          ? AccountRole.brand
          : AccountRole.creator;

  Future<void> _done(FloukaState st) async {
    if (!mounted) return;
    switch (_role) {
      case AccountRole.shopper:
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/');
        }
      case AccountRole.brand:
        context.go('/brand/onboarding');
      case AccountRole.creator:
        context.go(st.creator != null ? '/studio' : '/onboarding');
    }
  }

  Future<void> _run(Future<void> Function(FloukaState st) action, String failure) async {
    final st = context.read<FloukaState>();
    st.pendingRole = _role;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action(st);
    } catch (e) {
      if (mounted) setState(() => error = _apiMessage(e, failure));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _google() => _run((st) async {
        if (!st.live) {
          await st.signIn(role: _role, provider: 'google-demo');
          return _done(st);
        }
        final env = FkEnv.instance;
        final g = GoogleSignIn.instance;
        await g.initialize(
          serverClientId: env.googleServerClientId.isEmpty ? null : env.googleServerClientId,
          clientId: !kIsWeb && Platform.isIOS && env.googleIosClientId.isNotEmpty ? env.googleIosClientId : null,
        );
        final GoogleSignInAccount account;
        try {
          account = await g.authenticate();
        } on GoogleSignInException catch (e) {
          if (e.code == GoogleSignInExceptionCode.canceled) return;
          rethrow;
        }
        final idToken = account.authentication.idToken;
        if (idToken == null) throw ApiException(st.l.googleLoginFailed);
        final user = await st.repo.signInWithGoogle(idToken, name: account.displayName);
        await st.signedInWith(user, 'google');
        await _done(st);
      }, context.read<FloukaState>().l.googleLoginFailed);

  Future<void> _apple() => _run((st) async {
        if (!st.live) {
          await st.signIn(role: _role, provider: 'apple-demo');
          return _done(st);
        }
        // The API checks that the token carries sha256(nonce).
        final random = Random.secure();
        final nonce = base64Url.encode(List<int>.generate(32, (_) => random.nextInt(256)));
        final AuthorizationCredentialAppleID cred;
        try {
          cred = await SignInWithApple.getAppleIDCredential(
            scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
            nonce: sha256.convert(utf8.encode(nonce)).toString(),
          );
        } on SignInWithAppleAuthorizationException catch (e) {
          if (e.code == AuthorizationErrorCode.canceled) return;
          rethrow;
        }
        final token = cred.identityToken;
        if (token == null) throw ApiException(st.l.appleLoginFailed);
        final name = [cred.givenName, cred.familyName].whereType<String>().join(' ').trim();
        final user = await st.repo.signInWithApple(token, name: name.isEmpty ? null : name, nonce: nonce);
        await st.signedInWith(user, 'apple');
        await _done(st);
      }, context.read<FloukaState>().l.appleLoginFailed);

  bool get _emailValid => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(email.text.trim());

  Future<void> _sendCode() async {
    final l = context.read<FloukaState>().l;
    if (!_emailValid) {
      setState(() => error = l.emailInvalid);
      return;
    }
    await _run((st) async {
      await st.repo.sendEmailCode(email.text, st.l.code);
      if (mounted) setState(() => codeSent = true);
    }, l.otpSendFailed);
  }

  Future<void> _checkCode() async {
    final code = otp.map((c) => c.text).join();
    if (!RegExp(r'^\d{6}$').hasMatch(code) || busy) return;
    await _run((st) async {
      if (!st.live) {
        await st.signIn(role: _role, provider: 'email-demo', email: email.text);
        return _done(st);
      }
      final user = await st.repo.checkEmailCode(email.text, code);
      await st.signedInWith(user, 'email');
      await _done(st);
    }, context.read<FloukaState>().l.wrongCode);
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    // Guideline 4.8: Sign in with Apple wherever another social login is offered on iOS.
    final showApple = !st.live || (!kIsWeb && Platform.isIOS);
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
            const SizedBox(height: 20),
            const Center(child: FkSerif('Flouka', size: 56)),
            const SizedBox(height: 8),
            Center(child: FkMuted(l.loginTitle, size: 14)),
            const SizedBox(height: 4),
            Center(child: FkMuted(l.loginHintNoPassword, size: 12)),
            const SizedBox(height: 16),
            if (!widget.shopper) ...[
              FkChips(items: [l.roleCreator, l.roleBrand], active: role, onSelect: (i) => setState(() => role = i)),
              const SizedBox(height: 16),
            ],
            FkBtn(label: l.continueGoogle, onTap: busy ? null : _google),
            if (showApple) ...[
              const SizedBox(height: 8),
              FkBtn(label: l.continueApple, outline: true, onTap: busy ? null : _apple),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(child: Divider(color: FkTokens.line)),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: FkMuted(l.or)),
                const Expanded(child: Divider(color: FkTokens.line)),
              ],
            ),
            const SizedBox(height: 12),
            if (!codeSent) ...[
              FkField(label: l.emailLabel, controller: email),
              const SizedBox(height: 12),
              FkBtn(label: l.sendEmailCode, outline: true, onTap: busy ? null : _sendCode),
            ] else ...[
              FkMuted('${l.codeSentTo} ${email.text.trim()}', size: 13),
              const SizedBox(height: 4),
              FkMuted(l.codeExpiry, size: 11),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < 6; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: otp[i],
                        autofocus: i == 0,
                        textAlign: TextAlign.center,
                        maxLength: 1,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        style: const TextStyle(fontFamily: FkTokens.serif, fontSize: 24),
                        decoration: const InputDecoration(
                          counterText: '',
                          enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: FkTokens.line)),
                          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: FkTokens.ink)),
                        ),
                        onChanged: (v) {
                          if (v.isNotEmpty && i < 5) FocusScope.of(context).nextFocus();
                          _checkCode();
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  TextButton(onPressed: busy ? null : _sendCode, child: Text(l.resendCode)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() {
                      codeSent = false;
                      for (final c in otp) {
                        c.clear();
                      }
                    }),
                    child: Text(l.changeEmail),
                  ),
                ],
              ),
            ],
            if (busy)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: FkTokens.ink))),
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(error!, style: const TextStyle(color: FkTokens.err, fontSize: 12)),
              ),
            const SizedBox(height: 16),
            FkMuted(l.legalContinue, size: 11),
            TextButton(onPressed: () => context.push('/legal/privacy'), child: Text(l.privacy)),
          ],
        ),
      ),
    );
  }
}

// ---- Sign-up as a creator ---------------------------------------------------------

/// Two fields, like the website: a handle (checked live) and Instagram or TikTok.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

enum _HandleState { idle, checking, available, taken, invalid }

class _OnboardingScreenState extends State<OnboardingScreen> {
  final handle = TextEditingController();
  final social = TextEditingController();
  _HandleState handleState = _HandleState.idle;
  Timer? _debounce;
  bool busy = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final st = context.read<FloukaState>();
    handle.text = CreatorRules.suggestHandle(st.session?.displayName, st.session?.email);
    handle.addListener(_onHandle);
    if (handle.text.isNotEmpty) _onHandle();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    handle.dispose();
    social.dispose();
    super.dispose();
  }

  void _onHandle() {
    _debounce?.cancel();
    final raw = handle.text;
    final clean = CreatorRules.cleanHandle(raw);
    if (raw.trim().isEmpty) return setState(() => handleState = _HandleState.idle);
    if (clean == null) return setState(() => handleState = _HandleState.invalid);
    setState(() => handleState = _HandleState.checking);
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final ok = await context.read<FloukaState>().repo.handleAvailable(clean);
        if (mounted && CreatorRules.cleanHandle(handle.text) == clean) {
          setState(() => handleState = ok ? _HandleState.available : _HandleState.taken);
        }
      } catch (_) {
        if (mounted) setState(() => handleState = _HandleState.idle);
      }
    });
  }

  Future<void> _submit() async {
    final st = context.read<FloukaState>();
    final l = st.l;
    final clean = CreatorRules.cleanHandle(handle.text);
    if (clean == null) return setState(() => error = l.handleInvalid);
    if (handleState == _HandleState.taken) return setState(() => error = l.handleTaken);
    final detected = CreatorRules.detectSocial(social.text);
    if (detected.username.isEmpty) return setState(() => error = l.socialRequired);
    if (!CreatorRules.isValidSocial(detected.username)) return setState(() => error = l.socialInvalid);
    final network = detected.network ?? 'instagram';
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await st.applyAsCreator(
        handle: clean,
        instagram: network == 'instagram' ? detected.username : null,
        tiktok: network == 'tiktok' ? detected.username : null,
      );
      if (mounted) context.go('/studio/add');
    } catch (e) {
      if (mounted) setState(() => error = _apiMessage(e, l.tryAgain));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    if (!st.signedIn) return const _SignInFirst();
    if (st.creator != null) return const _GoTo('/studio');
    final hint = switch (handleState) {
      _HandleState.checking => '…',
      _HandleState.available => l.handleAvailable,
      _HandleState.taken => l.handleTaken,
      _HandleState.invalid => l.handleInvalid,
      _HandleState.idle => l.handleHelp,
    };
    final bad = handleState == _HandleState.taken || handleState == _HandleState.invalid;
    final detected = CreatorRules.detectSocial(social.text);
    final socialHint = detected.network == 'tiktok'
        ? l.socialTiktok
        : detected.network == 'instagram'
            ? l.socialInstagram
            : l.socialHelp;
    final preview = CreatorRules.cleanHandle(handle.text) ?? handle.text.trim();
    return Scaffold(
      backgroundColor: FkTokens.white,
      body: SafeArea(
        child: ListView(
          children: [
            const FkTopBar(trailing: null),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FkSerif(l.applyKicker, size: 15, italic: true),
                  FkSerif('${l.applyTitle} ${l.applyTitleEm}', size: 32),
                  const SizedBox(height: 16),
                  FkField(
                    label: l.handleLabel,
                    controller: handle,
                    ok: handleState == _HandleState.available,
                    hint: bad ? null : hint,
                    error: bad ? hint : null,
                  ),
                  const SizedBox(height: 12),
                  FkField(label: l.socialLabel, controller: social, hint: socialHint),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(border: Border.all(color: FkTokens.line)),
                    child: Row(
                      children: [
                        FkAvatar(letter: FkPhotos.initials(st.session?.displayName, preview), size: 56),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FkSerif(st.session?.displayName.isNotEmpty == true ? st.session!.displayName : preview, size: 22),
                              FkMuted('flouka.app/shop/${preview.isEmpty ? '…' : preview}', size: 11),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(error!, style: const TextStyle(color: FkTokens.err, fontSize: 12)),
                    ),
                  const SizedBox(height: 16),
                  FkBtn(
                    label: busy ? l.applySending : l.applyCta,
                    enabled: !busy && !bad,
                    onTap: _submit,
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

class _SignInFirst extends StatelessWidget {
  const _SignInFirst();

  @override
  Widget build(BuildContext context) {
    final l = l10nOf(context);
    return Scaffold(
      backgroundColor: FkTokens.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FkSerif(l.loginRequired, size: 28, center: true),
                const SizedBox(height: 12),
                FkBtn(label: l.signInCta, onTap: () => context.go('/auth')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoTo extends StatefulWidget {
  const _GoTo(this.location);
  final String location;

  @override
  State<_GoTo> createState() => _GoToState();
}

class _GoToState extends State<_GoTo> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go(widget.location);
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(backgroundColor: FkTokens.white);
}

/// Pending and blocked shops: the same notice as the website.
class _ShopStatus extends StatelessWidget {
  const _ShopStatus({required this.profile});
  final CreatorProfile profile;

  @override
  Widget build(BuildContext context) {
    final l = l10nOf(context);
    if (profile.approved) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      color: FkTokens.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FkCap(profile.blocked ? l.blockedText : l.pendingTitle, weight: FontWeight.w700, color: profile.blocked ? FkTokens.err : FkTokens.ink),
          if (!profile.blocked) ...[
            const SizedBox(height: 4),
            FkMuted(l.pendingText, size: 12),
          ],
        ],
      ),
    );
  }
}

// ---- Paste a product link ---------------------------------------------------------

enum _PastePhase { idle, reading, preview, adding, done }

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final url = TextEditingController();
  final title = TextEditingController();
  _PastePhase phase = _PastePhase.idle;
  PastePreview? preview;
  PasteResult? result;
  ({List<int> bytes, String name})? photo;
  String? error;

  @override
  void dispose() {
    url.dispose();
    title.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final st = context.read<FloukaState>();
    final l = st.l;
    final link = CreatorRules.extractProductUrl(url.text);
    if (link == null) return setState(() => error = l.pasteInvalid);
    setState(() {
      phase = _PastePhase.reading;
      error = null;
    });
    try {
      final p = await st.repo.resolveProductUrl(link);
      if (!mounted) return;
      title.text = p.title;
      setState(() {
        preview = p;
        photo = null;
        phase = _PastePhase.preview;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = CreatorRules.pasteMessage(l, CreatorRules.pasteReason(e));
          phase = _PastePhase.idle;
        });
      }
    }
  }

  Future<void> _add() async {
    final st = context.read<FloukaState>();
    final l = st.l;
    final p = preview;
    if (p == null) return;
    setState(() {
      phase = _PastePhase.adding;
      error = null;
    });
    try {
      final r = await st.repo.addProductFromUrl(
        p.token,
        title: p.editable ? title.text : null,
        image: photo?.bytes,
        imageName: photo?.name,
      );
      await st.analytics.event('produit_ajoute', {'kind': p.kind});
      if (mounted) {
        setState(() {
          result = r;
          phase = _PastePhase.done;
        });
      }
    } catch (e) {
      final reason = CreatorRules.pasteReason(e);
      if (mounted) {
        setState(() {
          error = CreatorRules.pasteMessage(l, reason);
          // An expired preview cannot be confirmed: back to the field.
          phase = reason == 'expired' ? _PastePhase.idle : _PastePhase.preview;
          if (reason == 'expired') preview = null;
        });
      }
    }
  }

  void _again() => setState(() {
        url.clear();
        title.clear();
        preview = null;
        result = null;
        photo = null;
        error = null;
        phase = _PastePhase.idle;
      });

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    if (!st.signedIn) return const _SignInFirst();
    return Scaffold(
      backgroundColor: FkTokens.white,
      body: SafeArea(
        child: ListView(
          children: [
            FkTopBar(
              title: l.addProduct,
              trailing: FkIconKind.close,
              onTrailing: () => context.canPop() ? context.pop() : context.go('/studio'),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (phase == _PastePhase.done && result != null)
                    ..._done(l, result!)
                  else if (preview != null && phase != _PastePhase.idle && phase != _PastePhase.reading)
                    ..._preview(l, preview!)
                  else
                    ..._field(l),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(error!, style: const TextStyle(color: FkTokens.err, fontSize: 12)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _field(L10n l) => [
        FkSerif(l.pasteKicker, size: 15, italic: true),
        FkSerif(l.pasteTitle, size: 30),
        const SizedBox(height: 8),
        FkMuted(l.pasteHelp, size: 13),
        const SizedBox(height: 16),
        FkField(label: l.pasteLabel, controller: url, hint: 'https://…'),
        const SizedBox(height: 12),
        FkBtn(
          label: phase == _PastePhase.reading ? l.pasteReading : l.pasteButton,
          enabled: phase != _PastePhase.reading,
          onTap: _read,
        ),
      ];

  List<Widget> _preview(L10n l, PastePreview p) => [
        FkSerif(l.pastePreviewTitle, size: 28),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(border: Border.all(color: FkTokens.line)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 96,
                child: photo != null
                    ? AspectRatio(aspectRatio: 1, child: Image.memory(Uint8List.fromList(photo!.bytes), fit: BoxFit.cover))
                    : FkPhoto(p.image),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FkCap(p.brandName.toUpperCase(), color: FkTokens.muted, size: 9),
                    Text(p.editable ? title.text : p.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    FkMuted(p.price.isEmpty ? l.pasteNoPrice : l.price(p.price)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (p.editable)
          FkField(label: l.pasteNameLabel, controller: title)
        else
          FkMuted(l.pasteNameLocked, size: 12),
        if (p.kind == 'new') ...[
          const SizedBox(height: 8),
          FkBtn(
            label: l.pastePhotoChange,
            outline: true,
            small: true,
            onTap: () async {
              final picked = await _pickPhoto(() => _toast(context, l.changePhotoSize));
              if (picked != null && mounted) setState(() => photo = picked);
            },
          ),
        ],
        const SizedBox(height: 12),
        if (p.alreadyInShop) FkMuted(l.pasteAlready, size: 12) else FkMuted(l.pasteInstant, size: 12),
        const SizedBox(height: 12),
        FkBtn(
          label: phase == _PastePhase.adding ? l.pasteAdding : l.pasteConfirm,
          enabled: phase != _PastePhase.adding && !p.alreadyInShop,
          onTap: _add,
        ),
        TextButton(onPressed: _again, child: Text(l.cancel)),
      ];

  List<Widget> _done(L10n l, PasteResult r) {
    final link = r.trackedLink?.toString() ?? '';
    return [
      FkSerif(l.pasteReadyTitle, size: 30),
      const SizedBox(height: 8),
      FkMuted(r.linkActive ? l.pasteReadyShop : l.pasteReadyPending, size: 13),
      const SizedBox(height: 16),
      if (link.isNotEmpty)
        FkListRow(
          title: l.pasteYourLink,
          sub: link,
          trailing: const FkIcon(FkIconKind.copy),
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: link));
            if (mounted) _toast(context, l.copied);
          },
        ),
      const SizedBox(height: 12),
      FkBtn(label: l.pasteAnother, outline: true, onTap: _again),
      const SizedBox(height: 8),
      FkBtn(label: l.pasteDone, onTap: () => context.go('/studio')),
    ];
  }
}

// ---- My shop: the selection ------------------------------------------------------

class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  List<SelectionItem>? items;
  String? error;

  @override
  void initState() {
    super.initState();
    _load(() => context.read<FloukaState>().repo.selection());
  }

  Future<void> _load(Future<List<SelectionItem>> Function() fn) async {
    final l = context.read<FloukaState>().l;
    try {
      final next = await fn();
      if (mounted) {
        setState(() {
          items = next;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = _apiMessage(e, l.tryAgain));
    }
  }

  void _move(int index, int by) {
    final list = items!;
    final to = index + by;
    if (to < 0 || to >= list.length) return;
    final ids = [for (final s in list) s.productId];
    final id = ids.removeAt(index);
    ids.insert(to, id);
    _load(() => context.read<FloukaState>().repo.reorderSelection(ids));
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    if (!st.signedIn) return const _SignInFirst();
    if (st.live && st.creator == null) return const _GoTo('/onboarding');
    final profile = st.creator;
    final handle = st.myHandle;
    return FkScaffold(
      shell: FkShellKind.creator,
      active: 0,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(
          children: [
            Expanded(child: FkSerif(l.myShop, size: 28, maxLines: 1)),
            const SizedBox(width: 12),
            if (handle.isNotEmpty)
              GestureDetector(
                onTap: () => context.push('/shop/$handle'),
                child: FkCap(l.preview, weight: FontWeight.w700),
              ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          const SizedBox(height: 8),
          if (profile != null) _ShopStatus(profile: profile),
          FkBtn(label: l.addProduct.toUpperCase(), onTap: () => context.push('/studio/add')),
          const SizedBox(height: 12),
          if (error != null) Text(error!, style: const TextStyle(color: FkTokens.err, fontSize: 12)),
          if (items == null && error == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: FkTokens.ink))),
            )
          else if (items != null && items!.isEmpty) ...[
            FkSerif(l.firstProducts, size: 22),
            FkMuted(l.emptySelection),
          ] else if (items != null)
            for (var i = 0; i < items!.length; i++) _SelectionRow(
                item: items![i],
                onUp: i == 0 ? null : () => _move(i, -1),
                onDown: i == items!.length - 1 ? null : () => _move(i, 1),
                onRemove: () => _load(() => st.repo.removeFromSelection(items![i].productId)),
              ),
          const SizedBox(height: 10),
          FkMuted(l.reorderHint, size: 11),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _SelectionRow extends StatelessWidget {
  const _SelectionRow({required this.item, this.onUp, this.onDown, required this.onRemove});
  final SelectionItem item;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l = l10nOf(context);
    final status = switch (item.status) {
      'approved' => l.pickApproved,
      'rejected' => l.pickRejected,
      _ => l.pickPending,
    };
    final link = item.trackedLink?.toString();
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: FkTokens.line))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 56, child: FkPhoto(item.image)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                if (item.price.isNotEmpty) FkMuted(l.price(item.price)),
                FkCap(status, size: 9, color: item.status == 'rejected' ? FkTokens.err : FkTokens.muted),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 14,
                  children: [
                    if (link != null)
                      GestureDetector(
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: link));
                          if (context.mounted) _toast(context, l.copied);
                        },
                        child: FkCap(l.copyLink, weight: FontWeight.w700, size: 10),
                      ),
                    if (onUp != null) GestureDetector(onTap: onUp, child: FkCap(l.moveUp, size: 10)),
                    if (onDown != null) GestureDetector(onTap: onDown, child: FkCap(l.moveDown, size: 10)),
                    GestureDetector(onTap: onRemove, child: FkCap(l.remove, size: 10, color: FkTokens.err)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---- Stats --------------------------------------------------------------------------

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  static const _days = [7, 30, 90];
  int range = 1;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    if (!st.signedIn) return const _SignInFirst();
    final profile = st.creator;
    return FkScaffold(
      shell: FkShellKind.creator,
      active: 1,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FkSerif(l.dashboard, size: 30),
          const SizedBox(height: 12),
          if (profile != null && !profile.approved)
            // The API keeps the dashboard for approved shops.
            _ShopStatus(profile: profile)
          else ...[
            FkChips(items: [l.days7, l.days30, l.days90], active: range, onSelect: (i) => setState(() => range = i)),
            const SizedBox(height: 12),
            FkLoad<CreatorDashboard>(
              key: ValueKey('dash-${_days[range]}'),
              load: () => st.repo.dashboard(_days[range]),
              builder: (context, d) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.2,
                    children: [
                      FkStat(label: l.visits, value: '${d.clicks}'),
                      FkStat(label: l.ordersLabel, value: '${d.orders}'),
                      FkStat(label: l.earnedLabel, value: l.price(d.commissionEarned.round().toString())),
                      FkStat(label: l.pendingMoney, value: l.price(d.commissionPending.round().toString())),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (d.clicks == 0)
                    FkMuted(l.noClicks, size: 12)
                  else ...[
                    FkCap(l.clicksPerDay, color: FkTokens.muted, size: 10),
                    FkSpark(values: d.clicksByDay),
                    const SizedBox(height: 12),
                    FkCap(l.topProducts, color: FkTokens.muted, size: 10),
                    for (final p in d.topProducts)
                      FkListRow(title: p.title, trailing: Text('${p.clicks}', style: const TextStyle(fontSize: 12))),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---- Profile ------------------------------------------------------------------------

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool saving = false;

  Future<void> _changePhoto() async {
    final st = context.read<FloukaState>();
    final l = st.l;
    final picked = await _pickPhoto(() => _toast(context, l.changePhotoSize));
    if (picked == null) return;
    setState(() => saving = true);
    try {
      st.setCreator(await st.repo.updateCreatorAvatar(picked.bytes, picked.name));
    } catch (e) {
      if (mounted) _toast(context, _apiMessage(e, l.changePhotoError));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    if (!st.signedIn) return const _SignInFirst();
    final profile = st.creator;
    final name = profile?.name.isNotEmpty == true ? profile!.name : st.session?.displayName ?? '';
    final link = profile?.shopLink(FkEnv.instance.siteUrl) ?? '${FkEnv.instance.siteUrl}/shop/${st.myHandle}';
    final socials = [
      if (profile?.instagram.isNotEmpty == true) '@${profile!.instagram}',
      if (profile?.tiktok.isNotEmpty == true) 'TikTok @${profile!.tiktok}',
    ].join(' · ');
    return FkScaffold(
      shell: FkShellKind.creator,
      active: 2,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Column(
            children: [
              FkAvatar(asset: profile?.avatar, letter: FkPhotos.initials(name, profile?.handle), size: 88),
              const SizedBox(height: 8),
              FkSerif(name, size: 28),
              GestureDetector(
                onTap: saving || profile == null ? null : _changePhoto,
                child: FkCap(saving ? '…' : l.changePhoto, color: FkTokens.muted, size: 10),
              ),
              if (profile != null) ...[
                const SizedBox(height: 4),
                FkMuted(l.changePhotoHint, size: 10),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (profile != null) _ShopStatus(profile: profile),
          FkListRow(title: l.displayName, sub: name),
          if (st.session?.email.isNotEmpty == true) FkListRow(title: l.emailLabel, sub: st.session!.email),
          FkListRow(
            title: l.myShopLink,
            sub: link.replaceFirst('https://', ''),
            trailing: const FkIcon(FkIconKind.copy),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: link));
              if (context.mounted) _toast(context, l.copied);
            },
          ),
          FkListRow(
            title: l.share,
            trailing: const FkIcon(FkIconKind.share),
            onTap: () => SharePlus.instance.share(ShareParams(text: link)),
          ),
          if (socials.isNotEmpty) FkListRow(title: l.socials, sub: socials),
          FkListRow(
            title: l.language,
            sub: st.rtl ? 'العربية' : 'Français',
            trailing: const FkIcon(FkIconKind.chev, color: FkTokens.muted),
            onTap: () => st.setLang(st.rtl ? AppLang.fr : AppLang.ar),
          ),
          FkListRow(title: l.help, sub: 'FAQ', trailing: const FkIcon(FkIconKind.chev, color: FkTokens.muted), onTap: () => context.push('/legal/how')),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () async {
              await st.signOut();
              if (context.mounted) context.go('/');
            },
            child: FkCap(l.logout, color: FkTokens.err, weight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          GestureDetector(onTap: () => context.push('/account/delete'), child: FkCap(l.deleteAccount, color: FkTokens.err)),
        ],
      ),
    );
  }
}
