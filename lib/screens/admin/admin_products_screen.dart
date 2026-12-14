// lib/screens/admin/admin_products_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/app_config.dart';
import '../../models/product.dart';
import '../../models/review.dart';
import '../../services/cloudinary_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_exception.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/product_image.dart';
import '../../widgets/star_rating.dart';
import 'admin_reviews_screen.dart';

class AdminProductsScreen extends StatefulWidget {
  /// Open with only low-stock items (≤ 5 units), lowest stock first.
  final bool lowStockOnly;

  const AdminProductsScreen({super.key, this.lowStockOnly = false});

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  final _fs = FirestoreService.instance;
  late final Stream<List<Product>> _stream = _fs.streamProducts();
  String _query = '';
  late bool _lowOnly = widget.lowStockOnly;

  Future<void> _adjust(Product p, int delta) async {
    try {
      await _fs.adjustStock(p.id, delta);
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    }
  }

  void _openForm([Product? product]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminProductFormScreen(product: product),
      ),
    );
  }

  Future<void> _delete(Product p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        title: Text(
          'Delete product?',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
        ),
        content: Text(
          '"${p.name}" will be removed from the catalog.',
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.charcoal),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.charcoal),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: AppColors.black,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _fs.deleteProduct(p.id);
      if (mounted) showMonoSnack(context, 'Product deleted.');
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    }
  }

  void _showReviews(Product p) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (context, controller) => StreamBuilder<List<Review>>(
          stream: _fs.streamProductReviews(p.id),
          builder: (context, snap) {
            final reviews = snap.data ?? const <Review>[];
            return ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                const SectionLabel('Customer Reviews'),
                const SizedBox(height: 6),
                Text(
                  p.name,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    StarRatingDisplay(rating: p.rating, size: 14),
                    const SizedBox(width: 8),
                    Text(
                      '${p.rating.toStringAsFixed(1)} · ${p.reviewCount} ratings',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.charcoal,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 28),
                if (!snap.hasData)
                  const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.black,
                    ),
                  )
                else if (reviews.isEmpty)
                  Text(
                    'No written reviews yet.',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.charcoal,
                    ),
                  )
                else
                  for (final r in reviews)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AdminReviewTile(review: r),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: monoAppBar(context, _lowOnly ? 'Low Stock' : 'Products'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        backgroundColor: AppColors.black,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add),
        label: Text(
          'Add Product',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search catalog…',
                prefixIcon: Icon(
                  Icons.search,
                  size: 18,
                  color: AppColors.charcoal,
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              children: [
                for (final (label, low) in [
                  ('All products', false),
                  ('Low stock', true),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        label,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _lowOnly == low
                              ? AppColors.white
                              : AppColors.black,
                        ),
                      ),
                      selected: _lowOnly == low,
                      showCheckmark: false,
                      selectedColor: AppColors.black,
                      backgroundColor: AppColors.white,
                      side: const BorderSide(color: AppColors.black),
                      onSelected: (_) => setState(() => _lowOnly = low),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Product>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(child: Text(friendlyError(snap.error!)));
                }
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.black,
                    ),
                  );
                }
                final products = snap.data!
                    .where(
                      (p) =>
                          (!_lowOnly || p.isLowStock) &&
                          p.name.toLowerCase().contains(_query.toLowerCase()),
                    )
                    .toList();
                if (_lowOnly) {
                  products.sort((a, b) => a.stock.compareTo(b.stock));
                }
                if (products.isEmpty) {
                  return Center(
                    child: Text(
                      _lowOnly ? 'No low-stock products' : 'No products',
                      style: GoogleFonts.inter(color: AppColors.charcoal),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _ProductRow(
                    product: products[i],
                    onMinus: () => _adjust(products[i], -1),
                    onPlus: () => _adjust(products[i], 1),
                    onEdit: () => _openForm(products[i]),
                    onReviews: () => _showReviews(products[i]),
                    onDelete: () => _delete(products[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  final Product product;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback onEdit;
  final VoidCallback onReviews;
  final VoidCallback onDelete;

  const _ProductRow({
    required this.product,
    required this.onMinus,
    required this.onPlus,
    required this.onEdit,
    required this.onReviews,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return MonoCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              width: 56,
              height: 68,
              child: ProductImage(
                imageUrl: product.imageUrl,
                productName: product.name,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatPeso(product.price)} · ★ ${product.rating.toStringAsFixed(1)} (${product.reviewCount})',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _StockButton(
                      icon: Icons.remove,
                      onTap: product.stock > 0 ? onMinus : null,
                    ),
                    Container(
                      constraints: const BoxConstraints(minWidth: 40),
                      alignment: Alignment.center,
                      child: Text(
                        '${product.stock}',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _StockButton(icon: Icons.add, onTap: onPlus),
                    const SizedBox(width: 8),
                    if (product.isSoldOut)
                      const MonoBadge('Sold out')
                    else if (product.isLowStock)
                      const MonoBadge('Low'),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            color: AppColors.white,
            surfaceTintColor: AppColors.white,
            onSelected: (v) => switch (v) {
              'edit' => onEdit(),
              'reviews' => onReviews(),
              _ => onDelete(),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'reviews', child: Text('View Reviews')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }
}

class _StockButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _StockButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.borderGray),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Icon(
          icon,
          size: 14,
          color: onTap == null ? AppColors.lightGray : AppColors.black,
        ),
      ),
    );
  }
}

/// Add / Edit product form with image URL or Cloudinary upload.
class AdminProductFormScreen extends StatefulWidget {
  final Product? product;

  const AdminProductFormScreen({super.key, this.product});

  @override
  State<AdminProductFormScreen> createState() => _AdminProductFormScreenState();
}

class _AdminProductFormScreenState extends State<AdminProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _stock;
  late final TextEditingController _description;

  /// One or more categories, in the order the admin picked them.
  late List<String> _categories;

  /// Product photos in display order. The first one is the cover.
  late List<String> _images;
  bool _saving = false;
  bool _uploading = false;

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _price = TextEditingController(
      text: p == null ? '' : p.price.toStringAsFixed(2),
    );
    _stock = TextEditingController(text: p == null ? '' : '${p.stock}');
    _description = TextEditingController(text: p?.description ?? '');
    _images = p == null ? [] : List.of(p.allImages.where((i) => i.isNotEmpty));
    _categories = p == null
        ? [ProductCategory.all.first]
        : List.of(p.categories);
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _stock, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  // ───────────── Photo management ─────────────

  /// Picks a photo, uploads it to Cloudinary and adds it to the end of the
  /// list (or as the cover when there are no photos yet).
  Future<void> _uploadPhoto() async {
    if (!AppConfig.cloudinaryEnabled) {
      showMonoSnack(
        context,
        'Set cloudinaryCloudName + cloudinaryUploadPreset in app_config.dart first.',
        isError: true,
      );
      return;
    }
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      setState(() => _uploading = true);
      final url = await CloudinaryService().uploadImage(
        await file.readAsBytes(),
        file.name,
      );
      setState(() {
        if (!_images.contains(url)) _images.add(url);
      });
      if (mounted) showMonoSnack(context, 'Photo uploaded to Cloudinary.');
    } catch (e) {
      if (mounted) showMonoSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _addByUrl() async {
    final url = await showDialog<String>(
      context: context,
      builder: (_) => const _UrlDialog(),
    );
    final clean = url?.trim() ?? '';
    if (clean.isEmpty) return;
    if (_images.contains(clean)) {
      if (mounted) showMonoSnack(context, 'That photo is already added.');
      return;
    }
    setState(() => _images.add(clean));
  }

  void _setCover(int index) {
    if (index == 0) return;
    setState(() => _images.insert(0, _images.removeAt(index)));
    showMonoSnack(context, 'Set as cover photo.');
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _images.length) return;
    setState(() => _images.insert(target, _images.removeAt(index)));
  }

  Future<void> _delete(int index) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        title: Text(
          'Remove this photo?',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
        ),
        content: Text(
          index == 0
              ? 'This is the cover. The next photo becomes the new cover.'
              : 'The photo will be removed from this product.',
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.charcoal),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.charcoal),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Remove',
              style: TextStyle(
                color: AppColors.black,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok == true) setState(() => _images.removeAt(index));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_images.isEmpty) {
      showMonoSnack(context, 'Add at least one photo.', isError: true);
      return;
    }
    setState(() => _saving = true);
    final product = Product(
      id: widget.product?.id ?? '',
      name: _name.text.trim(),
      category: _categories.first,
      categories: List.of(_categories),
      price: double.parse(_price.text.trim()),
      rating: widget.product?.rating ?? 0,
      reviewCount: widget.product?.reviewCount ?? 0,
      description: _description.text.trim(),
      imageUrl: _images.first, // first photo = cover
      images: List.of(_images),
      stock: int.parse(_stock.text.trim()),
    );
    try {
      await FirestoreService.instance.saveProduct(product);
      if (!mounted) return;
      showMonoSnack(context, _isEdit ? 'Product updated.' : 'Product added.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _req(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: monoAppBar(context, _isEdit ? 'Edit Product' : 'Add Product'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
          children: [
            // Cover preview
            GestureDetector(
              onTap: _uploading || _images.isNotEmpty ? null : _uploadPhoto,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 200,
                  child: _images.isEmpty
                      ? Container(
                          color: AppColors.offWhite,
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.add_a_photo_outlined,
                                size: 36,
                                color: AppColors.charcoal,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Tap to upload product photo',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppColors.charcoal,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            ProductImage(
                              imageUrl: _images.first,
                              productName: _name.text,
                              width: double.infinity,
                              height: 200,
                            ),
                            const Positioned(
                              left: 10,
                              top: 10,
                              child: MonoBadge('Cover'),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: SectionLabel('Photos (${_images.length})')),
                Text(
                  'First photo is the cover',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.charcoal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_images.isNotEmpty)
              SizedBox(
                height: 168,
                child: ReorderableListView.builder(
                  scrollDirection: Axis.horizontal,
                  buildDefaultDragHandles: false,
                  itemCount: _images.length,
                  onReorderItem: (from, to) => setState(
                    () => _images.insert(to, _images.removeAt(from)),
                  ),
                  itemBuilder: (context, i) => _PhotoTile(
                    key: ValueKey(_images[i]),
                    index: i,
                    url: _images[i],
                    productName: _name.text,
                    isCover: i == 0,
                    isLast: i == _images.length - 1,
                    onSetCover: () => _setCover(i),
                    onLeft: () => _move(i, -1),
                    onRight: () => _move(i, 1),
                    onDelete: () => _delete(i),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _uploading ? null : _uploadPhoto,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 46),
                    ),
                    icon: _uploading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.black,
                            ),
                          )
                        : const Icon(Icons.cloud_upload_outlined, size: 18),
                    label: const Text('Upload Photo'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _addByUrl,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 46),
                    ),
                    icon: const Icon(Icons.link, size: 18),
                    label: const Text('Add by URL'),
                  ),
                ),
              ],
            ),
            if (!AppConfig.cloudinaryEnabled) ...[
              const SizedBox(height: 6),
              Text(
                'Cloudinary is not set up yet: add your cloud name and unsigned '
                'upload preset in lib/config/app_config.dart. You can still add a photo by URL.',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColors.charcoal,
                ),
              ),
            ],
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Product Name'),
              validator: _req,
            ),
            const SizedBox(height: 12),
            Text(
              'Categories (choose one or more)',
              style: GoogleFonts.inter(fontSize: 12, color: AppColors.charcoal),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in ProductCategory.all)
                  FilterChip(
                    label: Text(
                      c,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _categories.contains(c)
                            ? AppColors.white
                            : AppColors.black,
                      ),
                    ),
                    selected: _categories.contains(c),
                    showCheckmark: false,
                    selectedColor: AppColors.black,
                    backgroundColor: AppColors.white,
                    side: const BorderSide(color: AppColors.black),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _categories.add(c);
                      } else if (_categories.length > 1) {
                        _categories.remove(c);
                      } else {
                        showMonoSnack(context, 'Keep at least one category.');
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Price (₱)'),
                    validator: (v) => double.tryParse(v?.trim() ?? '') == null
                        ? 'Enter a price'
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _stock,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Stock'),
                    validator: (v) => int.tryParse(v?.trim() ?? '') == null
                        ? 'Enter stock'
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Description'),
              validator: _req,
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: _isEdit ? 'Save Changes' : 'Add Product',
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// One photo in the admin photo strip: drag to reorder, or use the buttons
/// to set as cover, move left/right, or delete.
class _PhotoTile extends StatelessWidget {
  final int index;
  final String url;
  final String productName;
  final bool isCover;
  final bool isLast;
  final VoidCallback onSetCover;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onDelete;

  const _PhotoTile({
    super.key,
    required this.index,
    required this.url,
    required this.productName,
    required this.isCover,
    required this.isLast,
    required this.onSetCover,
    required this.onLeft,
    required this.onRight,
    required this.onDelete,
  });

  Widget _iconButton(IconData icon, String tooltip, VoidCallback? onTap) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 26,
          height: 26,
          child: Icon(
            icon,
            size: 16,
            color: onTap == null ? AppColors.lightGray : AppColors.black,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 110,
      margin: const EdgeInsets.only(right: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isCover ? AppColors.black : AppColors.borderGray,
          width: isCover ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: ReorderableDragStartListener(
              index: index,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(5),
                    ),
                    child: ProductImage(
                      imageUrl: url,
                      productName: productName,
                    ),
                  ),
                  Positioned(
                    left: 4,
                    top: 4,
                    child: MonoBadge(isCover ? 'Cover' : '${index + 1}'),
                  ),
                  const Positioned(
                    right: 4,
                    top: 4,
                    child: Icon(
                      Icons.drag_indicator,
                      size: 16,
                      color: AppColors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _iconButton(
                  Icons.chevron_left,
                  'Move left',
                  index == 0 ? null : onLeft,
                ),
                _iconButton(
                  isCover ? Icons.star : Icons.star_outline,
                  'Set as cover',
                  isCover ? null : onSetCover,
                ),
                _iconButton(Icons.delete_outline, 'Delete photo', onDelete),
                _iconButton(
                  Icons.chevron_right,
                  'Move right',
                  isLast ? null : onRight,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UrlDialog extends StatefulWidget {
  const _UrlDialog();

  @override
  State<_UrlDialog> createState() => _UrlDialogState();
}

class _UrlDialogState extends State<_UrlDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.white,
      surfaceTintColor: AppColors.white,
      title: Text(
        'Add photo by URL',
        style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'https://… or lib/melgardo-img/…',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppColors.charcoal),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text(
            'Add',
            style: TextStyle(
              color: AppColors.black,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
