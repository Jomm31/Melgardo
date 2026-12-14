// lib/screens/checkout_screen.dart

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../models/order.dart';
import '../models/shipping_address.dart';
import '../models/store_settings.dart';
import '../providers/cart_provider.dart';
import '../services/auth_service.dart';
import '../services/courier_service.dart';
import '../services/firestore_service.dart';
import '../services/image_upload_service.dart';
import '../theme/app_theme.dart';
import '../utils/ui_helpers.dart';
import '../widgets/address_form.dart';
import '../widgets/image_viewer.dart';
import '../widgets/product_image.dart';
import 'order_receipt_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final List<CartItem> items;

  /// True when checking out the whole cart (cart is cleared afterwards).
  /// False for "Buy Now" on a single product.
  final bool fromCart;

  const CheckoutScreen({
    super.key,
    required this.items,
    required this.fromCart,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _courierService = CourierService();

  late ShippingAddress _address;
  String _courier = Courier.jnt;
  String _payment = PaymentMethod.cod;
  final Map<String, ShippingQuote> _quotes = {};
  bool _quoting = false;
  bool _placing = false;
  bool _saveAddress = true;
  String _quoteKey = '';

  /// Admin-managed GCash details (number, account name, QR).
  StoreSettings? _settings;
  StreamSubscription<StoreSettings>? _settingsSub;

  /// GCash payment receipt uploaded by the customer.
  String? _receiptUrl;
  bool _uploadingReceipt = false;

  double get _subtotal => widget.items.fold(0, (s, i) => s + i.lineTotal);
  ShippingQuote? get _quote => _quotes[_courier];
  double get _shipping => _quote?.fee ?? 0;
  double get _total => _subtotal + _shipping;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthService>().currentUser;
    final saved = user?.savedAddress;
    _address = (saved ?? const ShippingAddress()).copyWith(
      recipientName: (saved?.recipientName.isNotEmpty ?? false)
          ? saved!.recipientName
          : user?.fullName ?? '',
      phone: (saved?.phone.isNotEmpty ?? false)
          ? saved!.phone
          : user?.phone ?? '',
    );
    _refreshQuotes();
    _settingsSub = FirestoreService.instance.streamStoreSettings().listen(
      (v) {
        if (mounted) setState(() => _settings = v);
      },
      onError: (Object e) {
        debugPrint('[Melgardo] Could not load GCash details: $e');
        if (mounted) setState(() => _settings = const StoreSettings());
      },
    );
  }

  @override
  void dispose() {
    _settingsSub?.cancel();
    super.dispose();
  }

  Future<void> _uploadReceipt() async {
    setState(() => _uploadingReceipt = true);
    try {
      final url = await ImageUploadService.pickAndUpload(
        folder: 'melgardo/receipts',
        maxWidth: 1200,
      );
      if (url != null && mounted) setState(() => _receiptUrl = url);
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _uploadingReceipt = false);
    }
  }

  void _onAddressChanged(ShippingAddress a) {
    _address = a;
    _refreshQuotes();
  }

  Future<void> _refreshQuotes() async {
    final key = '${_address.regionName}|${_address.cityName}';
    if (key == _quoteKey) return;
    _quoteKey = key;
    if (_address.regionName.isEmpty || _address.cityName.isEmpty) {
      setState(() => _quotes.clear());
      return;
    }
    setState(() => _quoting = true);
    try {
      final results = await Future.wait([
        for (final c in Courier.all)
          _courierService.calculateShippingRate(
            courier: c,
            destinationRegion: _address.regionName,
            destinationCity: _address.cityName,
            islandGroup: _address.islandGroup,
          ),
      ]);
      if (!mounted || key != _quoteKey) return;
      setState(() {
        for (final q in results) {
          _quotes[q.courier] = q;
        }
      });
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  Future<void> _placeOrder() async {
    final auth = context.read<AuthService>();
    final cart = context.read<CartProvider>();
    final user = auth.currentUser;
    if (user == null) return;

    if (!(_formKey.currentState?.validate() ?? false) || !_address.isComplete) {
      showMonoSnack(
        context,
        'Please complete your delivery address.',
        isError: true,
      );
      return;
    }
    final quote = _quote;
    if (quote == null) {
      showMonoSnack(context, 'Select a courier to continue.', isError: true);
      return;
    }

    final isGcash = _payment == PaymentMethod.gcash;
    if (isGcash) {
      if (!(_settings?.gcashReady ?? false)) {
        showMonoSnack(
          context,
          'GCash is not available yet. Please choose another payment method.',
          isError: true,
        );
        return;
      }
      if (_receiptUrl == null) {
        showMonoSnack(
          context,
          'Please upload your GCash payment receipt.',
          isError: true,
        );
        return;
      }
    }

    setState(() => _placing = true);
    try {
      final orderRef = 'MEL-${DateTime.now().millisecondsSinceEpoch}';
      final shipment = await _courierService.createShipmentOrder(
        courier: _courier,
        orderReference: orderRef,
        recipient: _address,
        itemCount: widget.items.fold(0, (s, i) => s + i.quantity),
        declaredValue: _subtotal,
        codAmount: _payment == PaymentMethod.cod ? _total : 0,
      );

      final draft = OrderModel(
        id: '',
        userId: user.uid,
        customerName: _address.recipientName,
        customerEmail: user.email,
        items: widget.items.map((i) => i.toOrderItem()).toList(),
        address: _address,
        courier: _courier,
        waybillNumber: shipment.waybillNumber,
        shipmentStatus: shipment.status,
        estimatedDelivery: quote.estimatedDateRange(DateTime.now()),
        subtotal: _subtotal,
        shippingFee: quote.fee,
        total: _total,
        paymentMethod: _payment,
        paymentStatus: isGcash
            ? PaymentStatus.pendingVerification
            : PaymentStatus.codPending,
        paymentProofUrl: isGcash ? _receiptUrl : null,
        status: OrderStatus.pending,
        createdAt: DateTime.now(),
      );

      final order = await FirestoreService.instance.placeOrder(
        draft,
        clearCart: widget.fromCart,
      );

      if (widget.fromCart) cart.clearCart(syncRemote: false);
      if (_saveAddress) {
        auth.updateProfile(savedAddress: _address).catchError((Object e) {
          debugPrint('[Melgardo] Could not save address: $e');
        });
      }
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => OrderReceiptScreen(order: order)),
      );
    } catch (e) {
      if (mounted) showMonoSnack(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: monoAppBar(context, 'Checkout'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          children: [
            const SectionLabel('1 · Delivery Address'),
            const SizedBox(height: 12),
            AddressForm(initial: _address, onChanged: _onAddressChanged),
            CheckboxListTile(
              value: _saveAddress,
              onChanged: (v) => setState(() => _saveAddress = v ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.black,
              dense: true,
              title: Text(
                'Save as my default address',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.charcoal,
                ),
              ),
            ),
            const SizedBox(height: 20),
            const SectionLabel('2 · Courier (Door-to-Door)'),
            const SizedBox(height: 12),
            for (final c in Courier.all) ...[
              _ChoiceCard(
                selected: _courier == c,
                onTap: () => setState(() => _courier = c),
                icon: Icons.local_shipping_outlined,
                title: '${Courier.displayName(c)} (Door-to-Door)',
                subtitle: _quotes[c] == null
                    ? (_quoting
                          ? 'Calculating rate…'
                          : 'Select your address to see the rate')
                    : '${_quotes[c]!.zone.label} · ${_quotes[c]!.etaLabel} · Pickup from ${AppConfig.originCity}',
                trailing: _quotes[c] == null
                    ? null
                    : formatPeso(_quotes[c]!.fee),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 10),
            const SectionLabel('3 · Payment Method'),
            const SizedBox(height: 12),
            _ChoiceCard(
              selected: _payment == PaymentMethod.gcash,
              onTap: () => setState(() => _payment = PaymentMethod.gcash),
              icon: Icons.account_balance_wallet_outlined,
              title: 'GCash',
              subtitle: 'Send to the store\'s GCash, then upload your receipt',
            ),
            if (_payment == PaymentMethod.gcash) ...[
              const SizedBox(height: 10),
              _GcashPayPanel(
                settings: _settings,
                amount: _total,
                receiptUrl: _receiptUrl,
                uploading: _uploadingReceipt,
                onUpload: _uploadReceipt,
                onRemove: () => setState(() => _receiptUrl = null),
              ),
            ],
            const SizedBox(height: 10),
            _ChoiceCard(
              selected: _payment == PaymentMethod.cod,
              onTap: () => setState(() => _payment = PaymentMethod.cod),
              icon: Icons.payments_outlined,
              title: 'Cash on Delivery (COD)',
              subtitle: 'Pay the rider when your parcel arrives',
            ),
            const SizedBox(height: 24),
            const SectionLabel('4 · Order Summary'),
            const SizedBox(height: 12),
            MonoCard(
              child: Column(
                children: [
                  for (final item in widget.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: SizedBox(
                              width: 44,
                              height: 52,
                              child: ProductImage(
                                imageUrl: item.product.imageUrl,
                                productName: item.product.name,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '${item.product.name}  ×${item.quantity}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: AppColors.black,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatPeso(item.lineTotal),
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Divider(height: 20),
                  _SummaryLine('Subtotal', formatPeso(_subtotal)),
                  const SizedBox(height: 6),
                  _SummaryLine(
                    'Shipping Fee${_quote == null ? '' : ' (${_quote!.courier})'}',
                    _quote == null ? '—' : formatPeso(_shipping),
                  ),
                  const Divider(height: 24),
                  _SummaryLine('Total', formatPeso(_total), bold: true),
                ],
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Confirm & Place Order',
              loading: _placing,
              onPressed: _placeOrder,
            ),
          ],
        ),
      ),
    );
  }
}

/// GCash instructions from the admin (number, account name, QR) plus the
/// payment receipt upload.
class _GcashPayPanel extends StatelessWidget {
  final StoreSettings? settings;
  final double amount;
  final String? receiptUrl;
  final bool uploading;
  final VoidCallback onUpload;
  final VoidCallback onRemove;

  const _GcashPayPanel({
    required this.settings,
    required this.amount,
    required this.receiptUrl,
    required this.uploading,
    required this.onUpload,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final s = settings;
    if (s == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.black,
          ),
        ),
      );
    }
    if (!s.gcashReady) {
      return MonoCard(
        color: AppColors.offWhite,
        child: Text(
          'The store has not set up its GCash details yet. Please choose '
          'Cash on Delivery for now.',
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.charcoal,
            height: 1.5,
          ),
        ),
      );
    }
    final label = GoogleFonts.inter(fontSize: 11, color: AppColors.charcoal);
    final value = GoogleFonts.inter(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: AppColors.black,
    );
    return MonoCard(
      color: AppColors.offWhite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Send ${formatPeso(amount)} via GCash to:',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 12),
          Text('GCash Number', style: label),
          Row(
            children: [
              Expanded(child: SelectableText(s.gcashNumber, style: value)),
              IconButton(
                tooltip: 'Copy GCash number',
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(text: s.gcashNumber.replaceAll(' ', '')),
                  );
                  showMonoSnack(context, 'GCash number copied.');
                },
              ),
            ],
          ),
          Text('Account Name', style: label),
          const SizedBox(height: 2),
          Text(s.gcashAccountName, style: value),
          if (s.gcashQrUrl.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('Or scan the GCash QR', style: label),
            const SizedBox(height: 8),
            Center(
              child: GestureDetector(
                onTap: () => showImageViewer(
                  context,
                  imageUrl: s.gcashQrUrl,
                  title: 'GCash QR',
                ),
                child: Container(
                  width: 200,
                  height: 200,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.borderGray),
                  ),
                  child: ProductImage(
                    imageUrl: s.gcashQrUrl,
                    productName: 'GCash QR',
                    fit: BoxFit.contain,
                    placeholderIcon: Icons.qr_code_2,
                  ),
                ),
              ),
            ),
          ],
          const Divider(height: 28),
          Text(
            'Upload Payment Receipt',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Take a screenshot of the GCash confirmation and upload it here. '
            'We will check it and confirm your payment.',
            style: label.copyWith(height: 1.5),
          ),
          const SizedBox(height: 10),
          if (receiptUrl != null) ...[
            Row(
              children: [
                GestureDetector(
                  onTap: () => showImageViewer(
                    context,
                    imageUrl: receiptUrl!,
                    title: 'Payment Receipt',
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 64,
                      height: 88,
                      child: ProductImage(
                        imageUrl: receiptUrl!,
                        productName: 'Receipt',
                        placeholderIcon: Icons.receipt_long_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Receipt attached',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: uploading ? null : onRemove,
                  child: const Text(
                    'Remove',
                    style: TextStyle(color: AppColors.charcoal),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: uploading ? null : onUpload,
            icon: uploading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.black,
                    ),
                  )
                : const Icon(Icons.upload_outlined, size: 18),
            label: Text(
              receiptUrl == null ? 'Upload Receipt' : 'Replace Receipt',
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _SummaryLine(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: bold ? 14 : 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              color: bold ? AppColors.black : AppColors.charcoal,
            ),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: bold ? 18 : 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: AppColors.black,
          ),
        ),
      ],
    );
  }
}

/// Monochrome radio card used for courier and payment options.
class _ChoiceCard extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailing;

  const _ChoiceCard({
    required this.selected,
    required this.onTap,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? AppColors.offWhite : AppColors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppColors.black : AppColors.borderGray,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 20,
                color: selected ? AppColors.black : AppColors.lightGray,
              ),
              const SizedBox(width: 12),
              Icon(icon, size: 20, color: AppColors.black),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.charcoal,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Text(
                  trailing!,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.black,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
