// lib/screens/admin/admin_analytics_screen.dart
//
// Admin sales analytics with Daily / Monthly / Yearly views: revenue and
// orders per period, a table of the same numbers, top products and payment
// methods. Revenue excludes cancelled, rejected and refunded orders.

import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/order.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_exception.dart';
import '../../utils/ui_helpers.dart';
import 'admin_orders_screen.dart';

enum AnalyticsRange { daily, monthly, yearly }

extension on AnalyticsRange {
  String get label => switch (this) {
    AnalyticsRange.daily => 'Daily',
    AnalyticsRange.monthly => 'Monthly',
    AnalyticsRange.yearly => 'Yearly',
  };

  /// How many buckets the chart shows.
  int get buckets => switch (this) {
    AnalyticsRange.daily => 14,
    AnalyticsRange.monthly => 12,
    AnalyticsRange.yearly => 5,
  };

  String get currentLabel => switch (this) {
    AnalyticsRange.daily => 'Today',
    AnalyticsRange.monthly => 'This Month',
    AnalyticsRange.yearly => 'This Year',
  };

  String get previousLabel => switch (this) {
    AnalyticsRange.daily => 'yesterday',
    AnalyticsRange.monthly => 'last month',
    AnalyticsRange.yearly => 'last year',
  };

  /// Start of the bucket that contains [d].
  DateTime startOf(DateTime d) => switch (this) {
    AnalyticsRange.daily => DateTime(d.year, d.month, d.day),
    AnalyticsRange.monthly => DateTime(d.year, d.month),
    AnalyticsRange.yearly => DateTime(d.year),
  };

  /// Start of the bucket [n] steps before the one starting at [start].
  DateTime back(DateTime start, int n) => switch (this) {
    AnalyticsRange.daily => DateTime(start.year, start.month, start.day - n),
    AnalyticsRange.monthly => DateTime(start.year, start.month - n),
    AnalyticsRange.yearly => DateTime(start.year - n),
  };

  String axisLabel(DateTime d) => switch (this) {
    AnalyticsRange.daily => '${d.day}',
    AnalyticsRange.monthly => DateFormat('MMM').format(d).substring(0, 1),
    AnalyticsRange.yearly => '${d.year}',
  };

  String fullLabel(DateTime d) => switch (this) {
    AnalyticsRange.daily => DateFormat('EEE, MMM d, yyyy').format(d),
    AnalyticsRange.monthly => DateFormat('MMMM yyyy').format(d),
    AnalyticsRange.yearly => '${d.year}',
  };
}

class _Bucket {
  final DateTime start;
  int orders = 0;
  double revenue = 0;
  int units = 0;
  _Bucket(this.start);
}

class AdminAnalyticsScreen extends StatefulWidget {
  final AnalyticsRange initialRange;

  const AdminAnalyticsScreen({
    super.key,
    this.initialRange = AnalyticsRange.monthly,
  });

