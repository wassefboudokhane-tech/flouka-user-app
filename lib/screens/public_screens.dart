import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flouka/core/env.dart';
import 'package:flouka/core/outbound.dart';
import 'package:flouka/core/tokens.dart';
import 'package:flouka/data/catalog.dart';
import 'package:flouka/data/categories.dart';
import 'package:flouka/data/models.dart';
import 'package:flouka/data/photos.dart';
import 'package:flouka/state/flouka_state.dart';
import 'package:flouka/widgets/fk_icons.dart';
import 'package:flouka/widgets/fk_widgets.dart';

const _heroTextShadows = <Shadow>[
  Shadow(color: Color(0x8C000000), blurRadius: 12, offset: Offset(0, 1)),
];

Widget _grid(List<Product> products, {String? creatorHandle, EdgeInsets padding = EdgeInsets.zero}) => GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      padding: padding,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 2,
      crossAxisSpacing: 2,
      childAspectRatio: 0.62,
      children: [for (final p in products) FkProductCard(product: p, creatorHandle: creatorHandle)],
    );

/// A creator portrait, or Flouka initials when there is no usable photo.
Widget _portrait(Creator c, {double ratio = 3 / 4, double initials = 72}) => FkPhoto(
      c.photo,
      ratio: ratio,
      fallback: FkInitials(FkPhotos.initials(c.nameFr, c.handle), size: initials),
    );

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    return FkScaffold(
      header: const FkHeader(),
      body: FkLoad<HomeFeed>(
        key: ValueKey(st.lang),
        load: st.repo.home,
        builder: (context, feed) => ListView(
          children: [
            if (feed.creators.isNotEmpty) _portrait(feed.creators[feed.creators.length > 2 ? 2 : 0], ratio: 4 / 5, initials: 120),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FkSerif(l.tagline, size: 34),
                  const SizedBox(height: 8),
                  FkMuted(l.taglineHint, size: 11),
                  const SizedBox(height: 12),
                  FkBtn(label: l.createShop, onTap: () => context.push(st.signedIn ? '/onboarding' : '/auth')),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () => context.push('/auth?role=brand'),
                    child: Text(
                      l.iAmBrand,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                        decoration: TextDecoration.underline,
                        decorationColor: FkTokens.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // The website shows the categories right under the hero.
            const _CategoryTiles(),
            if (feed.creators.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: FkCap(l.creatorsToFollow, weight: FontWeight.w700),
              ),
              _CreatorRail(creators: feed.creators),
            ],
            if (feed.collections.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FkCap(l.collectionsNow, weight: FontWeight.w700),
                    const SizedBox(height: 12),
                    FkCollectionCard(collection: feed.collections.first),
                  ],
                ),
              )
            else if (feed.products.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FkCap(l.collectionsNow, weight: FontWeight.w700),
                    const SizedBox(height: 12),
                    _grid(feed.products.take(6).toList()),
                  ],
                ),
              ),
            if (feed.brands.isNotEmpty && st.live)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FkCap(l.brandsTitle, weight: FontWeight.w700),
                    for (final b in feed.brands)
                      FkListRow(
                        lead: FkAvatar(asset: b.logo, letter: b.letter, size: 40),
                        title: b.name(st.rtl),
                        sub: b.city,
                        trailing: const FkIcon(FkIconKind.chev, color: FkTokens.muted),
                        onTap: () => context.push('/marque/${b.slug}'),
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

/// The 16 editorial categories, with "Bientôt" on the empty ones (web parity).
class _CategoryTiles extends StatelessWidget {
  const _CategoryTiles();

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    final site = FkEnv.instance.siteUrl;
    Widget tiles(Map<String, int> counts) => GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
          childAspectRatio: 0.78,
          children: [
            for (final c in FkCategories.covers)
              GestureDetector(
                onTap: () => context.push('/categorie/${c.slug}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Stack(
                      children: [
                        FkPhoto(st.live ? c.tileUrl(site) : ''),
                        if (counts.isNotEmpty && (counts[c.slug] ?? 0) == 0)
                          PositionedDirectional(
                            start: 8,
                            top: 8,
                            child: Container(
                              color: FkTokens.white,
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              child: FkCap(l.comingSoon, size: 9, weight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Center(child: FkSerif(l.shopKicker, size: 13, italic: true)),
                    Center(child: FkSerif(c.label(st.rtl), size: 20, maxLines: 1)),
                  ],
                ),
              ),
          ],
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FkSerif(l.shopBy, size: 15, italic: true),
          FkSerif(l.categoryTitle, size: 30),
          FkMuted(l.categoryText),
          const SizedBox(height: 12),
          FkLoad<Map<String, int>>(
            key: ValueKey('categories-${st.lang}'),
            load: st.repo.categoryCounts,
            builder: (context, counts) => tiles(counts),
          ),
        ],
      ),
    );
  }
}

