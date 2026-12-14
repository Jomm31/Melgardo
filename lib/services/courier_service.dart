// lib/services/courier_service.dart
//
// J&T Express PH logistics integration (Melgardo ships with J&T only).
//
// `useSandboxMock` (default true) returns realistic simulated quotes, waybills
// and tracking so the app works without corporate merchant credentials. The
// live branch is wired to the J&T JMS Open Platform signed requests and only
// needs the credentials and the base URL issued with your merchant account.
//
// Security note: before going live, move the live calls into a Cloud Function
// or backend so private keys never ship inside the app.

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/shipping_address.dart';

class Courier {
  Courier._();
  static const jnt = 'J&T';

  /// The only courier Melgardo uses.
  static const all = [jnt];

  /// Every shipment goes out with J&T Express PH.
  static String displayName(String code) => 'J&T Express PH';
}

enum ShippingZone { davaoCity, mindanao, visayas, luzon }

extension ShippingZoneLabel on ShippingZone {
  String get label => switch (this) {
    ShippingZone.davaoCity => 'Davao City (Local)',
    ShippingZone.mindanao => 'Mindanao',
    ShippingZone.visayas => 'Visayas',
    ShippingZone.luzon => 'Luzon / NCR',
  };
}

class ShippingQuote {
  final String courier;
  final ShippingZone zone;
  final double fee;
  final int minDays;
  final int maxDays;

  const ShippingQuote({
    required this.courier,
    required this.zone,
    required this.fee,
    required this.minDays,
    required this.maxDays,
  });

  String get courierName => Courier.displayName(courier);
  String get etaLabel => '$minDays–$maxDays days';

  String estimatedDateRange(DateTime from) {
    String fmt(DateTime d) => '${_months[d.month - 1]} ${d.day}';
    return '${fmt(from.add(Duration(days: minDays)))} – '
        '${fmt(from.add(Duration(days: maxDays)))}';
  }
}

class ShipmentResult {
  final String courier;
  final String waybillNumber;
  final String status;
  final DateTime pickupScheduledAt;

  const ShipmentResult({
    required this.courier,
    required this.waybillNumber,
    required this.status,
    required this.pickupScheduledAt,
  });
}

class TrackingCheckpoint {
  final String title;
  final String description;
  final String location;
  final DateTime? time;
  final bool completed;

  const TrackingCheckpoint({
    required this.title,
    required this.description,
    required this.location,
    required this.time,
    required this.completed,
  });
}

class CourierService {
  CourierService({
    this.useSandboxMock = AppConfig.courierUseSandboxMock,
    http.Client? client,
    Random? random,
  }) : _client = client ?? http.Client(),
       _random = random ?? Random();

  final bool useSandboxMock;
  final http.Client _client;
  final Random _random;

  // Live endpoints. Confirm the exact base URL with the documentation that
  // J&T sends together with your merchant credentials.
  static const String jntBaseUrl = 'https://openapi.jtexpress.ph';
  static const String jntCreateOrderPath =
      '/webopenplatformapi/api/order/addOrder';
  static const String jntTrackPath = '/webopenplatformapi/api/logistics/trace';

  // ───────────────────────────── Rates ─────────────────────────────

  static const Map<String, Map<ShippingZone, (double, int, int)>> _rateTable = {
    Courier.jnt: {
      ShippingZone.davaoCity: (85, 1, 2),
      ShippingZone.mindanao: (120, 2, 4),
      ShippingZone.visayas: (150, 3, 5),
      ShippingZone.luzon: (165, 4, 7),
    },
  };

  /// Works out the zone from Davao City origin using the PSGC island group
  /// when available, otherwise region keywords.
  static ShippingZone zoneFor({
    required String destinationRegion,
    required String destinationCity,
    String islandGroup = '',
  }) {
    final city = destinationCity.toLowerCase();
    final region = destinationRegion.toLowerCase();
    final isDavaoCity =
        city == 'davao city' ||
        city == 'city of davao' ||
        (city.contains('davao') &&
            city.contains('city') &&
            !city.contains('del'));
    if (isDavaoCity) return ShippingZone.davaoCity;

    switch (islandGroup.toLowerCase()) {
      case 'mindanao':
        return ShippingZone.mindanao;
      case 'visayas':
        return ShippingZone.visayas;
      case 'luzon':
        return ShippingZone.luzon;
    }

    final mindanao = RegExp(
      r'mindanao|davao|zamboanga|caraga|soccsksargen|bangsamoro|barmm|armm|'
      r'region (ix|x|xi|xii|xiii)\b',
    );
    final visayas = RegExp(r'visayas|negros|region (vi|vii|viii)\b|\bnir\b');
    if (mindanao.hasMatch(region)) return ShippingZone.mindanao;
    if (visayas.hasMatch(region)) return ShippingZone.visayas;
    return ShippingZone.luzon;
  }

