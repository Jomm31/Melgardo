// lib/widgets/star_rating.dart

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Read-only black stars with half-star support.
class StarRatingDisplay extends StatelessWidget {
  final double rating;
  final double size;

  const StarRatingDisplay({super.key, required this.rating, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final IconData icon;
        if (rating >= i + 1) {
          icon = Icons.star;
        } else if (rating > i && rating - i >= 0.25) {
          icon = Icons.star_half;
        } else {
          icon = Icons.star_border;
        }
        return Icon(icon, size: size, color: AppColors.black);
      }),
    );
  }
}

/// Interactive 1–5 star tap selector.
class StarSelector extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final double size;

  const StarSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 36,
  });

  static const labels = ['', 'Poor', 'Fair', 'Good', 'Very Good', 'Excellent'];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (i) {
        final selected = i < value;
        return Semantics(
          button: true,
          label: '${i + 1} star${i == 0 ? '' : 's'}',
          child: IconButton(
            onPressed: () => onChanged(i + 1),
            iconSize: size,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            constraints: const BoxConstraints(),
            icon: Icon(
              selected ? Icons.star : Icons.star_border,
              color: selected ? AppColors.black : AppColors.lightGray,
            ),
          ),
        );
      }),
    );
  }
}
