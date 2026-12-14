// lib/widgets/product_image.dart

import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Shows a bundled asset (`lib/melgardo-img/...`), a network image
/// (Firestore / Cloudinary URL, cached on device) or an inline `data:` image,
/// with a monochrome fallback.
class ProductImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final String productName;

  /// Icon on the fallback placeholder.
  final IconData placeholderIcon;

  const ProductImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    required this.productName,
    this.placeholderIcon = Icons.checkroom_outlined,
  });

  bool get _isNetwork =>
      imageUrl.startsWith('http://') || imageUrl.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    Widget placeholder() => _Placeholder(
      productName: productName,
      width: width,
      height: height,
      icon: placeholderIcon,
    );

    if (imageUrl.isEmpty) return placeholder();

    if (imageUrl.startsWith('data:')) {
      final bytes = _decodeDataUri(imageUrl);
      if (bytes == null) return placeholder();
      return Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => placeholder(),
      );
    }

    if (_isNetwork) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        width: width,
        height: height,
        fit: fit,
        color: Colors.black.withValues(alpha: 0.05),
        colorBlendMode: BlendMode.darken,
        placeholder: (_, _) => placeholder(),
        errorWidget: (_, _, _) => placeholder(),
      );
    }

    return Image.asset(
      imageUrl,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, _, _) => placeholder(),
    );
  }
}

Uint8List? _decodeDataUri(String uri) {
  try {
    return UriData.parse(uri).contentAsBytes();
  } catch (_) {
    return null;
  }
}

/// [ImageProvider] for any stored image URL (network, inline data or asset),
/// e.g. for a [CircleAvatar]. Returns null when [url] is empty.
ImageProvider? imageProviderFor(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('data:')) {
    final bytes = _decodeDataUri(url);
    return bytes == null ? null : MemoryImage(bytes);
  }
  if (url.startsWith('http://') || url.startsWith('https://')) {
    return CachedNetworkImageProvider(url);
  }
  return AssetImage(url);
}

class _Placeholder extends StatelessWidget {
  final String productName;
  final double? width;
  final double? height;
  final IconData icon;

  const _Placeholder({
    required this.productName,
    this.width,
    this.height,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: AppColors.offWhite,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Small thumbnails only get the icon, sized to fit.
          final compact =
              constraints.maxHeight < 110 || constraints.maxWidth < 90;
          if (compact) {
            final side = constraints.biggest.shortestSide;
            return Center(
              child: Icon(
                icon,
                size: (side.isFinite ? side * 0.5 : 24.0).clamp(12.0, 36.0),
                color: AppColors.lightGray,
              ),
            );
          }
          return Center(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 36, color: AppColors.lightGray),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      productName,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.charcoal,
                        fontWeight: FontWeight.w500,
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