  /// Shipping fee and ETA from Melgardo, Davao City.
  Future<ShippingQuote> calculateShippingRate({
    required String courier,
    required String destinationRegion,
    required String destinationCity,
    String islandGroup = '',
  }) async {
    final zone = zoneFor(
      destinationRegion: destinationRegion,
      destinationCity: destinationCity,
      islandGroup: islandGroup,
    );
    // Neither courier publishes a public rate endpoint for small merchants;
    // live rates come from your contract rate card, mirrored in _rateTable.
    if (useSandboxMock) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    final (fee, minDays, maxDays) =
        (_rateTable[courier] ?? _rateTable[Courier.jnt]!)[zone]!;
    return ShippingQuote(
      courier: courier,
      zone: zone,
      fee: fee,
      minDays: minDays,
      maxDays: maxDays,
    );
  }

  // ───────────────────────────── Shipment / pickup ─────────────────────────────

  /// Books the parcel and schedules door-to-door pickup from Melgardo, Davao
  /// City. Returns the waybill, e.g. `JNT-PH-88492014`.
  Future<ShipmentResult> createShipmentOrder({
    required String courier,
    required String orderReference,
    required ShippingAddress recipient,
    required int itemCount,
    required double declaredValue,
    double codAmount = 0,
  }) async {
    if (useSandboxMock) {
      await Future<void>.delayed(const Duration(milliseconds: 700));
      return ShipmentResult(
        courier: courier,
        waybillNumber: _mockWaybill(courier),
        status: 'Pickup Scheduled',
        pickupScheduledAt: _nextPickupSlot(),
      );
    }
    return _jntCreateShipment(
      orderReference,
      recipient,
      itemCount,
      declaredValue,
      codAmount,
    );
  }

  // ───────────────────────────── Tracking ─────────────────────────────

