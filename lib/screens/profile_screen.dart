// lib/screens/profile_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/shipping_address.dart';
import '../services/auth_service.dart';
import '../services/image_upload_service.dart';
import '../theme/app_theme.dart';
import '../utils/ui_helpers.dart';
import '../widgets/address_form.dart';
import '../widgets/image_viewer.dart';
import 'orders_screen.dart';

/// View / edit name, phone and saved delivery address, plus sign out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late ShippingAddress _address;
  bool _editingAddress = false;
  bool _saving = false;
  bool _uploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthService>().currentUser;
    _name = TextEditingController(text: user?.fullName ?? '');
    _phone = TextEditingController(text: user?.phone ?? '');
    _address = user?.savedAddress ?? const ShippingAddress();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_editingAddress && !_address.isComplete) {
      showMonoSnack(
        context,
        'Please complete the saved address.',
        isError: true,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<AuthService>().updateProfile(
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        savedAddress: _editingAddress ? _address : null,
      );
      if (!mounted) return;
      setState(() => _editingAddress = false);
      showMonoSnack(context, 'Profile updated.');
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Picks a new profile picture, uploads it and saves it right away.
  Future<void> _changePhoto() async {
    final auth = context.read<AuthService>();
    setState(() => _uploadingPhoto = true);
    try {
      final url = await ImageUploadService.pickAndUpload(
        folder: 'melgardo/avatars',
        maxWidth: 512,
      );
      if (url == null) return;
      await auth.updateProfile(photoUrl: url);
      if (mounted) showMonoSnack(context, 'Profile picture updated.');
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _signOut() async {
    final auth = context.read<AuthService>();
    Navigator.popUntil(context, (r) => r.isFirst);
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final user = auth.currentUser;
    if (user == null) return const Scaffold();
    final saved = user.savedAddress;

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: monoAppBar(context, 'My Profile'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 40),
          children: [
            Center(
              child: Semantics(
                button: true,
                label: 'Change profile picture',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _uploadingPhoto ? null : _changePhoto,
                  child: Stack(
                    children: [
                      UserAvatar(user: user, radius: 42),
                      if (_uploadingPhoto)
                        const Positioned.fill(
                          child: CircleAvatar(
                            backgroundColor: Color(0x99000000),
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.black),
                          ),
                          child: const Icon(
                            Icons.photo_camera_outlined,
                            size: 14,
                            color: AppColors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: _uploadingPhoto ? null : _changePhoto,
                child: Text(
                  'Change Photo',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              user.displayName,
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.black,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              user.email,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.charcoal),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                MonoBadge(user.isAdmin ? 'Store Admin' : 'Customer'),
                if (auth.isDemoMode) ...[
                  const SizedBox(width: 6),
                  const MonoBadge('Demo Mode', filled: false),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Member since ${formatDate(user.createdAt)}',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppColors.lightGray,
              ),
            ),
            const SizedBox(height: 28),

            const SectionLabel('Personal Details'),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                prefixIcon: Icon(
                  Icons.person_outline,
                  size: 18,
                  color: AppColors.charcoal,
                ),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Mobile Number',
                prefixIcon: Icon(
                  Icons.phone_outlined,
                  size: 18,
                  color: AppColors.charcoal,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              initialValue: user.email,
              enabled: false,
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(
                  Icons.mail_outline,
                  size: 18,
                  color: AppColors.charcoal,
                ),
              ),
            ),
            const SizedBox(height: 28),

            Row(
              children: [
                const Expanded(child: SectionLabel('Saved Delivery Address')),
                TextButton(
                  onPressed: () =>
                      setState(() => _editingAddress = !_editingAddress),
                  child: Text(
                    _editingAddress
                        ? 'Cancel'
                        : (saved == null ? 'Add' : 'Edit'),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_editingAddress)
              AddressForm(
                initial: _address.recipientName.isEmpty
                    ? _address.copyWith(
                        recipientName: user.fullName,
                        phone: user.phone,
                      )
                    : _address,
                onChanged: (a) => _address = a,
              )
            else
              MonoCard(
                color: AppColors.offWhite,
                child: saved == null
                    ? Text(
                        'No saved address yet. It will be filled in at checkout.',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.charcoal,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${saved.recipientName} · ${saved.phone}',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            saved.singleLine,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.charcoal,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
              ),
            const SizedBox(height: 28),
            PrimaryButton(
              label: 'Save Changes',
              loading: _saving,
              onPressed: _save,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OrdersScreen()),
              ),
              icon: const Icon(Icons.receipt_long_outlined, size: 18),
              label: const Text('My Orders'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _signOut,
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Sign Out'),
            ),
          ],
        ),
      ),
    );
  }
}
