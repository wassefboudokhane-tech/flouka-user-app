import 'package:flouka/core/brand_link.dart';
import 'package:flouka/data/models.dart';
import 'package:flouka/data/repository.dart';

/// Leaving Flouka for the brand, the way the web does (`creator-outbound.ts`):
/// the signed `/go` hop when the API sent one (it counts the click itself),
/// otherwise log the click and open the brand page with UTM tags.
class FkOutbound {
  static Future<bool> openProduct(
    FloukaRepository repo,
    Product product, {
    String? creatorHandle,
    Future<void> Function(Uri uri)? launcher,
  }) async {
    if (product.linkDead) return false;
    final signed = product.redirectUrl;
    if (signed != null) return BrandLink.openExact(signed, launcher: launcher);
    if (!product.sourceUrl.hasScheme) return false;
    await repo.logOutbound(product, creatorHandle: creatorHandle);
    return BrandLink.open(product.sourceUrl, creatorHandle: creatorHandle, productSlug: product.slug, launcher: launcher);
  }

  static Future<bool> openBrand(Brand brand, {Future<void> Function(Uri uri)? launcher}) async {
    final signed = brand.redirectUrl;
    if (signed != null) return BrandLink.openExact(signed, launcher: launcher);
    if (!brand.site.hasScheme) return false;
    return BrandLink.open(brand.site, launcher: launcher);
  }
}
