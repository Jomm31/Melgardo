// lib/screens/order_receipt_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/order.dart';
import '../services/courier_service.dart';
import '../theme/app_theme.dart';
import '../utils/ui_helpers.dart';
import '../widgets/tracking_sheet.dart';

/// Monochrome Order Receipt & Waybill shown after checkout.
class OrderReceiptScreen extends StatelessWidget {
  final OrderModel order;

  const OrderReceiptScreen({super.key, required this.order});

  /// Waybill shown without the "JNT-PH-" courier prefix.
  String get _trackingNumber => order.waybillNumber.replaceFirst(
    RegExp(r'^JNT-PH-', caseSensitive: false),
    '',
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('ORDER RECEIPT'),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
        children: [
          const Center(
            child: CircleAvatar(
              radius: 30,
              backgroundColor: AppColors.black,
              child: Icon(Icons.check, color: AppColors.white, size: 30),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Thank you for your order',
            textAlign: TextAlign.center,
            style: GoogleFonts.playfairDisplay(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Order #${order.shortId} · ${formatDateTime(order.createdAt)}',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.charcoal),
          ),
          const SizedBox(height: 24),

          // Waybill block
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.black,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TRACKING NUMBER',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                    color: AppColors.lightGray,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SelectableText(
                          _trackingNumber,
                          style: GoogleFonts.inter(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy tracking number',
                      icon: const Icon(
                        Icons.copy,
                        size: 18,
                        color: AppColors.white,
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _trackingNumber));
                        showMonoSnack(context, 'Tracking number copied');
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${order.shipmentStatus} · Door-to-Door from Davao City\n'
                  'Estimated delivery: ${order.estimatedDelivery}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.lightGray,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          MonoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Items'),
                const SizedBox(height: 10),
                for (final i in order.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _Line(
                      '${i.name} ×${i.quantity}',
                      formatPeso(i.lineTotal),
                    ),
                  ),
                const Divider(height: 20),
                _Line('Subtotal', formatPeso(order.subtotal)),
                const SizedBox(height: 4),
                _Line(
                  'Shipping (${Courier.displayName(order.courier)})',
                  formatPeso(order.shippingFee),
                ),
                const Divider(height: 20),
                _Line('Total', formatPeso(order.total), bold: true),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MonoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Deliver To'),
                const SizedBox(height: 8),
                Text(
                  '${order.address.recipientName} · ${order.address.phone}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  order.address.singleLine,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.charcoal,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 14),
                const SectionLabel('Payment'),
                const SizedBox(height: 8),
                Text(
                  '${order.paymentMethod} · ${order.paymentStatus}'
                  '${order.paymentReference == null ? '' : '\nRef: ${order.paymentReference}'}'
                  '${order.isGcash && order.hasPaymentProof ? '\nReceipt uploaded. We will confirm your GCash payment shortly.' : ''}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.charcoal,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => showTrackingSheet(context, order),
            icon: const Icon(Icons.local_shipping_outlined, size: 18),
            label: const Text('Track Parcel'),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'Continue Shopping',
            onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _Line(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              color: bold ? AppColors.black : AppColors.charcoal,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: bold ? 16 : 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: AppColors.black,
          ),
        ),
      ],
    );
  }
}