  @override
  State<AdminAnalyticsScreen> createState() => _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends State<AdminAnalyticsScreen> {
  late final Stream<List<OrderModel>> _orders = FirestoreService.instance
      .streamAllOrders();
  late AnalyticsRange _range = widget.initialRange;

  /// Buckets oldest → newest, ending with the current period.
  List<_Bucket> _bucketize(List<OrderModel> orders) {
    final current = _range.startOf(DateTime.now());
    final buckets = [
      for (var i = _range.buckets - 1; i >= 0; i--)
        _Bucket(_range.back(current, i)),
    ];
    final index = {for (final b in buckets) b.start: b};
    for (final o in orders) {
      final b = index[_range.startOf(o.createdAt)];
      if (b == null || !o.countsAsRevenue) continue;
      b.orders++;
      b.revenue += o.total;
      b.units += o.itemCount;
    }
    return buckets;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: monoAppBar(context, 'Sales Analytics'),
      body: StreamBuilder<List<OrderModel>>(
        stream: _orders,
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
          final buckets = _bucketize(all);
          final now = buckets.last;
          final prev = buckets[buckets.length - 2];
          final periodStart = now.start;
          final inPeriod = all
              .where(
                (o) =>
                    o.countsAsRevenue &&
                    _range.startOf(o.createdAt) == periodStart,
              )
              .toList();
          final rangeTotal = buckets.fold<double>(0, (s, b) => s + b.revenue);
          final rangeOrders = buckets.fold<int>(0, (s, b) => s + b.orders);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            children: [
              SegmentedButton<AnalyticsRange>(
                segments: [
                  for (final r in AnalyticsRange.values)
                    ButtonSegment(value: r, label: Text(r.label)),
                ],
                selected: {_range},
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppColors.black,
                  selectedForegroundColor: AppColors.white,
                  foregroundColor: AppColors.black,
                  side: const BorderSide(color: AppColors.black),
                ),
                onSelectionChanged: (s) => setState(() => _range = s.first),
              ),
              const SizedBox(height: 18),
              SectionLabel(
                '${_range.currentLabel} · ${_range.fullLabel(periodStart)}',
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, c) {
                  final w = (c.maxWidth - 12) / 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _StatTile(
                        width: w,
                        label: 'Revenue',
                        value: formatPeso(now.revenue),
                        caption: _delta(now.revenue, prev.revenue),
                      ),
                      _StatTile(
                        width: w,
                        label: 'Orders',
                        value: '${now.orders}',
                        caption: _delta(
                          now.orders.toDouble(),
                          prev.orders.toDouble(),
                        ),
                      ),
                      _StatTile(
                        width: w,
                        label: 'Avg Order Value',
                        value: formatPeso(
                          now.orders == 0 ? 0 : now.revenue / now.orders,
                        ),
                      ),
                      _StatTile(
                        width: w,
                        label: 'Items Sold',
                        value: '${now.units}',
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 26),
              SectionLabel('Revenue · last ${_range.buckets} ${_unit()}'),
              const SizedBox(height: 4),
              Text(
                '${formatPeso(rangeTotal)} total',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.charcoal,
                ),
              ),
              const SizedBox(height: 12),
              _BarChart(
                values: [for (final b in buckets) b.revenue],
                labels: [for (final b in buckets) _range.axisLabel(b.start)],
                tooltips: [
                  for (final b in buckets)
                    '${_range.fullLabel(b.start)}\n${formatPeso(b.revenue)}',
                ],
                format: (v) => formatPeso(v),
              ),
              const SizedBox(height: 26),
              SectionLabel('Orders · last ${_range.buckets} ${_unit()}'),
              const SizedBox(height: 4),
              Text(
                '$rangeOrders orders total',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.charcoal,
                ),
              ),
              const SizedBox(height: 12),
              _BarChart(
                values: [for (final b in buckets) b.orders.toDouble()],
                labels: [for (final b in buckets) _range.axisLabel(b.start)],
                tooltips: [
                  for (final b in buckets)
                    '${_range.fullLabel(b.start)}\n${b.orders} orders',
                ],
                format: (v) => v.toStringAsFixed(0),
              ),
              const SizedBox(height: 26),
              const SectionLabel('Breakdown'),
              const SizedBox(height: 8),
              _BucketTable(range: _range, buckets: buckets.reversed.toList()),
              const SizedBox(height: 26),
              SectionLabel('Top Products · ${_range.currentLabel}'),
              const SizedBox(height: 8),
              _TopProducts(orders: inPeriod),
              const SizedBox(height: 26),
              SectionLabel('Payment Methods · ${_range.currentLabel}'),
              const SizedBox(height: 8),
              _PaymentSplit(orders: inPeriod),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AdminOrdersScreen()),
                ),
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('View All Orders'),
              ),
            ],
          );
        },
      ),
    );
  }

  String _unit() => switch (_range) {
    AnalyticsRange.daily => 'days',
    AnalyticsRange.monthly => 'months',
    AnalyticsRange.yearly => 'years',
  };

  String? _delta(double now, double prev) {
    if (prev == 0) return now == 0 ? null : 'New vs ${_range.previousLabel}';
    final pct = (now - prev) / prev * 100;
    final sign = pct >= 0 ? '+' : '';
    return '$sign${pct.toStringAsFixed(0)}% vs ${_range.previousLabel}';
  }
}

class _StatTile extends StatelessWidget {
  final double width;
  final String label;
  final String value;
  final String? caption;

  const _StatTile({
    required this.width,
    required this.label,
    required this.value,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.offWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.black,
              ),
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(
              caption!,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 10, color: AppColors.charcoal),
            ),
          ],
        ],
      ),
    );
  }
}

