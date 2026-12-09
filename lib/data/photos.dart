/// Portrait rules shared with the web (`google-photo.ts`, `images.ts`,
/// `creator-space.ts`): ask Google for 800px, treat placeholders and Google's
/// default letter avatars as "no photo", and fall back to Flouka initials.
class FkPhotos {
  static const googleSize = 800;
  static final _placeholder = RegExp(r'place[_-]?holder|demo-avatar|demo-cover', caseSensitive: false);

  static bool isGoogle(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    if (host.isEmpty) return url.toLowerCase().contains('googleusercontent.com');
    return host == 'googleusercontent.com' ||
        host.endsWith('.googleusercontent.com') ||
        host == 'ggpht.com' ||
        host.endsWith('.ggpht.com');
  }

  static bool isGoogleDefault(String url) {
    if (!isGoogle(url)) return false;
    final lower = url.toLowerCase();
    if (lower.contains('default-user') || lower.contains('/a/default')) return true;
    return RegExp(r'/aaaaaaaaaai/aaaaaaaaaaa/', caseSensitive: false).hasMatch(url);
  }

  /// `=s96-c` and `?sz=50` become 800px; other hosts are left alone.
  static String upgradeGoogle(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty || !isGoogle(trimmed)) return trimmed;
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null) return trimmed;
    var query = Map<String, String>.from(parsed.queryParameters);
    final sz = int.tryParse(query['sz'] ?? '');
    if (sz != null && sz < googleSize) query['sz'] = '$googleSize';
    var path = parsed.path;
    final sized = RegExp(r'^(.*?)(=s)(\d+)([a-z0-9-]*)?$', caseSensitive: false).firstMatch(path);
    if (sized != null) {
      final size = int.tryParse(sized.group(3)!) ?? googleSize;
      if (size < googleSize) path = '${sized.group(1)}=s$googleSize${sized.group(4) ?? ''}';
    } else if (!RegExp(r'=s\d+', caseSensitive: false).hasMatch(path) && !query.containsKey('sz')) {
      path = '$path=s$googleSize-c';
    }
    return parsed.replace(path: path, queryParameters: query.isEmpty ? null : query).toString();
  }

  /// A portrait we can print, or '' for initials.
  static String usablePortrait(String? url) {
    if (url == null || url.trim().isEmpty || _placeholder.hasMatch(url)) return '';
    final upgraded = upgradeGoogle(url);
    return isGoogleDefault(upgraded) ? '' : upgraded;
  }

  static String _first(Iterable<Object?> candidates) {
    for (final c in candidates) {
      if (c is String && c.trim().isNotEmpty) {
        final uri = Uri.tryParse(c.trim());
        if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) return c.trim();
      }
    }
    return '';
  }

  static Map? _map(Object? v) => v is Map ? v : null;

  /// Flouka-hosted 512 then 256 WebP, else the (upgraded) original.
  static String avatar(Map raw) {
    final d = _map(raw['avatar_derivatives']) ?? _map(raw['derivatives']);
    final hosted = _first([
      raw['avatar_512'],
      _map(d?['512'])?['webp'],
      d?['avatar_512'],
      raw['avatar_256'],
      _map(d?['256'])?['webp'],
      d?['avatar_256'],
    ]);
    return usablePortrait(hosted.isNotEmpty ? hosted : raw['avatar'] as String?);
  }

  static String cover(Map raw) {
    final d = _map(raw['cover_derivatives']) ?? _map(raw['derivatives']);
    return usablePortrait(_first([raw['cover_1600'], _map(d?['1600'])?['webp'], d?['cover_1600'], raw['cover']]));
  }

  /// Square product photo: hosted 1600 then 800 WebP, then the original.
  static String product(Map raw) {
    final d = _map(raw['derivatives']);
    return _first([raw['image_1600'], d?['1600'], d?['w1600'], raw['image_800'], d?['800'], d?['w800'], raw['image']]);
  }

  /// Two letters from the name, else from the handle, else "F".
  static String initials(String? name, [String? handle]) {
    String fromWords(String text) {
      final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      String letters(String w) => w.runes
          .map(String.fromCharCode)
          .where((c) => RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(c))
          .join();
      if (words.length >= 2) {
        final a = letters(words[0]);
        final b = letters(words[1]);
        if (a.isNotEmpty && b.isNotEmpty) return '${a[0]}${b[0]}'.toUpperCase();
      }
      if (words.isNotEmpty) {
        final chars = letters(words[0]);
        if (chars.length >= 2) return chars.substring(0, 2).toUpperCase();
        return chars.toUpperCase();
      }
      return '';
    }

    final byName = fromWords(name ?? '');
    if (byName.isNotEmpty) return byName;
    final slug = (handle ?? '').replaceFirst(RegExp(r'^@'), '').replaceAll(RegExp(r'[._-]+'), ' ');
    final byHandle = fromWords(slug);
    return byHandle.isNotEmpty ? byHandle : 'F';
  }
}
