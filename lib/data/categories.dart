/// The 16 editorial categories of the home page, ported from the web's
/// `category-covers.ts`. Each one reads from catalog category names; brand
/// collections that mix products ("Outlet") are split by the product title.
class CategoryCover {
  const CategoryCover(this.slug, this.parent, this.name, this.fr, this.ar);

  final String slug;
  final String? parent;
  /// Category name as stored in the catalog.
  final String name;
  final String fr;
  final String ar;

  String label(bool isAr) => isAr ? ar : fr;

  /// Cut-out tile hosted with the website.
  String tileUrl(String site) => '${site.replaceAll(RegExp(r'/$'), '')}/categories/tiles/$slug.webp';
}

class _Rule {
  const _Rule(this.categories, [this.title]);
  final List<String> categories;
  final RegExp? title;
}

class FkCategories {
  static const covers = <CategoryCover>[
    CategoryCover('mode', null, 'Mode', 'mode', 'موضة'),
    CategoryCover('vetements', 'mode', 'Vêtements', 'vêtements', 'ملابس'),
    CategoryCover('sacs', 'mode', 'Sacs', 'sacs', 'حقائب'),
    CategoryCover('accessoires', 'mode', 'Accessoires', 'accessoires', 'إكسسوارات'),
    CategoryCover('bijoux', 'mode', 'Bijoux', 'bijoux', 'مجوهرات'),
    CategoryCover('chaussures', 'mode', 'Chaussures', 'chaussures', 'أحذية'),
    CategoryCover('beaute', null, 'Beauté', 'beauté', 'جمال'),
    CategoryCover('soin', 'beaute', 'Soin', 'soin', 'عناية'),
    CategoryCover('maquillage', 'beaute', 'Maquillage', 'maquillage', 'مكياج'),
    CategoryCover('parfum', 'beaute', 'Parfum', 'parfum', 'عطور'),
    CategoryCover('maison', null, 'Maison', 'maison', 'منزل'),
    CategoryCover('bougies', 'maison', 'Bougies', 'bougies', 'شموع'),
    CategoryCover('linge', 'maison', 'Linge', 'linge', 'مفروشات'),
    CategoryCover('art-de-la-table', 'maison', 'Art de la table', 'art de la table', 'فنّ المائدة'),
    CategoryCover('diffuseurs', 'maison', 'Diffuseurs', 'diffuseurs', 'معطّرات الجو'),
    CategoryCover('brumes', 'maison', 'Brumes', 'brumes', 'بخاخات عطرية'),
  ];

  static const _mixed = ['Outlet', 'Collection éphémère', 'Collection Automne-Hiver 2026', 'Coffret découverte'];

  static final Map<String, _Rule> _rules = {
    'vetements': const _Rule(['Vêtements']),
    'sacs': const _Rule(['Sacs']),
    'accessoires': const _Rule(['Accessoires']),
    'bijoux': const _Rule(['Bijoux']),
    'chaussures': const _Rule(['Chaussures']),
    'soin': const _Rule(['Soin']),
    'maquillage': const _Rule(['Maquillage']),
    'parfum': const _Rule(['Parfum']),
    'bougies': _Rule(
      ['Bougies', 'Bougies en Verre', 'Bougies Métalliques', 'Bougies de massage', ..._mixed],
      RegExp(r'\b(bougies?|coffret)\b', caseSensitive: false),
    ),
    'linge': const _Rule(['Linge', 'Couette', 'Oreiller', 'Parure de lit']),
    'art-de-la-table': const _Rule(['Art de la table']),
    'diffuseurs': _Rule(['Diffuseurs', ..._mixed], RegExp(r'\bdiffuseurs?\b', caseSensitive: false)),
    'brumes': _Rule(
      ['Brumes', "Brume d'ambiance", 'Brume de linge', ..._mixed],
      RegExp(r'\bbrumes?\b', caseSensitive: false),
    ),
  };

  static const _accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'î': 'i', 'ï': 'i', 'í': 'i', 'ô': 'o', 'ö': 'o', 'ó': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u',
  };

  /// Lower case, no accents, straight apostrophes.
  static String normalize(String name) {
    final lower = name.trim().toLowerCase().replaceAll(RegExp('[‘’ʼ]'), "'");
    return lower.split('').map((c) => _accents[c] ?? c).join();
  }

  static CategoryCover? find(String slug) {
    for (final c in covers) {
      if (c.slug == slug) return c;
    }
    return null;
  }

  static List<_Rule> _subRules(CategoryCover cover) {
    if (cover.parent != null) return [if (_rules[cover.slug] != null) _rules[cover.slug]!];
    return [
      _Rule([cover.name]),
      for (final s in covers)
        if (s.parent == cover.slug && _rules[s.slug] != null) _rules[s.slug]!,
    ];
  }

  static bool contains(CategoryCover cover, {required String categoryName, required String title}) {
    final category = normalize(categoryName);
    if (category.isEmpty) return false;
    return _subRules(cover).any(
      (r) => r.categories.any((n) => normalize(n) == category) && (r.title == null || r.title!.hasMatch(title)),
    );
  }
}
