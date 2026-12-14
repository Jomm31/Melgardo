// lib/screens/admin/admin_orders_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/order.dart';
import '../../services/courier_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_exception.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/image_viewer.dart';
import '../../widgets/product_image.dart';
import '../../widgets/tracking_sheet.dart';

class AdminOrdersScreen extends StatefulWidget {
  /// Optional filter to open with, e.g. [AdminOrdersScreen.toVerify].
  final String initialFilter;

  const AdminOrdersScreen({super.key, this.initialFilter = 'All'});

  /// Filter chip for GCash payments waiting for a receipt check.
  static const toVerify = 'GCash to Verify';

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  late final Stream<List<OrderModel>> _stream = FirestoreService.instance
      .streamAllOrders();
  late String _filter = widget.initialFilter;
  final Set<String> _updating = {};

  static const _filters = [
    'All',
    AdminOrdersScreen.toVerify,
    OrderStatus.pending,
    OrderStatus.confirmed,
    OrderStatus.shipped,
    OrderStatus.delivered,
    OrderStatus.cancelled,
  ];

  Future<void> _setStatus(OrderModel o, String status) async {
    setState(() => _updating.add(o.id));
    try {
      await FirestoreService.instance.updateOrderStatus(o.id, status);
      if (mounted) showMonoSnack(context, 'Order #${o.shortId} → $status');
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _updating.remove(o.id));
    }
  }

  Future<void> _setPayment(OrderModel o, String paymentStatus) async {
    setState(() => _updating.add(o.id));
    try {
      await FirestoreService.instance.updatePaymentStatus(o.id, paymentStatus);
      if (mounted) {
        showMonoSnack(context, 'Order #${o.shortId} payment → $paymentStatus');
      }
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _updating.remove(o.id));
    }
  }

  bool _matches(OrderModel o) => switch (_filter) {
    'All' => true,
    AdminOrdersScreen.toVerify =>
      o.isGcash && o.paymentStatus == PaymentStatus.pendingVerification,
    _ => o.status == _filter,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: monoAppBar(context, 'Customer Orders'),
      body: Column(
        children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              children: _filters.map((f) {
                final selected = f == _filter;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      f,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected ? AppColors.white : AppColors.black,
                      ),
                    ),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: AppColors.black,
                    backgroundColor: AppColors.white,
                    side: const BorderSide(color: AppColors.black),
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: StreamBuilder<List<OrderModel>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        '${friendlyError(snap.error!)}\nOnly admin accounts can view all orders.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          color: AppColors.charcoal,
                          height: 1.5,
                        ),
                      ),
                    ),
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
                final orders = snap.data!.where(_matches).toList();
                if (orders.isEmpty) {
                  return Center(
                    child: Text(
                      'No orders',
                      style: GoogleFonts.inter(color: AppColors.charcoal),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: orders.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _AdminOrderCard(
                    order: orders[i],
                    updating: _updating.contains(orders[i].id),
                    onStatus: (s) => _setStatus(orders[i], s),
                    onPayment: (s) => _setPayment(orders[i], s),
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

class _AdminOrderCard extends StatelessWidget {
  final OrderModel order;
  final bool updating;
  final ValueChanged<String> onStatus;
  final ValueChanged<String> onPayment;

  const _AdminOrderCard({
    required this.order,
    required this.updating,
    required this.onStatus,
    required this.onPayment,
  });

  @override
  Widget build(BuildContext context) {
    final next = order.status == OrderStatus.cancelled
        ? null
        : OrderStatus.next(order.status);
    return MonoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Order #${order.shortId}',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              MonoBadge(order.status, filled: order.isDelivered),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${order.customerName} · ${order.address.phone}\n${order.customerEmail}',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.charcoal,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const MonoBadge(Courier.jnt),
              const SizedBox(width: 8),
              Expanded(
                child: SelectableText(
                  order.waybillNumber,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${Courier.displayName(order.courier)} → ${order.address.cityName}, ${order.address.regionName}',
            style: GoogleFonts.inter(fontSize: 11, color: AppColors.charcoal),
          ),
          const Divider(height: 22),
          for (final i in order.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '• ${i.name} ×${i.quantity}',
                style: GoogleFonts.inter(fontSize: 12, color: AppColors.black),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatDateTime(order.createdAt),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.charcoal,
                    height: 1.4,
                  ),
                ),
              ),
              Text(
                formatPeso(order.total),
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _PaymentPanel(order: order, updating: updating, onPayment: onPayment),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: next == null
                    ? OutlinedButton.icon(
                        onPressed: () => showTrackingSheet(context, order),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        icon: const Icon(
                          Icons.local_shipping_outlined,
                          size: 16,
                        ),
                        label: const Text('Track'),
                      )
                    : ElevatedButton(
                        onPressed: updating ? null : () => onStatus(next),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 42),
                        ),
                        child: updating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : Text(
                                'Mark as $next',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.white,
                                ),
                              ),
                      ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Set status',
                color: AppColors.white,
                surfaceTintColor: AppColors.white,
                enabled: !updating,
                onSelected: onStatus,
                itemBuilder: (_) => [
                  for (final s in [...OrderStatus.flow, OrderStatus.cancelled])
                    PopupMenuItem(
                      value: s,
                      enabled: s != order.status,
                      child: Text(s),
                    ),
                ],
                child: Container(
                  height: 42,
                  width: 42,
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.black, width: 1.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.more_horiz, size: 18),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Payment method + status, the customer's GCash receipt and the admin's
/// payment status controls.
class _PaymentPanel extends StatelessWidget {
  final OrderModel order;
  final bool updating;
  final ValueChanged<String> onPayment;

  const _PaymentPanel({
    required this.order,
    required this.updating,
    required this.onPayment,
  });

  @override
  Widget build(BuildContext context) {
    final verifying =
        order.isGcash &&
        order.paymentStatus == PaymentStatus.pendingVerification;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.offWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Payment · ${order.paymentMethod}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              MonoBadge(
                order.paymentStatus,
                filled: order.paymentStatus == PaymentStatus.paid,
              ),
            ],
          ),
          if (order.isGcash) ...[
            const SizedBox(height: 10),
            if (order.hasPaymentProof)
              InkWell(
                onTap: () => showImageViewer(
                  context,
                  imageUrl: order.paymentProofUrl!,
                  title: 'Receipt · #${order.shortId}',
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        width: 48,
                        height: 64,
                        child: ProductImage(
                          imageUrl: order.paymentProofUrl!,
                          productName: 'Receipt',
                          placeholderIcon: Icons.receipt_long_outlined,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'View GCash receipt',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    const Icon(Icons.zoom_in, size: 18),
                  ],
                ),
              )
            else
              Text(
                'No receipt uploaded yet.',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColors.charcoal,
                ),
              ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (verifying) ...[
                Expanded(
                  child: ElevatedButton(
                    onPressed: updating
                        ? null
                        : () => onPayment(PaymentStatus.paid),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    // Shrinks the label to fit narrow phones.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Confirm Payment',
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: updating
                        ? null
                        : () => onPayment(PaymentStatus.rejected),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Reject',
                        maxLines: 1,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        ),
                      ),
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'Set payment status',
                color: AppColors.white,
                surfaceTintColor: AppColors.white,
                enabled: !updating,
                onSelected: onPayment,
                itemBuilder: (_) => [
                  for (final s in PaymentStatus.adminChoices)
                    PopupMenuItem(
                      value: s,
                      enabled: s != order.paymentStatus,
                      child: Text(s),
                    ),
                ],
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    border: Border.all(color: AppColors.black),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Payment',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