  /// Multi-step tracking checkpoints. In sandbox mode progress follows the
  /// order [orderStatus] set by the admin (or elapsed time when unknown).
  Future<List<TrackingCheckpoint>> trackShipment(
    String waybillNumber,
    String courier, {
    DateTime? placedAt,
    String? orderStatus,
    String destinationCity = '',
  }) async {
    if (!useSandboxMock) {
      return _jntTrack(waybillNumber);
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final start = placedAt ?? DateTime.now();
    final reached = switch (orderStatus) {
      'Pending' => 1,
      'Confirmed' => 2,
      'Shipped' => 3,
      'Delivered' => 5,
      'Cancelled' => 1,
      _ => (DateTime.now().difference(start).inHours ~/ 12 + 1).clamp(1, 5),
    };
    const hub = 'J&T Davao DC';
    final dest = destinationCity.isEmpty ? 'destination' : destinationCity;
    final steps = [
      (
        'Order Placed',
        'Melgardo received your order and is preparing the parcel.',
        'MelgardoStyle, Davao City',
        0,
      ),
      (
        'Rider Assigned for Davao Pickup',
        'A ${Courier.displayName(courier)} rider will collect the parcel from Melgardo.',
        hub,
        4,
      ),
      (
        'In Transit',
        'Parcel departed the sorting center and is on the way.',
        hub,
        24,
      ),
      ('Out for Delivery', 'Rider is delivering your parcel today.', dest, 48),
      ('Delivered', 'Parcel delivered and received.', dest, 56),
    ];
    return [
      for (var i = 0; i < steps.length; i++)
        TrackingCheckpoint(
          title: steps[i].$1,
          description: steps[i].$2,
          location: steps[i].$3,
          time: i < reached ? start.add(Duration(hours: steps[i].$4)) : null,
          completed: i < reached,
        ),
    ];
  }

  // ───────────────────────────── Helpers ─────────────────────────────

  String _mockWaybill(String courier) {
    final digits = (10000000 + _random.nextInt(89999999)).toString();
    return 'JNT-PH-$digits';
  }

  DateTime _nextPickupSlot() {
    final now = DateTime.now();
    // Same-day pickup before 2 PM, otherwise next morning.
    return now.hour < 14
        ? DateTime(now.year, now.month, now.day, 15)
        : DateTime(now.year, now.month, now.day + 1, 10);
  }

  // J&T JMS Open Platform: form field `bizContent` (JSON) with headers
  // apiAccount, timestamp and digest = Base64(MD5(bizContent + privateKey)).
  Map<String, String> _jntHeaders(String bizContent) {
    final digest = base64.encode(
      md5.convert(utf8.encode(bizContent + AppConfig.jntPrivateKey)).bytes,
    );
    return {
      'apiAccount': AppConfig.jntApiAccount,
      'digest': digest,
      'timestamp': DateTime.now().millisecondsSinceEpoch.toString(),
      'Content-Type': 'application/x-www-form-urlencoded',
    };
  }

  Future<ShipmentResult> _jntCreateShipment(
    String ref,
    ShippingAddress to,
    int items,
    double value,
    double cod,
  ) async {
    _requireCreds(
      AppConfig.jntApiAccount.isNotEmpty && AppConfig.jntPrivateKey.isNotEmpty,
      'J&T',
    );
    final biz = jsonEncode({
      'customerCode': AppConfig.jntCustomerCode,
      'txlogisticId': ref,
      'expressType': 'EZ',
      'orderType': '1',
      'serviceType': '01', // door-to-door pickup
      'deliveryType': '04',
      'sender': {
        'name': AppConfig.originContactName,
        'mobile': AppConfig.originContactPhone,
        'city': AppConfig.originCity,
        'prov': 'Davao del Sur',
        'address': AppConfig.originAddress,
      },
      'receiver': {
        'name': to.recipientName,
        'mobile': to.phone,
        'prov': to.provinceName.isEmpty ? to.regionName : to.provinceName,
        'city': to.cityName,
        'area': to.barangayName,
        'address': to.singleLine,
      },
      'goodsType': 'ITN8',
      'totalQuantity': items,
      'itemsValue': value.toStringAsFixed(2),
      'codAmount': cod.toStringAsFixed(2),
    });
    final res = await _client.post(
      Uri.parse('$jntBaseUrl$jntCreateOrderPath'),
      headers: _jntHeaders(biz),
      body: {'bizContent': biz},
    );
    final body = _decode(res, 'J&T');
    final data = (body['data'] as Map?) ?? const {};
    final waybill = (data['billCode'] ?? data['waybillNo'] ?? '').toString();
    if (waybill.isEmpty) {
      throw Exception('J&T did not return a waybill: ${res.body}');
    }
    return ShipmentResult(
      courier: Courier.jnt,
      waybillNumber: waybill,
      status: 'Pickup Scheduled',
      pickupScheduledAt: _nextPickupSlot(),
    );
  }

  Future<List<TrackingCheckpoint>> _jntTrack(String waybill) async {
    _requireCreds(AppConfig.jntApiAccount.isNotEmpty, 'J&T');
    final biz = jsonEncode({'billCodes': waybill});
    final res = await _client.post(
      Uri.parse('$jntBaseUrl$jntTrackPath'),
      headers: _jntHeaders(biz),
      body: {'bizContent': biz},
    );
    final body = _decode(res, 'J&T');
    final list =
        ((body['data'] as List?)?.firstOrNull as Map?)?['details'] as List? ??
        const [];
    return list.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return TrackingCheckpoint(
        title: (m['scanType'] ?? m['status'] ?? '').toString(),
        description: (m['desc'] ?? '').toString(),
        location: (m['scanNetworkCity'] ?? m['scanNetworkName'] ?? '')
            .toString(),
        time: DateTime.tryParse((m['scanTime'] ?? '').toString()),
        completed: true,
      );
    }).toList();
  }

  Map<String, dynamic> _decode(http.Response res, String courier) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('$courier API error ${res.statusCode}: ${res.body}');
    }
    return Map<String, dynamic>.from(jsonDecode(res.body) as Map);
  }

  void _requireCreds(bool ok, String courier) {
    if (!ok) {
      throw Exception(
        '$courier live mode needs merchant credentials in AppConfig.',
      );
    }
  }
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
