// lib/screens/admin/admin_reviews_screen.dart
//
// Store-owner moderation: see every customer rating, reply publicly, or
// delete a review (the product's rating and count are recalculated).

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/product.dart';
import '../../models/review.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_exception.dart';
import '../../utils/ui_helpers.dart';
import '../../widgets/star_rating.dart';

class AdminReviewsScreen extends StatefulWidget {
  const AdminReviewsScreen({super.key});

  @override
  State<AdminReviewsScreen> createState() => _AdminReviewsScreenState();
}

class _AdminReviewsScreenState extends State<AdminReviewsScreen> {
  final _fs = FirestoreService.instance;
  late final Stream<List<Review>> _reviews = _fs.streamAllReviews();
  late final Stream<List<Product>> _products = _fs.streamProducts();
  String _filter = 'All'; // All | Unreplied | 1–2 ★

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: monoAppBar(context, 'Ratings & Reviews'),
      body: StreamBuilder<List<Product>>(
        stream: _products,
        builder: (context, pSnap) {
          final names = {
            for (final p in pSnap.data ?? <Product>[]) p.id: p.name,
          };
          return StreamBuilder<List<Review>>(
            stream: _reviews,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      friendlyError(snap.error!),
                      textAlign: TextAlign.center,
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
              final all = snap.data!;
              final reviews = all.where((r) {
                return switch (_filter) {
                  'Unreplied' => !r.hasReply,
                  'Low (1–2 ★)' => r.rating <= 2,
                  _ => true,
                };
              }).toList();
              return Column(
                children: [
                  SizedBox(
                    height: 56,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      children: ['All', 'Unreplied', 'Low (1–2 ★)'].map((f) {
                        final selected = f == _filter;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              f,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? AppColors.white
                                    : AppColors.black,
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
                    child: reviews.isEmpty
                        ? Center(
                            child: Text(
                              'No reviews',
                              style: GoogleFonts.inter(
                                color: AppColors.charcoal,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: reviews.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (_, i) => AdminReviewTile(
                              review: reviews[i],
                              productName: names[reviews[i].productId],
                            ),
                          ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// A review card with Reply / Edit reply and Delete actions.
class AdminReviewTile extends StatelessWidget {
  final Review review;
  final String? productName;

  const AdminReviewTile({super.key, required this.review, this.productName});

  Future<void> _reply(BuildContext context) async {
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _ReplySheet(review: review),
    );
    if (text == null) return;
    try {
      await FirestoreService.instance.replyToReview(
        productId: review.productId,
        reviewId: review.id,
        reply: text,
      );
      if (context.mounted) {
        showMonoSnack(
          context,
          text.trim().isEmpty ? 'Reply removed.' : 'Reply posted.',
        );
      }
    } catch (e) {
      if (context.mounted) showErrorSnack(context, e);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        title: Text(
          'Delete this review?',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'The ${review.rating}★ review by ${review.userName} will be removed and the '
          'product rating recalculated.',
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
      await FirestoreService.instance.deleteReview(
        productId: review.productId,
        reviewId: review.id,
      );
      if (context.mounted) showMonoSnack(context, 'Review deleted.');
    } catch (e) {
      if (context.mounted) showErrorSnack(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MonoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (productName != null) ...[
            Text(
              productName!.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
                color: AppColors.charcoal,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  review.userName,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                formatDate(review.createdAt),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColors.lightGray,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          StarRatingDisplay(rating: review.rating.toDouble(), size: 13),
          const SizedBox(height: 8),
          Text(
            review.comment,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.charcoal,
              height: 1.5,
            ),
          ),
          if (review.hasReply) ...[
            const SizedBox(height: 10),
            StoreReplyBox(reply: review.adminReply!, at: review.adminRepliedAt),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _reply(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  icon: const Icon(Icons.reply, size: 16),
                  label: Text(
                    review.hasReply ? 'Edit Reply' : 'Reply',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _delete(context),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: Text(
                    'Delete',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.white,
                    ),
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

/// The store owner's reply, shown under a review (product page + admin).
class StoreReplyBox extends StatelessWidget {
  final String reply;
  final DateTime? at;

  const StoreReplyBox({super.key, required this.reply, this.at});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppColors.offWhite,
        border: Border(left: BorderSide(color: AppColors.black, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MELGARDOSTYLE REPLY${at == null ? '' : ' · ${formatDate(at!)}'}',
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            reply,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.charcoal,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplySheet extends StatefulWidget {
  final Review review;

  const _ReplySheet({required this.review});

  @override
  State<_ReplySheet> createState() => _ReplySheetState();
}

class _ReplySheetState extends State<_ReplySheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.review.adminReply ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionLabel('Reply as MelgardoStyle'),
              const SizedBox(height: 8),
              Text(
                '"${review.comment}"',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.charcoal,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                maxLines: 4,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Thank the customer or address their concern…',
                ),
              ),
              const SizedBox(height: 12),
              PrimaryButton(
                label: 'Post Reply',
                onPressed: () => Navigator.pop(context, _controller.text),
              ),
              if (review.hasReply) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(context, ''),
                  child: Text(
                    'Remove reply',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      color: AppColors.charcoal,
                    ),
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