/// Single-series bar chart: thin bars with rounded tops on a light baseline.
/// Tap or long-press a bar to see its exact value.
class _BarChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final List<String> tooltips;
  final String Function(double) format;

  const _BarChart({
    required this.values,
    required this.labels,
    required this.tooltips,
    required this.format,
  });

  @override
  Widget build(BuildContext context) {
    final max = values.fold<double>(0, (m, v) => v > m ? v : m);
    const plotHeight = 140.0;
    final labelStyle = GoogleFonts.inter(
      fontSize: 9,
      color: AppColors.charcoal,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          max == 0 ? 'No sales in this range yet' : 'Peak ${format(max)}',
          style: labelStyle,
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: plotHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Tooltip(
                    message: tooltips[i],
                    triggerMode: TooltipTriggerMode.tap,
                    child: Container(
                      // Hit target is the full column, not just the bar.
                      color: Colors.transparent,
                      alignment: Alignment.bottomCenter,
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Container(
                        height: max == 0
                            ? 2
                            : (values[i] / max * plotHeight).clamp(
                                values[i] > 0 ? 3.0 : 2.0,
                                plotHeight,
                              ),
                        constraints: const BoxConstraints(maxWidth: 22),
                        decoration: BoxDecoration(
                          color: values[i] > 0
                              ? (i == values.length - 1
                                    ? AppColors.black
                                    : AppColors.charcoal)
                              : AppColors.borderGray,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(height: 1, color: AppColors.borderGray),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Text(
                  // Thin out daily labels so they never collide.
                  labels.length > 12 && i.isOdd && i != labels.length - 1
                      ? ''
                      : labels[i],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: labelStyle,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _BucketTable extends StatelessWidget {
  final AnalyticsRange range;
  final List<_Bucket> buckets;

  const _BucketTable({required this.range, required this.buckets});

  @override
  Widget build(BuildContext context) {
    final head = GoogleFonts.inter(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      color: AppColors.charcoal,
    );
    final cell = GoogleFonts.inter(fontSize: 12, color: AppColors.black);
    Widget row(String a, String b, String c, TextStyle style) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(flex: 5, child: Text(a, style: style)),
          Expanded(
            flex: 2,
            child: Text(b, textAlign: TextAlign.right, style: style),
          ),
          Expanded(
            flex: 4,
            child: Text(c, textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
    return MonoCard(
      child: Column(
        children: [
          row('PERIOD', 'ORDERS', 'REVENUE', head),
          const Divider(height: 8),
          for (final b in buckets)
            row(
              range.fullLabel(b.start),
              '${b.orders}',
              formatPeso(b.revenue),
              cell,
            ),
        ],
      ),
    );
  }
}

class _TopProducts extends StatelessWidget {
  final List<OrderModel> orders;

  const _TopProducts({required this.orders});

  @override
  Widget build(BuildContext context) {
    final units = <String, int>{};
    final sales = <String, double>{};
    for (final o in orders) {
      for (final i in o.items) {
        units[i.name] = (units[i.name] ?? 0) + i.quantity;
        sales[i.name] = (sales[i.name] ?? 0) + i.lineTotal;
      }
    }
    if (units.isEmpty) return const _Empty('No products sold in this period.');
    final top = units.keys.toList()
      ..sort((a, b) => units[b]!.compareTo(units[a]!));
    return MonoCard(
      child: Column(
        children: [
          for (final name in top.take(5))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(fontSize: 12),
                    ),
                  ),
                  Text(
                    '${units[name]} sold · ${formatPeso(sales[name]!)}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PaymentSplit extends StatelessWidget {
  final List<OrderModel> orders;

  const _PaymentSplit({required this.orders});

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) return const _Empty('No paid orders in this period.');
    final count = <String, int>{};
    for (final o in orders) {
      count[o.paymentMethod] = (count[o.paymentMethod] ?? 0) + 1;
    }
    return MonoCard(
      child: Column(
        children: [
          for (final e in count.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(e.key, style: GoogleFonts.inter(fontSize: 12)),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: e.value / orders.length,
                        minHeight: 8,
                        color: AppColors.black,
                        backgroundColor: AppColors.offWhite,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${e.value}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: GoogleFonts.inter(fontSize: 12, color: AppColors.charcoal),
  );
}
