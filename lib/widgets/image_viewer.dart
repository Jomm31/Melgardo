// lib/widgets/image_viewer.dart

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_user.dart';
import '../theme/app_theme.dart';
import 'product_image.dart';

/// Full-screen, pinch-to-zoom view of a stored image (receipt, QR…).
Future<void> showImageViewer(
  BuildContext context, {
  required String imageUrl,
  required String title,
}) {
  return Navigator.push(
    context,
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: AppColors.black,
        appBar: AppBar(
          backgroundColor: AppColors.black,
          foregroundColor: AppColors.white,
          title: Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.white,
            ),
          ),
        ),
        body: InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: ProductImage(
              imageUrl: imageUrl,
              productName: title,
              fit: BoxFit.contain,
              placeholderIcon: Icons.image_not_supported_outlined,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Round profile picture, falling back to the user's initials.
class UserAvatar extends StatelessWidget {
  final AppUser? user;
  final double radius;

  const UserAvatar({super.key, required this.user, this.radius = 15});

  @override
  Widget build(BuildContext context) {
    final image = imageProviderFor(user?.photoUrl);
    return CircleAvatar(
      // Re-key on the URL so a new picture replaces the old one right away.
      key: ValueKey(user?.photoUrl ?? ''),
      radius: radius,
      backgroundColor: AppColors.black,
      foregroundImage: image,
      onForegroundImageError: image == null ? null : (_, _) {},
      child: Text(
        user?.initials ?? 'M',
        style: GoogleFonts.inter(
          fontSize: radius * 0.72,
          fontWeight: FontWeight.w700,
          color: AppColors.white,
        ),
      ),
    );
  }
}

/// Full-screen swipeable gallery (pinch to zoom) starting at [initialIndex].
Future<void> showGalleryViewer(
  BuildContext context, {
  required List<String> images,
  int initialIndex = 0,
  required String title,
}) {
  return Navigator.push(
    context,
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _GalleryViewer(
        images: images,
        initialIndex: initialIndex,
        title: title,
      ),
    ),
  );
}

class _GalleryViewer extends StatefulWidget {
  final List<String> images;
  final int initialIndex;
  final String title;

  const _GalleryViewer({
    required this.images,
    required this.initialIndex,
    required this.title,
  });

  @override
  State<_GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<_GalleryViewer> {
  late final _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.black,
      appBar: AppBar(
        backgroundColor: AppColors.black,
        foregroundColor: AppColors.white,
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.images.length > 1
              ? '${_index + 1} / ${widget.images.length}'
              : widget.title,
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.white,
          ),
        ),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.images.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: ProductImage(
              imageUrl: widget.images[i],
              productName: widget.title,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}