class CategoryScreen extends StatelessWidget {
  const CategoryScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    final cover = FkCategories.find(slug);
    if (cover == null) return const _NotFound();
    return FkScaffold(
      body: ListView(
        children: [
          FkTopBar(
            title: cover.label(st.rtl),
            onTrailing: () => SharePlus.instance.share(
              ShareParams(text: '${FkEnv.instance.siteUrl}/shop?category=${cover.slug}'),
            ),
          ),
          FkLoad<List<Product>>(
            key: ValueKey('cat-$slug-${st.lang}'),
            load: () => st.repo.categoryProducts(slug),
            builder: (context, products) => products.isEmpty
                ? Padding(padding: const EdgeInsets.all(32), child: Center(child: FkMuted(l.comingSoon, size: 14)))
                : _grid(products, padding: const EdgeInsets.fromLTRB(0, 8, 0, 24)),
          ),
        ],
      ),
    );
  }
}

class _CreatorRail extends StatelessWidget {
  const _CreatorRail({required this.creators});
  final List<Creator> creators;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    return SizedBox(
      height: 310,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        itemCount: creators.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final c = creators[i];
          final on = st.following.contains(c.handle);
          return SizedBox(
            width: 128,
            child: GestureDetector(
              onTap: () => context.push('/shop/${c.handle}'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _portrait(c, initials: 40),
                  const SizedBox(height: 5),
                  FkSerif(c.name(st.rtl), size: 17, maxLines: 1),
                  FkMuted('${c.productCount}'),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () => st.toggleFollow(c.handle, creator: c),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      decoration: BoxDecoration(
                        border: Border.all(color: FkTokens.ink),
                        borderRadius: BorderRadius.circular(999),
                        color: on ? FkTokens.ink : FkTokens.white,
                      ),
                      child: Text(
                        on ? l.following : l.follow,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: on ? FkTokens.white : FkTokens.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class CreatorScreen extends StatelessWidget {
  const CreatorScreen({super.key, required this.handle});
  final String handle;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    return FkLoad<Shop?>(
      key: ValueKey('shop-$handle-${st.lang}'),
      load: () => st.repo.shop(handle),
      empty: const _NotFound(),
      builder: (context, shop) => _CreatorShop(shop: shop!),
    );
  }
}

class _CreatorShop extends StatefulWidget {
  const _CreatorShop({required this.shop});
  final Shop shop;

  @override
  State<_CreatorShop> createState() => _CreatorShopState();
}

class _CreatorShopState extends State<_CreatorShop> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    context.read<FloukaState>().analytics.event('vue_boutique', {'handle': widget.shop.creator.handle});
  }

  Future<void> _openSocial(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    final shop = widget.shop;
    final creator = shop.creator;
    final demo = !st.live;
    // Live shops: "Tout" then one tab per collection. Demo: the mock-up tabs.
    final tabs = demo
        ? (st.rtl ? DemoCatalog.nourTabsAr : DemoCatalog.nourTabsFr)
        : [l.tabAll.toUpperCase(), for (final c in shop.collections) c.title(st.rtl).toUpperCase()];
    final selected = !demo && tab > 0 && tab <= shop.collections.length ? shop.collections[tab - 1] : null;
    final products = selected == null ? shop.products : shop.productsFor(selected);
    final hero = shop.cover.isNotEmpty ? shop.cover : creator.photo;
    return FkScaffold(
      showBar: true,
      body: ListView(
        children: [
          Stack(
            children: [
              FkPhoto(hero, ratio: 3 / 4, fallback: FkInitials(FkPhotos.initials(creator.nameFr, creator.handle), size: 120)),
              const Positioned.fill(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FractionallySizedBox(
                    heightFactor: 0.46,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00000000),
                            Color(0x8C000000),
                            Color(0xC7000000),
                          ],
                          stops: [0, 0.42, 1],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 88,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x6B000000), Color(0x00000000)],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
                  child: Column(
                    children: [
                      FkSerif(
                        l.selectedBy,
                        size: 16,
                        italic: true,
                        color: FkTokens.white,
                        center: true,
                        shadows: _heroTextShadows,
                      ),
                      FkSerif(
                        creator.name(st.rtl),
                        size: 34,
                        color: FkTokens.white,
                        center: true,
                        shadows: _heroTextShadows,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        creator.tagline(st.rtl),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          color: FkTokens.white,
                          shadows: _heroTextShadows,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (creator.instagram.isNotEmpty || demo)
                            GestureDetector(
                              onTap: creator.instagram.isEmpty
                                  ? null
                                  : () => _openSocial('https://www.instagram.com/${creator.instagram}/'),
                              child: const FkIcon(FkIconKind.ig, color: FkTokens.white, size: 19),
                            ),
                          if (creator.tiktok.isNotEmpty || demo) ...[
                            const SizedBox(width: 28),
                            GestureDetector(
                              onTap: creator.tiktok.isEmpty ? null : () => _openSocial('https://www.tiktok.com/@${creator.tiktok}'),
                              child: const FkIcon(FkIconKind.tt, color: FkTokens.white, size: 19),
                            ),
                          ],
                          const SizedBox(width: 28),
                          GestureDetector(
                            onTap: () => SharePlus.instance.share(
                              ShareParams(text: '${FkEnv.instance.siteUrl}/shop/${creator.handle}'),
                            ),
                            child: const FkIcon(FkIconKind.link, color: FkTokens.white, size: 19),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: FkTopBar(
                  overlay: true,
                  onTrailing: () => SharePlus.instance.share(
                    ShareParams(text: '${FkEnv.instance.siteUrl}/shop/${creator.handle}'),
                  ),
                ),
              ),
            ],
          ),
          if (tabs.length > 1) FkTabs(items: tabs, active: tab, onSelect: (i) => setState(() => tab = i)),
          if (shop.promoCodes.isNotEmpty) _PromoCodes(codes: shop.promoCodes),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            child: Column(
              children: [
                if (demo && shop.collections.isNotEmpty) ...[
                  FkCollectionCard(collection: shop.collections.first),
                  const SizedBox(height: 12),
                ],
                if (!demo && selected != null) ...[
                  GestureDetector(
                    onTap: () => context.push('/shop/${creator.handle}/${selected.slug}'),
                    child: FkCap('${l.collection} · ${selected.title(st.rtl)}', weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                ],
                if (products.isEmpty)
                  Padding(padding: const EdgeInsets.all(24), child: FkMuted(l.emptyShop))
                else
                  _grid(demo ? products.take(2).toList() : products, creatorHandle: creator.handle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PromoCodes extends StatelessWidget {
  const _PromoCodes({required this.codes});
  final List<PromoCode> codes;

  @override
  Widget build(BuildContext context) {
    final l = l10nOf(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(12),
      color: FkTokens.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FkCap(l.codesPromo, weight: FontWeight.w700),
          for (final c in codes)
            FkListRow(
              title: c.code,
              sub: [c.storeName, c.label].where((s) => s.isNotEmpty).join(' · '),
              trailing: const FkIcon(FkIconKind.copy),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: c.code));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.copied)));
                }
              },
            ),
          FkMuted(l.promoHint, size: 11),
        ],
      ),
    );
  }
}

class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key, required this.handle, required this.slug});
  final String handle;
  final String slug;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    return FkLoad<Shop?>(
      key: ValueKey('col-$handle-$slug-${st.lang}'),
      load: () => st.repo.shop(handle),
      empty: const _NotFound(),
      builder: (context, shop) {
        Collection? col;
        for (final c in shop!.collections) {
          if (c.slug == slug) col = c;
        }
        if (col == null) return const _NotFound();
        return _CollectionView(shop: shop, col: col);
      },
    );
  }
}

class _CollectionView extends StatelessWidget {
  const _CollectionView({required this.shop, required this.col});
  final Shop shop;
  final Collection col;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    final creator = shop.creator;
    st.analytics.event('vue_collection', {'slug': col.slug});
    final products = st.live ? shop.productsFor(col) : DemoCatalog.productsFor(col.productSlugs);
    final site = FkEnv.instance.siteUrl;
    final link = '$site/shop/${creator.handle}/${col.slug}';
    final tiles = [...col.tileImages, '', '', ''];
    return FkScaffold(
      showBar: false,
      body: ListView(
        children: [
          FkTopBar(title: l.collection, onTrailing: () => SharePlus.instance.share(ShareParams(text: link))),
          Row(
            children: [
              Expanded(flex: 2, child: FkPhoto(tiles[0], ratio: 1)),
              const SizedBox(width: 2),
              Expanded(
                child: Column(
                  children: [
                    FkPhoto(tiles[1], ratio: 1),
                    const SizedBox(height: 2),
                    FkPhoto(tiles[2], ratio: 1),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FkSerif(col.title(st.rtl), size: 34),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FkAvatar(asset: creator.photo, letter: FkPhotos.initials(creator.nameFr, creator.handle), size: 28),
                    const SizedBox(width: 8),
                    Expanded(child: FkMuted('${creator.name(st.rtl)} • ${products.length}')),
                  ],
                ),
                if (col.blurb(st.rtl).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(col.blurb(st.rtl), style: const TextStyle(fontSize: 14, height: 1.5)),
                ],
                const SizedBox(height: 14),
                FkBtn(label: l.shareCollection, outline: true, onTap: () => SharePlus.instance.share(ShareParams(text: link))),
                const SizedBox(height: 14),
                _grid(products, creatorHandle: creator.handle),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => context.push('/shop/${creator.handle}'),
                  child: Center(child: FkCap('${l.seeCreatorShop} ${creator.name(st.rtl)}', weight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ProductScreen extends StatelessWidget {
  const ProductScreen({super.key, required this.slug, this.creator});
  final String slug;
  /// The creator whose shop led here: they are credited for the tap.
  final String? creator;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    return FkLoad<Product?>(
      key: ValueKey('p-$slug-$creator-${st.lang}'),
      load: () => st.repo.product(slug, creator: creator),
      empty: const _NotFound(),
      builder: (context, product) => _ProductView(product: product!, creatorHandle: creator),
    );
  }
}

class _ProductView extends StatelessWidget {
  const _ProductView({required this.product, this.creatorHandle});
  final Product product;
  final String? creatorHandle;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    st.analytics.event('vue_produit', {'slug': product.slug});
    final brandName = product.brandName.isNotEmpty
        ? product.brandName
        : DemoCatalog.brand(product.brandSlug)?.name(st.rtl) ?? '';
    final demoCreator = st.live ? null : DemoCatalog.creators.first;
    final shareLink = st.live
        ? '${FkEnv.instance.siteUrl}/shop/${product.slug}${creatorHandle == null ? '' : '?creator=${Uri.encodeQueryComponent(creatorHandle!)}'}'
        : '${FkEnv.instance.siteUrl}/p/${product.slug}';
    final canOpen = !product.linkDead && product.available;
    return FkScaffold(
      body: ListView(
        children: [
          FkTopBar(onTrailing: () => SharePlus.instance.share(ShareParams(text: shareLink))),
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FkPhoto(product.image),
                if (product.recoCount >= 3)
                  PositionedDirectional(start: 8, bottom: 8, child: FkProofBadge(product.recoCount)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GestureDetector(
                  onTap: product.brandSlug.isEmpty ? null : () => context.push('/marque/${product.brandSlug}'),
                  child: FkCap(brandName.toUpperCase(), color: FkTokens.muted, size: 10),
                ),
                const SizedBox(height: 6),
                Text(product.priceDt.isEmpty ? l.priceOnSite : l.price(product.priceDt), style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 6),
                FkSerif(product.title(st.rtl), size: 30),
                const SizedBox(height: 12),
                FkBtn(
                  label: canOpen ? l.seeAt(brandName) : l.linkUnavailable,
                  violet: st.useVioletCta,
                  enabled: canOpen,
                  onTap: () => _openBrand(context),
                ),
                if (product.promoCode.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  FkListRow(
                    title: '${l.promoCode} : ${product.promoCode}',
                    sub: product.promoLabel.isNotEmpty ? product.promoLabel : l.promoHint,
                    trailing: const FkIcon(FkIconKind.copy),
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: product.promoCode));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.copied)));
                      }
                    },
                  ),
                ],
                const SizedBox(height: 8),
                FkMuted(l.commissionNote, size: 11),
                const SizedBox(height: 4),
                Center(child: FkMuted(l.payAtBrand, size: 11)),
                const SizedBox(height: 12),
                if (demoCreator != null && product.note(st.rtl).isNotEmpty)
                  Container(
                    color: FkTokens.surface,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FkAvatar(asset: demoCreator.photo, size: 32),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FkCap(st.rtl ? 'رأي ${demoCreator.nameAr}' : 'L’avis de ${demoCreator.nameFr}', size: 10, weight: FontWeight.w700),
                              const SizedBox(height: 4),
                              FkSerif(product.note(st.rtl), size: 15, italic: true),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (creatorHandle != null && st.live)
                  GestureDetector(
                    onTap: () => context.push('/shop/$creatorHandle'),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FkCap('${l.selectedBy} @$creatorHandle', weight: FontWeight.w700),
                    ),
                  ),
                const Divider(color: FkTokens.line, height: 1),
                if (product.desc(st.rtl).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            FkCap(l.description, weight: FontWeight.w700),
                            const Spacer(),
                            const Text('−'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FkMuted(product.desc(st.rtl), size: 13),
                      ],
                    ),
                  ),
                const Divider(color: FkTokens.line, height: 1),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () => st.toggleFavorite(product.slug, product: product),
                  child: FkCap(st.isFavorite(product) ? l.navFav : '+ ${l.navFav}', weight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openBrand(BuildContext context) async {
    final st = context.read<FloukaState>();
    final l = st.l;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FkSerif(l.leavingFlouka, size: 26),
            const SizedBox(height: 8),
            FkMuted(l.leavingBody),
            const SizedBox(height: 16),
            FkBtn(label: l.openSite, onTap: () => Navigator.pop(ctx, true)),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final handle = creatorHandle ?? (st.live ? null : DemoCatalog.creators.first.handle);
    await st.analytics.event('clic_marque', {'product': product.slug, 'brand': product.brandSlug, 'creator': handle ?? ''});
    await FkOutbound.openProduct(st.repo, product, creatorHandle: handle);
  }
}

class BrandScreen extends StatelessWidget {
  const BrandScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    return FkLoad<BrandPage?>(
      key: ValueKey('brand-$slug-${st.lang}'),
      load: () => st.repo.brand(slug),
      empty: const _NotFound(),
      builder: (context, page) => _BrandView(page: page!),
    );
  }
}

class _BrandView extends StatefulWidget {
  const _BrandView({required this.page});
  final BrandPage page;

  @override
  State<_BrandView> createState() => _BrandViewState();
}

class _BrandViewState extends State<_BrandView> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    final brand = widget.page.brand;
    final products = widget.page.products;
    final recos = widget.page.creators;
    return FkScaffold(
      body: ListView(
        children: [
          FkTopBar(title: l.brand),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 72,
                      height: 72,
                      child: brand.logo.isNotEmpty
                          ? ColoredBox(color: FkTokens.surface, child: fkImage(brand.logo, fit: BoxFit.contain))
                          : Container(
                              color: FkTokens.surface,
                              alignment: Alignment.center,
                              child: FkSerif(brand.letter, size: 40),
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FkSerif(brand.name(st.rtl), size: 30),
                          FkMuted([brand.category(st.rtl), brand.city].where((s) => s.isNotEmpty).join(' · ')),
                        ],
                      ),
                    ),
                  ],
                ),
                if (brand.bio.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FkMuted(brand.bio, size: 13),
                ],
                if (recos.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(l.recommendedBy(recos.length), style: const TextStyle(fontFamily: FkTokens.italic, fontStyle: FontStyle.italic, fontSize: 15)),
                ],
                const SizedBox(height: 12),
                if (brand.partner)
                  FkBtn(
                    label: l.visitBrandSite,
                    outline: true,
                    onTap: () async {
                      await st.analytics.event('clic_marque', {'brand': brand.slug});
                      await FkOutbound.openBrand(brand);
                    },
                  )
                else
                  FkMuted(l.notPartner),
              ],
            ),
          ),
          FkTabs(
            items: ['${l.tabProducts} (${products.length})', if (recos.isNotEmpty) '${l.tabCreators} (${recos.length})'],
            active: tab,
            onSelect: (i) => setState(() => tab = i),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: tab == 0
                ? _grid(products)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final c in recos)
                        FkListRow(
                          lead: FkAvatar(asset: c.photo, letter: FkPhotos.initials(c.nameFr, c.handle), size: 36),
                          title: c.name(st.rtl),
                          trailing: const FkIcon(FkIconKind.chev, color: FkTokens.muted),
                          onTap: () => context.push('/shop/${c.handle}'),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initial = ''});
  final String initial;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController c;
  int tab = 0;
  String query = '';
  Future<SearchResults>? results;

  @override
  void initState() {
    super.initState();
    c = TextEditingController(text: widget.initial);
    _search(widget.initial);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _search(String q) {
    final st = context.read<FloukaState>();
    final trimmed = q.trim();
    if (trimmed == query) return;
    query = trimmed;
    setState(() {
      results = trimmed.isEmpty ? null : st.repo.search(trimmed);
    });
    results?.then((hit) => st.analytics.event('recherche', {'q': trimmed, 'empty': hit.isEmpty}));
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    return FkScaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(border: Border.all(color: FkTokens.ink), borderRadius: BorderRadius.circular(2)),
              child: Row(
                children: [
                  const FkIcon(FkIconKind.search, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: c,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(hintText: l.searchHint, border: InputBorder.none, isDense: true),
                      onChanged: (v) {
                        // Live: search on submit (each search reads the catalog).
                        if (!st.live) _search(v);
                      },
                      onSubmitted: _search,
                    ),
                  ),
                  if (c.text.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        c.clear();
                        _search('');
                      },
                      child: const FkIcon(FkIconKind.close, size: 16, color: FkTokens.muted),
                    ),
                ],
              ),
            ),
          ),
          FkTabs(
            items: [l.tabAll, l.tabProducts, l.tabCreators, l.tabBrands],
            active: tab,
            onSelect: (i) => setState(() => tab = i),
          ),
          Expanded(
            child: results == null
                ? const SizedBox.shrink()
                : FutureBuilder<SearchResults>(
                    future: results,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: FkTokens.ink)));
                      }
                      if (snap.hasError) return Center(child: FkMuted(l.loadError));
                      final hit = snap.data!;
                      if (hit.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FkMuted(l.noResults),
                              TextButton(onPressed: () {}, child: Text(l.suggestBrand)),
                            ],
                          ),
                        );
                      }
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: [
                          if ((tab == 0 || tab == 2) && hit.creators.isNotEmpty) ...[
                            FkCap(l.tabCreators, color: FkTokens.muted, size: 10),
                            for (final cr in hit.creators)
                              FkListRow(
                                lead: FkAvatar(asset: cr.photo, letter: FkPhotos.initials(cr.nameFr, cr.handle), size: 40),
                                title: cr.name(st.rtl),
                                sub: cr.instagram,
                                onTap: () => context.push('/shop/${cr.handle}'),
                              ),
                          ],
                          if ((tab == 0 || tab == 3) && hit.brands.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            FkCap(l.tabBrands, color: FkTokens.muted, size: 10),
                            for (final b in hit.brands)
                              FkListRow(
                                lead: FkAvatar(asset: b.logo, letter: b.letter, size: 40),
                                title: b.name(st.rtl),
                                onTap: () => context.push('/marque/${b.slug}'),
                              ),
                          ],
                          if ((tab == 0 || tab == 1) && hit.products.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            FkCap(l.tabProducts, color: FkTokens.muted, size: 10),
                            for (final p in hit.products)
                              FkListRow(
                                lead: SizedBox(width: 48, child: FkPhoto(p.image)),
                                title: p.title(st.rtl),
                                sub: p.priceDt.isEmpty ? l.priceOnSite : l.price(p.priceDt),
                                onTap: () => context.push('/p/${p.slug}'),
                              ),
                          ],
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    final items = st.favoriteProducts;
    // Live favorites belong to the account (web parity): sign in to keep them.
    final needsAccount = st.live && !st.signedIn && items.isEmpty;
    return FkScaffold(
      active: 1,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: FkSerif(l.favorites, size: 30),
      ),
      body: needsAccount
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FkMuted(l.loginRequired, size: 14),
                    const SizedBox(height: 12),
                    SizedBox(width: 220, child: FkBtn(label: l.signInCta, onTap: () => context.push('/auth?role=shopper'))),
                  ],
                ),
              ),
            )
          : items.isEmpty
              ? Center(child: FkMuted(l.emptyFav))
              : GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 2,
                  crossAxisSpacing: 2,
                  childAspectRatio: 0.62,
                  children: [for (final p in items) FkProductCard(product: p)],
                ),
    );
  }
}

