// lib/widgets/tracking_sheet.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/order.dart';
import '../services/courier_service.dart';
import '../theme/app_theme.dart';
import '../utils/ui_helpers.dart';

/// "Track Parcel" bottom sheet powered by [CourierService.trackShipment].
Future<void> showTrackingSheet(BuildContext context, OrderModel order) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, controller) =>
          _TrackingBody(order: order, controller: controller),
    ),
  );
}

class _TrackingBody extends StatelessWidget {
  final OrderModel order;
  final ScrollController controller;

  const _TrackingBody({required this.order, required this.controller});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TrackingCheckpoint>>(
      future: CourierService().trackShipment(
        order.waybillNumber,
        order.courier,
        placedAt: order.createdAt,
        orderStatus: order.status,
        destinationCity: order.address.cityName,
      ),
      builder: (context, snap) {
        return ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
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
            const SectionLabel('Track Parcel'),
            const SizedBox(height: 10),
            Row(
              children: [
                const MonoBadge(Courier.jnt),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    order.waybillNumber,
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.black,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${Courier.displayName(order.courier)} · Door-to-Door · ETA ${order.estimatedDelivery}',
              style: GoogleFonts.inter(fontSize: 12, color: AppColors.charcoal),
            ),
            const SizedBox(height: 20),
            const Divider(height: 1),
            const SizedBox(height: 20),
            if (snap.connectionState != ConnectionState.done)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.black,
                    strokeWidth: 2,
                  ),
                ),
              )
            else if (snap.hasError)
              Text(
                'Tracking is unavailable right now. Please try again later.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.charcoal,
                ),
              )
            else
              ...List.generate(snap.data!.length, (i) {
                final cp = snap.data![i];
                final isLast = i == snap.data!.length - 1;
                return _CheckpointTile(checkpoint: cp, isLast: isLast);
              }),
          ],
        );
      },
    );
  }
}

class _CheckpointTile extends StatelessWidget {
  final TrackingCheckpoint checkpoint;
  final bool isLast;

  const _CheckpointTile({required this.checkpoint, required this.isLast});

  @override
  Widget build(BuildContext context) {
    final done = checkpoint.completed;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? AppColors.black : AppColors.white,
                    border: Border.all(
                      color: done ? AppColors.black : AppColors.borderGray,
                      width: 2,
                    ),
                  ),
                  child: done
                      ? const Icon(Icons.check, size: 9, color: AppColors.white)
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: done ? AppColors.black : AppColors.borderGray,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    checkpoint.title,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: done ? AppColors.black : AppColors.lightGray,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    checkpoint.description,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      height: 1.4,
                      color: done ? AppColors.charcoal : AppColors.lightGray,
                    ),
                  ),
                  if (checkpoint.time != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      '${formatDateTime(checkpoint.time!)} · ${checkpoint.location}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: AppColors.lightGray,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
