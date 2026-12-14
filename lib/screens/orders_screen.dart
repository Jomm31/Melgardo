// lib/screens/orders_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../services/auth_service.dart';
import '../services/courier_service.dart';
import '../services/firestore_service.dart';
import '../services/image_upload_service.dart';
import '../theme/app_theme.dart';
import '../utils/app_exception.dart';
import '../utils/ui_helpers.dart';
import '../widgets/product_image.dart';
import '../widgets/review_form_sheet.dart';
import '../widgets/tracking_sheet.dart';

class OrdersScreen extends StatefulWidget {
  final bool showAsTab;
  final VoidCallback? onBrowse;

  const OrdersScreen({super.key, this.showAsTab = false, this.onBrowse});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  Stream<List<OrderModel>>? _stream;
  String? _uid;

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthService>().uid;
    if (uid != _uid) {
      _uid = uid;
      _stream = uid == null
          ? null
          : FirestoreService.instance.streamUserOrders(uid);
    }

    final body = _stream == null
        ? const SizedBox.shrink()
        : StreamBuilder<List<OrderModel>>(
            stream: _stream,
            builder: (context, snap) {
              if (snap.hasError) {
                return _Empty(
                  title: 'Could not load orders',
                  message: friendlyError(snap.error!),
                );
              }
              if (!snap.hasData) {
                return const Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.black,
                  ),
                );
              }
              final orders = snap.data!;
              if (orders.isEmpty) {
                return _Empty(
                  title: 'No orders yet',
                  message:
                      'Your purchases and parcel tracking will appear here.',
                  onBrowse: widget.onBrowse,
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: orders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (_, i) => OrderCard(order: orders[i]),
              );
            },
          );

    if (widget.showAsTab) {
      return Column(
        children: [
          Container(
            height: 56,
            alignment: Alignment.center,
            child: Text(
              'MY ORDERS',
              style: Theme.of(context).appBarTheme.titleTextStyle,
            ),
          ),
          const Divider(height: 1),
          Expanded(child: body),
        ],
      );
    }
    return Scaffold(appBar: monoAppBar(context, 'My Orders'), body: body);
  }
}

/// Order history card with courier badge, waybill, tracking and reviews.
class OrderCard extends StatelessWidget {
  final OrderModel order;

  const OrderCard({super.key, required this.order});

  /// Re-upload a GCash receipt after the admin rejected it (or none was sent).
  Future<void> _uploadReceipt(BuildContext context) async {
    try {
      final url = await ImageUploadService.pickAndUpload(
        folder: 'melgardo/receipts',
      );
      if (url == null) return;
      await FirestoreService.instance.submitPaymentProof(order.id, url);
      if (context.mounted) {
        showMonoSnack(context, 'Receipt sent. We will check it shortly.');
      }
    } catch (e) {
      if (context.mounted) showErrorSnack(context, e);
    }
  }

  Future<void> _rate(BuildContext context) async {
    // Items not reviewed yet; once all are rated, any item can be edited.
    final notYet = order.items
        .where((i) => !order.reviewedProductIds.contains(i.productId))
        .toList();
    final pending = notYet.isEmpty ? order.items : notYet;
    final editing = notYet.isEmpty;
    if (pending.length == 1) {
      await showReviewFormSheet(
        context,
        productId: pending.first.productId,
        productName: pending.first.name,
        orderId: order.id,
      );
      return;
    }
    final picked = await showModalBottomSheet<OrderItem>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            SectionLabel(
              editing ? 'Choose a review to edit' : 'Choose an item to review',
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            ),
            for (final item in pending)
              ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    width: 40,
                    height: 48,
                    child: ProductImage(
                      imageUrl: item.imageUrl,
                      productName: item.name,
                    ),
                  ),
                ),
                title: Text(item.name, style: GoogleFonts.inter(fontSize: 13)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(ctx, item),
              ),
          ],
        ),
      ),
    );
    if (picked != null && context.mounted) {
      await showReviewFormSheet(
        context,
        productId: picked.productId,
        productName: picked.name,
        orderId: order.id,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final allReviewed = order.items.every(
      (i) => order.reviewedProductIds.contains(i.productId),
    );
    return MonoCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Row(
              children: [
                const MonoBadge(Courier.jnt),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    order.waybillNumber,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                MonoBadge(order.status, filled: order.isDelivered),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final item in order.items.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: SizedBox(
                            width: 44,
                            height: 52,
                            child: ProductImage(
                              imageUrl: item.imageUrl,
                              productName: item.name,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${item.name} ×${item.quantity}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                        if (order.reviewedProductIds.contains(item.productId))
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(
                              Icons.star,
                              size: 14,
                              color: AppColors.black,
                            ),
                          ),
                      ],
                    ),
                  ),
                if (order.items.length > 3)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '+${order.items.length - 3} more item(s)',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.charcoal,
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${formatDate(order.createdAt)} · ${order.paymentMethod}'
                        '\nPayment: ${order.paymentStatus}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                    Text(
                      formatPeso(order.total),
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.black,
                      ),
                    ),
                  ],
                ),
                if (order.isGcash &&
                    (order.paymentStatus == PaymentStatus.rejected ||
                        !order.hasPaymentProof)) ...[
                  const SizedBox(height: 10),
                  Text(
                    order.paymentStatus == PaymentStatus.rejected
                        ? 'Your GCash receipt could not be verified. Please upload a clear screenshot of the payment.'
                        : 'Please upload your GCash payment receipt.',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: AppColors.charcoal,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () => _uploadReceipt(context),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    icon: const Icon(Icons.upload_outlined, size: 16),
                    label: const Text('Upload Receipt'),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => showTrackingSheet(context, order),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: const Icon(
                          Icons.local_shipping_outlined,
                          size: 16,
                        ),
                        label: Text(
                          'Track Parcel',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (order.isDelivered) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _rate(context),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 42),
                            disabledBackgroundColor: AppColors.offWhite,
                          ),
                          icon: Icon(
                            allReviewed
                                ? Icons.edit_outlined
                                : Icons.star_outline,
                            size: 16,
                          ),
                          label: Text(
                            allReviewed ? 'Edit Review' : 'Rate & Review',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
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

class _Empty extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback? onBrowse;

  const _Empty({required this.title, required this.message, this.onBrowse});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.offWhite,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.borderGray),
              ),
              child: const Icon(
                Icons.receipt_long_outlined,
                size: 34,
                color: AppColors.lightGray,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.charcoal),
            ),
            if (onBrowse != null) ...[
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: onBrowse,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(200, 48),
                ),
                child: const Text('Browse Collection'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