class GiftsScreen extends StatelessWidget {
  const GiftsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<FloukaState>();
    final l = st.l;
    Widget grid(List<Product> gifts) => gifts.isEmpty
        ? Center(child: FkMuted(l.emptyGifts))
        : GridView.count(
            padding: const EdgeInsets.only(top: 12),
            crossAxisCount: 2,
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            childAspectRatio: 0.62,
            children: [for (final p in gifts) FkProductCard(product: p)],
          );
    return FkScaffold(
      active: 2,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: FkSerif(l.gifts, size: 30),
      ),
      body: st.live
          // Live catalog: the brands' gift sets ("coffret").
          ? FkLoad<List<Product>>(
              key: ValueKey('gifts-${st.lang}'),
              load: () async {
                final all = await st.repo.categoryProducts('bougies');
                return all
                    .where((p) => RegExp(r'\bcoffrets?\b', caseSensitive: false).hasMatch(p.titleFr) || p.categoryName == 'Coffret découverte')
                    .toList();
              },
              builder: (context, gifts) => grid(gifts),
            )
          : grid(DemoCatalog.products.where((p) => p.gift).toList()),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    final l = l10nOf(context);
    return FkScaffold(
      showBar: false,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FkSerif(l.handleUnknown, size: 28, center: true),
              const SizedBox(height: 12),
              FkBtn(label: l.goHome, onTap: () => context.go('/')),
            ],
          ),
        ),
      ),
    );
  }
}
