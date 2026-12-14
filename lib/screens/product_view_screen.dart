// lib/screens/product_view_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../models/review.dart';
import '../providers/cart_provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../utils/ui_helpers.dart';
import '../widgets/cart_badge_icon.dart';
import '../widgets/image_viewer.dart';
import '../widgets/product_image.dart';
import '../widgets/review_form_sheet.dart';
import '../widgets/star_rating.dart';
import 'admin/admin_reviews_screen.dart' show StoreReplyBox;
import 'cart_screen.dart';
import 'checkout_screen.dart';

class ProductViewScreen extends StatefulWidget {
  final Product product;

  const ProductViewScreen({super.key, required this.product});

  @override
  State<ProductViewScreen> createState() => _ProductViewScreenState();
}

class _ProductViewScreenState extends State<ProductViewScreen> {
  int _currentImagePage = 0;
  final PageController _pageController = PageController();
  final ScrollController _thumbScrollController = ScrollController();

  late final List<String> _imageUrls;
  late final Stream<Product?> _productStream;
  late final Stream<List<Review>> _reviewsStream;

  /// Latest live copy of the product (rating, reviewCount, stock).
  late Product _live;

  @override
  void initState() {
    super.initState();
    _imageUrls = widget.product.allImages;
    _live = widget.product;
    _productStream = FirestoreService.instance.streamProduct(widget.product.id);
    _reviewsStream = FirestoreService.instance.streamProductReviews(
      widget.product.id,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _thumbScrollController.dispose();
    super.dispose();
  }

  void _onThumbnailTap(int index) {
    setState(() => _currentImagePage = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _addToCart(BuildContext context) {
    if (_live.stock <= 0) {
      showMonoSnack(context, 'This item is out of stock.', isError: true);
      return;
    }
    context.read<CartProvider>().addItem(_live);
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_outline,
              color: AppColors.white,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${widget.product.name} added to cart',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'VIEW CART',
          textColor: AppColors.lightGray,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CartScreen()),
            );
          },
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _buyNow(BuildContext context) {
    if (_live.stock <= 0) {
      showMonoSnack(context, 'This item is out of stock.', isError: true);
      return;
    }
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, _, _) => CheckoutScreen(
          items: [CartItem(product: _live, quantity: 1)],
          fromCart: false,
        ),
        transitionsBuilder: (_, anim, _, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Product?>(
      stream: _productStream,
      builder: (context, snap) {
        if (snap.data != null) _live = snap.data!;
        return _buildScaffold(context, _live);
      },
    );
  }

  Widget _buildScaffold(BuildContext context, Product product) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          product.category.toUpperCase(),
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.charcoal,
            letterSpacing: 2,
          ),
        ),
        actions: const [CartBadgeIcon()],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Shopee-style Image Gallery
                  SizedBox(
                    height: 380,
                    child: Stack(
                      children: [
                        PageView.builder(
                          controller: _pageController,
                          itemCount: _imageUrls.length,
                          onPageChanged: (index) {
                            setState(() => _currentImagePage = index);
                          },
                          itemBuilder: (context, index) {
                            return Semantics(
                              button: true,
                              label: 'Open image',
                              child: GestureDetector(
                                onTap: () => showGalleryViewer(
                                  context,
                                  images: _imageUrls,
                                  initialIndex: index,
                                  title: product.name,
                                ),
                                child: _ProductGalleryImage(
                                  imageUrl: _imageUrls[index],
                                  productName: product.name,
                                ),
                              ),
                            );
                          },
                        ),

                        // Pack badge on top left (if multi-image collection)
                        if (product.isPack)
                          Positioned(
                            top: 16,
                            left: 16,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.black.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.swipe_outlined,
                                    size: 13,
                                    color: AppColors.white,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'SWIPE PACK // ${_imageUrls.length} VIEWS',
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.white,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // Shopee-style Floating Counter Pill (e.g. 1 / 10)
                        Positioned(
                          bottom: 16,
                          right: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_currentImagePage + 1} / ${_imageUrls.length}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),

                        // Animated dot indicators at bottom center
                        if (_imageUrls.length > 1)
                          Positioned(
                            bottom: 18,
                            left: 0,
                            right: 0,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(_imageUrls.length, (
                                index,
                              ) {
                                final isSelected = _currentImagePage == index;
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: isSelected ? 18 : 6,
                                  height: 5,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.black
                                        : AppColors.black.withValues(
                                            alpha: 0.25,
                                          ),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                );
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Shopee-style horizontal thumbnail selector strip
                  if (_imageUrls.length > 1) ...[
                    Container(
                      height: 64,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: const BoxDecoration(
                        color: AppColors.offWhite,
                        border: Border(
                          bottom: BorderSide(
                            color: AppColors.borderGray,
                            width: 1,
                          ),
                        ),
                      ),
                      child: ListView.separated(
                        controller: _thumbScrollController,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _imageUrls.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final isSelected = _currentImagePage == index;
                          return GestureDetector(
                            onTap: () => _onThumbnailTap(index),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.black
                                      : AppColors.borderGray,
                                  width: isSelected ? 2 : 1,
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: ProductImage(
                                  imageUrl: _imageUrls[index],
                                  productName: product.name,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],

                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Category and Pack tags (wraps on small screens)
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final c in product.categories)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: AppColors.borderGray,
                                  ),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                child: Text(
                                  c.toUpperCase(),
                                  style: GoogleFonts.inter(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.charcoal,
                                    letterSpacing: 2,
                                  ),
                                ),
                              ),
                            if (product.isPack)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.black,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                child: Text(
                                  '${product.allImages.length} LOOKS PACK',
                                  style: GoogleFonts.inter(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.white,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Product Name
                        Text(
                          product.name,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.black,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Price
                        Text(
                          formatPeso(product.price),
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.black,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Rating + Reviews
                        Row(
                          children: [
                            ...List.generate(5, (i) {
                              final filled = i < product.rating.floor();
                              final half =
                                  !filled &&
                                  i < product.rating &&
                                  product.rating - i < 1;
                              return Icon(
                                half
                                    ? Icons.star_half
                                    : filled
                                    ? Icons.star
                                    : Icons.star_border,
                                size: 16,
                                color: AppColors.black,
                              );
                            }),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '★ ${product.rating.toStringAsFixed(1)} (${product.reviewCount} reviews)',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: AppColors.charcoal,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        // Stock status
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: product.stock > 0
                                    ? AppColors.black
                                    : AppColors.lightGray,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            if (product.isSoldOut)
                              const MonoBadge('Sold out')
                            else
                              Text(
                                '${product.stock} in stock',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppColors.charcoal,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 24),
                        const Divider(),
                        const SizedBox(height: 20),

                        // Description Section
                        Text(
                          'DESCRIPTION',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.charcoal,
                            letterSpacing: 2.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          product.description,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: AppColors.charcoal,
                            height: 1.7,
                            fontWeight: FontWeight.w400,
                          ),
                        ),

                        const SizedBox(height: 24),
                        const Divider(),
                        const SizedBox(height: 20),

                        // Details Row
                        const _DetailRow(
                          label: 'Origin',
                          value: 'Davao City, Philippines',
                        ),
                        const SizedBox(height: 8),
                        const _DetailRow(
                          label: 'Brand',
                          value: 'MelgardoStyle',
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          label: 'Photos',
                          value:
                              '${product.allImages.length} High-Res Editorial Views',
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          label: 'SKU',
                          value: product.id.toUpperCase(),
                        ),

                        const SizedBox(height: 24),
                        const Divider(),
                        const SizedBox(height: 20),

                        // Customer Ratings & Reviews
                        _ReviewsSection(
                          product: product,
                          reviewsStream: _reviewsStream,
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),

      // Fixed bottom action bar
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          border: Border(
            top: BorderSide(color: AppColors.borderGray, width: 1),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          12 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: product.isSoldOut ? null : () => _addToCart(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  side: const BorderSide(color: AppColors.black, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  'Add to Cart',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: product.isSoldOut
                        ? AppColors.lightGray
                        : AppColors.black,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: product.isSoldOut ? null : () => _buyNow(context),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  backgroundColor: AppColors.black,
                  disabledBackgroundColor: AppColors.lightGray,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  product.isSoldOut ? 'Sold Out' : 'Buy Now',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.lightGray,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.black,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _ProductGalleryImage extends StatelessWidget {
  final String imageUrl;
  final String productName;

  const _ProductGalleryImage({
    required this.imageUrl,
    required this.productName,
  });

  @override
  Widget build(BuildContext context) {
    return ProductImage(
      imageUrl: imageUrl,
      productName: productName,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
    );
  }
}

class _ReviewsSection extends StatelessWidget {
  final Product product;
  final Stream<List<Review>> reviewsStream;

  const _ReviewsSection({required this.product, required this.reviewsStream});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Review>>(
      stream: reviewsStream,
      builder: (context, snap) {
        final reviews = snap.data ?? const <Review>[];
        final counts = List<int>.filled(6, 0);
        for (final r in reviews) {
          counts[r.rating]++;
        }
        final total = reviews.length;
        final uid = context.watch<AuthService>().uid;
        // Customers rate a product once, then can only edit that review.
        final mine = uid != null && reviews.any((r) => r.userId == uid);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionLabel('Customer Ratings & Reviews'),
            const SizedBox(height: 16),
            // Summary: big average + star breakdown bars
            MonoCard(
              color: AppColors.offWhite,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        product.rating.toStringAsFixed(1),
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          color: AppColors.black,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      StarRatingDisplay(rating: product.rating, size: 13),
                      const SizedBox(height: 4),
                      Text(
                        '${product.reviewCount} ratings',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      children: [
                        for (var star = 5; star >= 1; star--)
                          _BreakdownBar(
                            star: star,
                            count: counts[star],
                            fraction: total == 0 ? 0 : counts[star] / total,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (total > 0) ...[
              const SizedBox(height: 6),
              Text(
                'Breakdown of the $total most recent written reviews',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  color: AppColors.lightGray,
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (snap.connectionState == ConnectionState.waiting &&
                !snap.hasData)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.black,
                  ),
                ),
              )
            else if (reviews.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No written reviews yet. Be the first to share your thoughts.',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.charcoal,
                  ),
                ),
              )
            else
              ...reviews.map((r) => _ReviewTile(review: r)),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => showReviewFormSheet(
                context,
                productId: product.id,
                productName: product.name,
              ),
              icon: Icon(
                mine ? Icons.edit_outlined : Icons.rate_review_outlined,
                size: 18,
              ),
              label: Text(
                mine ? 'Edit Your Review' : 'Write a Review',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BreakdownBar extends StatelessWidget {
  final int star;
  final int count;
  final double fraction;

  const _BreakdownBar({
    required this.star,
    required this.count,
    required this.fraction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 12,
            child: Text(
              '$star',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Icon(Icons.star, size: 11, color: AppColors.black),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 5,
                backgroundColor: AppColors.borderGray,
                color: AppColors.black,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 22,
            child: Text(
              '$count',
              textAlign: TextAlign.right,
              style: GoogleFonts.inter(fontSize: 11, color: AppColors.charcoal),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  final Review review;

  const _ReviewTile({required this.review});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderGray)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: AppColors.black,
                child: Text(
                  review.userName.isNotEmpty
                      ? review.userName[0].toUpperCase()
                      : 'M',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.userName,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 2),
                    StarRatingDisplay(
                      rating: review.rating.toDouble(),
                      size: 12,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDate(review.createdAt),
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppColors.lightGray,
                    ),
                  ),
                  if (review.isEdited)
                    Text(
                      'Edited',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        color: AppColors.lightGray,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            review.comment,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.charcoal,
              height: 1.6,
            ),
          ),
          if (review.hasReply) ...[
            const SizedBox(height: 10),
            StoreReplyBox(reply: review.adminReply!, at: review.adminRepliedAt),
          ],
          if (review.orderId != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.verified_outlined,
                  size: 12,
                  color: AppColors.charcoal,
                ),
                const SizedBox(width: 4),
                Text(
                  'Verified purchase',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
