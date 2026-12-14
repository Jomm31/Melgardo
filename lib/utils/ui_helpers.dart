// lib/utils/ui_helpers.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';
import 'app_exception.dart';

final NumberFormat _peso = NumberFormat('#,##0.00', 'en_US');

String formatPeso(num value) => '₱${_peso.format(value)}';

String formatDate(DateTime d) => DateFormat('MMM d, yyyy').format(d);

String formatDateTime(DateTime d) =>
    DateFormat('MMM d, yyyy · h:mm a').format(d);

/// Monochrome floating SnackBar. Errors get an outlined warning icon.
void showMonoSnack(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        backgroundColor: AppColors.black,
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: AppColors.white,
              size: 16,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        duration: Duration(seconds: isError ? 4 : 3),
      ),
    );
}

void showErrorSnack(BuildContext context, Object error) =>
    showMonoSnack(context, friendlyError(error), isError: true);

/// Small uppercase tracking label used across the editorial layout.
class SectionLabel extends StatelessWidget {
  final String text;
  final EdgeInsetsGeometry padding;

  const SectionLabel(this.text, {super.key, this.padding = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(
        text.toUpperCase(),
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: AppColors.charcoal,
          letterSpacing: 2.5,
        ),
      ),
    );
  }
}

/// Black-on-white bordered card used for sections.
class MonoCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;

  const MonoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color = AppColors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderGray, width: 1),
      ),
      child: child,
    );
  }
}

/// Small pill badge, e.g. courier `J&T` or order status.
class MonoBadge extends StatelessWidget {
  final String text;
  final bool filled;

  const MonoBadge(this.text, {super.key, this.filled = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? AppColors.black : AppColors.white,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(
          color: filled ? AppColors.black : AppColors.borderGray,
        ),
      ),
      child: Text(
        text.toUpperCase(),
        style: GoogleFonts.inter(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
          color: filled ? AppColors.white : AppColors.charcoal,
        ),
      ),
    );
  }
}

/// Standard back-arrow AppBar matching the existing screens.
PreferredSizeWidget monoAppBar(
  BuildContext context,
  String title, {
  List<Widget>? actions,
  bool showBack = true,
}) {
  return AppBar(
    backgroundColor: AppColors.white,
    surfaceTintColor: AppColors.white,
    automaticallyImplyLeading: false,
    leading: showBack
        ? IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, size: 18),
            onPressed: () => Navigator.maybePop(context),
          )
        : null,
    title: Text(title.toUpperCase()),
    actions: actions,
    bottom: const PreferredSize(
      preferredSize: Size.fromHeight(1),
      child: Divider(height: 1),
    ),
  );
}

/// A full-width black button with a spinner while [loading].
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: loading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.black,
        disabledBackgroundColor: AppColors.charcoal,
        minimumSize: const Size(double.infinity, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: loading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.white,
              ),
            )
          : Text(
              label.toUpperCase(),
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                color: AppColors.white,
              ),
            ),
    );
  }
}
