// lib/widgets/review_form_sheet.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/review.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../utils/ui_helpers.dart';
import 'star_rating.dart';

/// Opens the review modal. A customer rates each product once; if they
/// already did, the modal opens their review for editing instead.
/// Returns true when a review was saved.
Future<bool> showReviewFormSheet(
  BuildContext context, {
  required String productId,
  required String productName,
  String? orderId,
}) async {
  final uid = context.read<AuthService>().uid;
  Review? existing;
  if (uid != null) {
    try {
      existing = await FirestoreService.instance.findUserReview(productId, uid);
    } catch (e) {
      debugPrint('[Melgardo] Could not load your review: $e');
    }
  }
  if (!context.mounted) return false;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _ReviewForm(
      productId: productId,
      productName: productName,
      orderId: orderId,
      existing: existing,
    ),
  );
  if (saved == true && context.mounted) {
    showMonoSnack(
      context,
      existing == null
          ? 'Thank you! Your review has been posted.'
          : 'Your review has been updated.',
    );
  }
  return saved ?? false;
}

class _ReviewForm extends StatefulWidget {
  final String productId;
  final String productName;
  final String? orderId;
  final Review? existing;

  const _ReviewForm({
    required this.productId,
    required this.productName,
    this.orderId,
    this.existing,
  });

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  late int _rating = widget.existing?.rating ?? 0;
  late final _comment = TextEditingController(text: widget.existing?.comment);
  bool _submitting = false;
  String? _error;

  bool get _editing => widget.existing != null;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final user = context.read<AuthService>().currentUser;
    if (user == null) return;
    if (_rating == 0) {
      setState(() => _error = 'Tap a star to rate this item.');
      return;
    }
    if (_comment.text.trim().length < 3) {
      setState(() => _error = 'Please write a short comment.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await FirestoreService.instance.submitProductReview(
        productId: widget.productId,
        userId: user.uid,
        userName: user.displayName,
        rating: _rating,
        comment: _comment.text,
        orderId: widget.orderId,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderGray,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SectionLabel(_editing ? 'Edit Your Review' : 'Rate & Review'),
              const SizedBox(height: 8),
              Text(
                widget.productName,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.black,
                ),
              ),
              if (_editing) ...[
                const SizedBox(height: 6),
                Text(
                  'You already rated this item. You can change your stars '
                  'and comment.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.charcoal,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              StarSelector(
                value: _rating,
                onChanged: (v) => setState(() {
                  _rating = v;
                  _error = null;
                }),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  _rating == 0 ? 'Tap to rate' : StarSelector.labels[_rating],
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _comment,
                maxLines: 4,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Share how it looks, fits and feels…',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 4),
                Text(
                  _error!,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.black,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                label: _editing ? 'Update Review' : 'Submit Feedback',
                loading: _submitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
