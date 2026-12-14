// lib/screens/admin/admin_payment_settings_screen.dart
//
// Admin: GCash number, account name and QR code that customers see at
// checkout when they pay with GCash.

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/store_settings.dart';
import '../../services/firestore_service.dart';
import '../../services/image_upload_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/image_viewer.dart';
import '../../widgets/product_image.dart';

class AdminPaymentSettingsScreen extends StatefulWidget {
  const AdminPaymentSettingsScreen({super.key});

  @override
  State<AdminPaymentSettingsScreen> createState() =>
      _AdminPaymentSettingsScreenState();
}

class _AdminPaymentSettingsScreenState
    extends State<AdminPaymentSettingsScreen> {
  final _fs = FirestoreService.instance;
  final _formKey = GlobalKey<FormState>();
  final _number = TextEditingController();
  final _name = TextEditingController();
  String _qrUrl = '';
  bool _loaded = false;
  bool _saving = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _fs
        .streamStoreSettings()
        .first
        .then((s) {
          if (!mounted) return;
          setState(() {
            _number.text = s.gcashNumber;
            _name.text = s.gcashAccountName;
            _qrUrl = s.gcashQrUrl;
            _loaded = true;
          });
        })
        .catchError((Object e) {
          if (mounted) {
            setState(() => _loaded = true);
            showErrorSnack(context, e);
          }
        });
  }

  @override
  void dispose() {
    _number.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _uploadQr() async {
    setState(() => _uploading = true);
    try {
      final url = await ImageUploadService.pickAndUpload(
        folder: 'melgardo/settings',
        maxWidth: 900,
      );
      if (url != null && mounted) setState(() => _qrUrl = url);
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await _fs.saveStoreSettings(
        StoreSettings(
          gcashNumber: _number.text.trim(),
          gcashAccountName: _name.text.trim(),
          gcashQrUrl: _qrUrl,
        ),
      );
      if (mounted) showMonoSnack(context, 'GCash details saved.');
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: monoAppBar(context, 'GCash Payment Details'),
      body: !_loaded
          ? const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.black,
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                children: [
                  Text(
                    'Customers who pay with GCash see these details at '
                    'checkout, send the payment, then upload their receipt '
                    'for you to check under Customer Orders.',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.charcoal,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _number,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'GCash Number',
                      hintText: '0917 123 4567',
                      prefixIcon: Icon(
                        Icons.phone_iphone,
                        size: 18,
                        color: AppColors.charcoal,
                      ),
                    ),
                    validator: (v) {
                      final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      if (digits.length < 11) {
                        return 'Enter the 11-digit GCash number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'GCash Account Name',
                      prefixIcon: Icon(
                        Icons.badge_outlined,
                        size: 18,
                        color: AppColors.charcoal,
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 24),
                  const SectionLabel('GCash QR Code'),
                  const SizedBox(height: 10),
                  Center(
                    child: GestureDetector(
                      onTap: _qrUrl.isEmpty
                          ? null
                          : () => showImageViewer(
                              context,
                              imageUrl: _qrUrl,
                              title: 'GCash QR',
                            ),
                      child: Container(
                        width: 220,
                        height: 220,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.offWhite,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderGray),
                        ),
                        child: ProductImage(
                          imageUrl: _qrUrl,
                          productName: 'No QR uploaded yet',
                          fit: BoxFit.contain,
                          placeholderIcon: Icons.qr_code_2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _uploading ? null : _uploadQr,
                          icon: _uploading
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
                            _qrUrl.isEmpty ? 'Upload QR' : 'Replace QR',
                          ),
                        ),
                      ),
                      if (_qrUrl.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => setState(() => _qrUrl = ''),
                          child: const Text(
                            'Remove',
                            style: TextStyle(color: AppColors.charcoal),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 28),
                  PrimaryButton(
                    label: 'Save GCash Details',
                    loading: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
    );
  }
}
