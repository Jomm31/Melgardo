// lib/screens/admin/admin_dashboard_screen.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../models/order.dart';
import '../../models/product.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_exception.dart';
import '../../utils/ui_helpers.dart';
import 'admin_analytics_screen.dart';
import 'admin_orders_screen.dart';
import 'admin_payment_settings_screen.dart';
import 'admin_products_screen.dart';
import 'admin_reviews_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _fs = FirestoreService.instance;
  late final Stream<List<Product>> _products = _fs.streamProducts();
  late final Stream<List<OrderModel>> _orders = _fs.streamAllOrders();
  bool _seeding = false;

  Future<void> _seed() async {
    setState(() => _seeding = true);
    try {
      final seeded = await _fs.seedInitialProductsIfEmpty();
      if (mounted) {
        showMonoSnack(
          context,
          seeded
              ? 'Melgardo catalog + sample reviews seeded.'
              : 'Catalog already has products.',
        );
      }
    } catch (e) {
      if (mounted) showErrorSnack(context, e);
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final allowed = auth.isAdmin;

    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: monoAppBar(
        context,
        'Admin Dashboard',
        showBack: Navigator.canPop(context),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              Navigator.popUntil(context, (r) => r.isFirst);
              await context.read<AuthService>().signOut();
            },
          ),
        ],
      ),
      body: !allowed
          ? const _NotAdmin()
          : StreamBuilder<List<Product>>(
              stream: _products,
              builder: (context, pSnap) => StreamBuilder<List<OrderModel>>(
                stream: _orders,
                builder: (context, oSnap) {
                  final products = pSnap.data ?? const <Product>[];
                  final orders = oSnap.data ?? const <OrderModel>[];
                  final active = orders
                      .where((o) => o.countsAsRevenue)
                      .toList();
                  final revenue = active.fold<double>(0, (s, o) => s + o.total);
                  final toVerify = orders
                      .where(
                        (o) =>
                            o.isGcash &&
                            o.paymentStatus ==
                                PaymentStatus.pendingVerification,
                      )
                      .length;
                  void open(Widget screen) => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => screen),
                  );
                  final lowStock = products.where((p) => p.isLowStock).toList();
                  final totalReviews = products.fold<int>(
                    0,
                    (s, p) => s + p.reviewCount,
                  );
                  final avgRating = totalReviews == 0
                      ? 0.0
                      : products.fold<double>(
                              0,
                              (s, p) => s + p.rating * p.reviewCount,
                            ) /
                            totalReviews;
                  final pending = orders
                      .where((o) => o.status == OrderStatus.pending)
                      .length;

                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (oSnap.hasError)
                        _ErrorNote(
                          'Orders: ${friendlyError(oSnap.error!)} '
                          'Check that firestore.rules from the README is published.',
                        ),
                      Text(
                        'Store Overview',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.black,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'MelgardoStyle · Davao City',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 18),
                      LayoutBuilder(
                        builder: (context, c) {
                          final columns = c.maxWidth > 600 ? 3 : 2;
                          final w = (c.maxWidth - 12 * (columns - 1)) / columns;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: [
                              _Kpi(
                                width: c.maxWidth,
                                label: 'Total Revenue',
                                value: formatPeso(revenue),
                                icon: Icons.payments_outlined,
                                dark: true,
                                caption:
                                    'Tap for daily, monthly & yearly sales',
                                onTap: () => open(const AdminAnalyticsScreen()),
                              ),
                              _Kpi(
                                width: w,
                                label: 'Total Orders',
                                value: '${orders.length}',
                                icon: Icons.receipt_long_outlined,
                                caption: '$pending pending',
                                onTap: () => open(const AdminOrdersScreen()),
                              ),
                              _Kpi(
                                width: w,
                                label: 'Low Stock Alerts',
                                value: '${lowStock.length}',
                                icon: Icons.warning_amber_outlined,
                                caption: '≤ 5 units',
                                onTap: () => open(
                                  const AdminProductsScreen(lowStockOnly: true),
                                ),
                              ),
                              _Kpi(
                                width: w,
                                label: 'Total Products',
                                value: '${products.length}',
                                icon: Icons.checkroom_outlined,
                                caption:
                                    '${products.where((p) => p.isSoldOut).length} sold out',
                                onTap: () => open(const AdminProductsScreen()),
                              ),
                              _Kpi(
                                width: w,
                                label: 'Avg Store Rating',
                                value: '★ ${avgRating.toStringAsFixed(1)}',
                                icon: Icons.star_outline,
                                caption: '$totalReviews ratings',
                                onTap: () => open(const AdminReviewsScreen()),
                              ),
                            ],
                          );
                        },
                      ),
                      if (toVerify > 0) ...[
                        const SizedBox(height: 16),
                        _NavTile(
                          icon: Icons.fact_check_outlined,
                          title:
                              '$toVerify GCash payment${toVerify == 1 ? '' : 's'} to verify',
                          subtitle: 'Check the uploaded receipts',
                          onTap: () => open(
                            const AdminOrdersScreen(
                              initialFilter: AdminOrdersScreen.toVerify,
                            ),
                          ),
                        ),
                      ],
                      if (lowStock.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        const SectionLabel('Low Stock'),
                        const SizedBox(height: 8),
                        ...lowStock.map(
                          (p) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                const Icon(Icons.circle, size: 6),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    p.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(fontSize: 13),
                                  ),
                                ),
                                Text(
                                  '${p.stock} left',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      const SectionLabel('Manage'),
                      const SizedBox(height: 10),
                      _NavTile(
                        icon: Icons.insights_outlined,
                        title: 'Sales Analytics',
                        subtitle:
                            'Daily, monthly and yearly revenue and orders',
                        onTap: () => open(const AdminAnalyticsScreen()),
                      ),
                      const SizedBox(height: 10),
                      _NavTile(
                        icon: Icons.inventory_2_outlined,
                        title: 'Products & Stock',
                        subtitle:
                            'Catalog, quick stock updates, reviews, add / edit',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AdminProductsScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _NavTile(
                        icon: Icons.local_shipping_outlined,
                        title: 'Customer Orders',
                        subtitle: 'J&T Express PH waybills and order status',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AdminOrdersScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _NavTile(
                        icon: Icons.star_outline,
                        title: 'Ratings & Reviews',
                        subtitle: 'See every rating, reply to customers, delete reviews',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AdminReviewsScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _NavTile(
                        icon: Icons.qr_code_2,
                        title: 'GCash Payment Details',
                        subtitle: 'GCash number, account name and QR code',
                        onTap: () => open(const AdminPaymentSettingsScreen()),
                      ),
                      if (_fs.isLive && products.isEmpty && pSnap.hasData) ...[
                        const SizedBox(height: 20),
                        PrimaryButton(
                          label: 'Seed Melgardo Catalog',
                          loading: _seeding,
                          onPressed: _seed,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final double width;
  final String label;
  final String value;
  final IconData icon;
  final String? caption;
  final bool dark;
  final VoidCallback? onTap;

  const _Kpi({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    this.caption,
    this.dark = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = dark ? AppColors.white : AppColors.black;
    final sub = dark ? AppColors.lightGray : AppColors.charcoal;
    final card = Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? AppColors.black : AppColors.offWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: dark ? AppColors.black : AppColors.borderGray,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: sub),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: sub,
                  ),
                ),
              ),
              if (onTap != null) const SizedBox(width: 14),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: dark ? 28 : 22,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(caption!, style: GoogleFonts.inter(fontSize: 11, color: sub)),
          ],
        ],
      ),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            children: [
              card,
              Positioned(
                right: 10,
                top: 12,
                child: Icon(Icons.chevron_right, size: 16, color: sub),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: MonoCard(
        child: Row(
          children: [
            Icon(icon, color: AppColors.black),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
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
            const Icon(Icons.chevron_right, color: AppColors.charcoal),
          ],
        ),
      ),
    );
  }
}

class _ErrorNote extends StatelessWidget {
  final String text;

  const _ErrorNote(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.offWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.borderGray),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 16, color: AppColors.charcoal),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppColors.charcoal,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotAdmin extends StatelessWidget {
  const _NotAdmin();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Admin access only.\nAsk the store owner to set your role to "admin".',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 14,
            color: AppColors.charcoal,
            height: 1.6,
          ),
        ),
      ),
    );
  }
}
