// Smoke tests that run fully offline in Demo Mode (no Firebase).
//
// They walk the main customer + admin flows on a small 360×740 phone and fail
// on any RenderFlex overflow or other framework error.

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melgardo/main.dart';
import 'package:melgardo/models/shipping_address.dart';
import 'package:melgardo/providers/cart_provider.dart';
import 'package:melgardo/services/auth_service.dart';
import 'package:melgardo/services/courier_service.dart';
import 'package:melgardo/services/firestore_service.dart';
import 'package:provider/provider.dart';

Widget _app() => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => AuthService()),
    ChangeNotifierProxyProvider<AuthService, CartProvider>(
      create: (_) => CartProvider(),
      update: (_, auth, cart) => cart!..attachUser(auth.uid),
    ),
  ],
  child: const MelgardoApp(),
);

void main() {
  setUpAll(() {
    // Fonts cannot be downloaded in tests; fall back to the default font.
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  /// Ignore only google_fonts "font not found" errors; anything else
  /// (including overflow) still fails the test.
  void guardErrors() {
    final original = FlutterError.onError!;
    FlutterError.onError = (details) {
      final text = details.exceptionAsString();
      if (text.contains('GoogleFonts') || text.contains('google_fonts')) return;
      original(details);
    };
    addTearDown(() => FlutterError.onError = original);
  }

  Future<void> signOutCustomer(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
  }

  Future<void> signOutAdmin(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Sign Out'));
    await tester.pumpAndSettle();
  }

  Future<void> pumpPhone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    guardErrors();
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
  }

  Future<void> signIn(
    WidgetTester tester,
    String email, {
    String password = 'secret123',
  }) async {
    await tester.enterText(find.byType(TextFormField).at(0), email);
    await tester.enterText(find.byType(TextFormField).at(1), password);
    await tester.ensureVisible(find.text('LOG IN').first);
    await tester.tap(find.widgetWithText(ElevatedButton, 'LOG IN'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  testWidgets('login → home banner → product reviews → cart → orders tab', (
    tester,
  ) async {
    await pumpPhone(tester);
    expect(find.text('M E L G A R D O'), findsOneWidget);

    await signIn(tester, 'juan@melgardo.ph');
    expect(find.text('DAVAO\nCULTURAL\nHERITAGE'), findsOneWidget);
    expect(find.text('Celestial Black Cultural Pack'), findsWidgets);

    await tester.tap(find.text('Celestial Black Cultural Pack').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Write a Review'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('CUSTOMER RATINGS & REVIEWS'), findsOneWidget);
    expect(find.text('Andrea M.'), findsOneWidget);

    // Write a review through the modal.
    await tester.tap(find.text('Write a Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.star_border).last); // 5 stars
    await tester.pump();
    await tester.enterText(
      find.byType(TextField).last,
      'Gorgeous weave and fit.',
    );
    await tester.tap(find.text('SUBMIT FEEDBACK'));
    await tester.pumpAndSettle();
    expect(find.text('Gorgeous weave and fit.'), findsOneWidget);

    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsWidgets);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('No orders yet'), findsOneWidget);
    await tester.tap(find.text('Cart'));
    await tester.pumpAndSettle();
    expect(find.text('PROCEED TO PAYMENT'), findsOneWidget);
  });

  testWidgets(
    'checkout with LBC + COD → receipt → admin delivers → rate & review',
    (tester) async {
      await pumpPhone(tester);
      await signIn(tester, 'juan@melgardo.ph');
      // Customers have no route to the admin area.
      expect(find.byTooltip('Admin Panel'), findsNothing);

      // Buy Now from the product page.
      await tester.tap(find.text('Mindanao Royal Blue Necktie Set').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buy Now'));
      await tester.pumpAndSettle();
      expect(find.text('CHECKOUT'), findsOneWidget);

      // PSGC is unreachable in tests, so the manual address fallback shows.
      expect(
        find.text('Address list unavailable. Type your address below.'),
        findsOneWidget,
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Juan Dela Cruz');
      await tester.enterText(fields.at(1), '09171234567');
      await tester.enterText(fields.at(2), 'Central Visayas (Region VII)');
      await tester.enterText(fields.at(3), 'Cebu');
      await tester.enterText(fields.at(4), 'Cebu City');
      await tester.enterText(fields.at(5), 'Lahug');
      await tester.enterText(fields.at(6), '12 Gorordo Ave');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      final lbc = find.text('LBC Express (Door-to-Door)');
      await tester.scrollUntilVisible(
        lbc,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('₱165.00'), findsOneWidget); // LBC Visayas
      await tester.tap(lbc);
      await tester.pumpAndSettle();

      final confirm = find.text('CONFIRM & PLACE ORDER');
      await tester.scrollUntilVisible(
        confirm,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(confirm);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('Thank you for your order'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^\d{8}$')), findsOneWidget);

      // Admin (hardcoded admin / admin login) marks it delivered.
      await tester.scrollUntilVisible(
        find.text('CONTINUE SHOPPING'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('CONTINUE SHOPPING'));
      await tester.pumpAndSettle();
      await signOutCustomer(tester);
      await signIn(tester, 'admin', password: 'admin');
      expect(find.text('ADMIN DASHBOARD'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Customer Orders'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Customer Orders'));
      await tester.pumpAndSettle();
      for (final s in ['Confirmed', 'Shipped', 'Delivered']) {
        await tester.tap(find.text('Mark as $s'));
        await tester.pumpAndSettle();
      }
      expect(find.text('DELIVERED'), findsWidgets);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
      await tester.pumpAndSettle();
      await signOutAdmin(tester);
      await signIn(tester, 'juan@melgardo.ph');

      // Customer side: Orders tab → Rate & Review.
      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Track Parcel'));
      await tester.pumpAndSettle();
      expect(find.text('Rider Assigned for Davao Pickup'), findsOneWidget);
      await tester.tapAt(const Offset(180, 20)); // dismiss sheet
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rate & Review'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.star_border).at(3)); // 4 stars
      await tester.pump();
      await tester.enterText(
        find.byType(TextField).last,
        'Fast LBC delivery to Cebu.',
      );
      await tester.tap(find.text('SUBMIT FEEDBACK'));
      await tester.pumpAndSettle();
      expect(find.text('Reviewed'), findsOneWidget);
    },
  );

  testWidgets('admin login → KPIs → reply to and delete a rating', (
    tester,
  ) async {
    await pumpPhone(tester);
    await signIn(tester, 'admin', password: 'admin');
    expect(find.text('TOTAL REVENUE'), findsOneWidget);
    expect(find.text('AVG STORE RATING'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Ratings & Reviews'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Ratings & Reviews'));
    await tester.pumpAndSettle();
    expect(find.text('Reply'), findsWidgets);

    // Reply to the first review.
    await tester.tap(find.text('Reply').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Salamat po!');
    await tester.tap(find.text('POST REPLY'));
    await tester.pumpAndSettle();
    expect(find.text('Salamat po!'), findsOneWidget);

    // Delete it and check the product's rating count drops.
    final before = (await FirestoreService.instance
        .streamProduct('mel-002')
        .first)!;
    final target =
        (await FirestoreService.instance.streamProductReviews('mel-002').first)
            .first;
    await tester.runAsync(
      () => FirestoreService.instance.deleteReview(
        productId: 'mel-002',
        reviewId: target.id,
      ),
    );
    final after = (await FirestoreService.instance
        .streamProduct('mel-002')
        .first)!;
    expect(after.reviewCount, before.reviewCount - 1);

    await tester.tap(find.text('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Salamat po!'), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Products & Stock'));
    await tester.pumpAndSettle();
    expect(find.text('Add Product'), findsOneWidget);

    // Photo manager: set the 2nd photo as cover, delete one, save.
    final before2 = (await FirestoreService.instance
        .streamProduct('mel-002')
        .first)!;
    await tester.tap(find.byType(PopupMenuButton<String>).at(1)); // mel-002
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('PHOTOS (${before2.allImages.length})'), findsOneWidget);
    await tester.tap(find.byTooltip('Set as cover').at(1)); // 2nd photo
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete photo').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Remove'));
    await tester.pumpAndSettle();
    expect(
      find.text('PHOTOS (${before2.allImages.length - 1})'),
      findsOneWidget,
    );
    await tester.dragFrom(const Offset(180, 600), const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SAVE CHANGES'));
    await tester.pumpAndSettle();
    final after2 = (await FirestoreService.instance
        .streamProduct('mel-002')
        .first)!;
    expect(after2.imageUrl, before2.allImages[1]);
    expect(after2.allImages.length, before2.allImages.length - 1);
  });

  test('courier zones and rates from Davao City', () async {
    final c = CourierService();
    expect(
      CourierService.zoneFor(
        destinationRegion: 'Davao Region (Region XI)',
        destinationCity: 'City of Davao',
      ),
      ShippingZone.davaoCity,
    );
    expect(
      CourierService.zoneFor(
        destinationRegion: 'Davao Region (Region XI)',
        destinationCity: 'City of Tagum',
      ),
      ShippingZone.mindanao,
    );
    expect(
      CourierService.zoneFor(
        destinationRegion: 'Central Visayas (Region VII)',
        destinationCity: 'Cebu City',
      ),
      ShippingZone.visayas,
    );
    expect(
      CourierService.zoneFor(
        destinationRegion: 'National Capital Region (NCR)',
        destinationCity: 'Quezon City',
        islandGroup: 'luzon',
      ),
      ShippingZone.luzon,
    );
    final q = await c.calculateShippingRate(
      courier: Courier.jnt,
      destinationRegion: 'NCR',
      destinationCity: 'Makati',
    );
    expect(q.fee, 165);
    expect(q.fee, inInclusiveRange(150, 180));
    final s = await c.createShipmentOrder(
      courier: Courier.jnt,
      orderReference: 'T1',
      recipient: const ShippingAddress(
        recipientName: 'Test',
        phone: '09170000000',
      ),
      itemCount: 1,
      declaredValue: 100,
    );
    expect(s.waybillNumber, matches(RegExp(r'^JNT-PH-\d{8}$')));
    expect(s.status, 'Pickup Scheduled');
    final track = await c.trackShipment(
      s.waybillNumber,
      Courier.jnt,
      orderStatus: 'Delivered',
    );
    expect(track.map((t) => t.title).toList(), [
      'Order Placed',
      'Rider Assigned for Davao Pickup',
      'In Transit',
      'Out for Delivery',
      'Delivered',
    ]);
  });

  test('rating rounds to one decimal', () {
    expect(FirestoreService.roundRating((4.9 * 312 + 1) / 313), 4.9);
    expect(FirestoreService.roundRating(4.25), 4.3);
  });
}
