// lib/models/order.dart

import 'review.dart' show parseDate;
import 'shipping_address.dart';

class OrderStatus {
  OrderStatus._();
  static const pending = 'Pending';
  static const confirmed = 'Confirmed';
  static const shipped = 'Shipped';
  static const delivered = 'Delivered';
  static const cancelled = 'Cancelled';

  static const flow = [pending, confirmed, shipped, delivered];

  static String? next(String current) {
    final i = flow.indexOf(current);
    if (i < 0 || i >= flow.length - 1) return null;
    return flow[i + 1];
  }
}

class PaymentMethod {
  PaymentMethod._();
  static const gcash = 'GCash';
  static const cod = 'Cash on Delivery';
}

/// Payment states the admin can set on an order.
class PaymentStatus {
  PaymentStatus._();
  static const pendingVerification = 'Pending Verification';
  static const paid = 'Paid';
  static const rejected = 'Rejected';
  static const unpaid = 'Unpaid';
  static const codPending = 'To be paid on delivery';
  static const refunded = 'Refunded';

  /// Options in the admin "Payment status" menu.
  static const adminChoices = [
    pendingVerification,
    paid,
    rejected,
    unpaid,
    codPending,
    refunded,
  ];
}

class OrderItem {
  final String productId;
  final String name;
  final String category;
  final String imageUrl;
  final double price;
  final int quantity;

  const OrderItem({
    required this.productId,
    required this.name,
    required this.category,
    required this.imageUrl,
    required this.price,
    required this.quantity,
  });

  double get lineTotal => price * quantity;

  Map<String, dynamic> toMap() => {
    'productId': productId,
    'name': name,
    'category': category,
    'imageUrl': imageUrl,
    'price': price,
    'quantity': quantity,
  };

  factory OrderItem.fromMap(Map<String, dynamic> map) => OrderItem(
    productId: (map['productId'] ?? '') as String,
    name: (map['name'] ?? '') as String,
    category: (map['category'] ?? '') as String,
    imageUrl: (map['imageUrl'] ?? '') as String,
    price: (map['price'] as num?)?.toDouble() ?? 0,
    quantity: (map['quantity'] as num?)?.toInt() ?? 1,
  );
}

class OrderModel {
  final String id;
  final String userId;
  final String customerName;
  final String customerEmail;
  final List<OrderItem> items;
  final ShippingAddress address;
  final String courier; // always 'J&T' (J&T Express PH)
  final String waybillNumber;
  final String shipmentStatus;
  final String estimatedDelivery;
  final double subtotal;
  final double shippingFee;
  final double total;
  final String paymentMethod;
  final String paymentStatus;
  final String? paymentReference;

  /// GCash payment receipt (screenshot) uploaded by the customer.
  final String? paymentProofUrl;
  final String status;
  final List<String> reviewedProductIds;
  final DateTime createdAt;

  const OrderModel({
    required this.id,
    required this.userId,
    required this.customerName,
    required this.customerEmail,
    required this.items,
    required this.address,
    required this.courier,
    required this.waybillNumber,
    required this.shipmentStatus,
    required this.estimatedDelivery,
    required this.subtotal,
    required this.shippingFee,
    required this.total,
    required this.paymentMethod,
    required this.paymentStatus,
    this.paymentReference,
    this.paymentProofUrl,
    required this.status,
    this.reviewedProductIds = const [],
    required this.createdAt,
  });

  int get itemCount => items.fold(0, (s, i) => s + i.quantity);
  bool get isDelivered => status == OrderStatus.delivered;
  bool get isGcash => paymentMethod == PaymentMethod.gcash;
  bool get hasPaymentProof => (paymentProofUrl ?? '').isNotEmpty;

  /// Counts toward revenue: not cancelled and not refunded / rejected.
  bool get countsAsRevenue =>
      status != OrderStatus.cancelled &&
      paymentStatus != PaymentStatus.refunded &&
      paymentStatus != PaymentStatus.rejected;
  String get shortId => id.length > 8
      ? id.substring(id.length - 8).toUpperCase()
      : id.toUpperCase();

  OrderModel copyWith({
    String? id,
    String? status,
    String? paymentStatus,
    String? paymentProofUrl,
    List<String>? reviewedProductIds,
  }) {
    return OrderModel(
      id: id ?? this.id,
      userId: userId,
      customerName: customerName,
      customerEmail: customerEmail,
      items: items,
      address: address,
      courier: courier,
      waybillNumber: waybillNumber,
      shipmentStatus: shipmentStatus,
      estimatedDelivery: estimatedDelivery,
      subtotal: subtotal,
      shippingFee: shippingFee,
      total: total,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentReference: paymentReference,
      paymentProofUrl: paymentProofUrl ?? this.paymentProofUrl,
      status: status ?? this.status,
      reviewedProductIds: reviewedProductIds ?? this.reviewedProductIds,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'userId': userId,
    'customerName': customerName,
    'customerEmail': customerEmail,
    'items': items.map((e) => e.toMap()).toList(),
    'address': address.toMap(),
    'courier': courier,
    'waybillNumber': waybillNumber,
    'shipmentStatus': shipmentStatus,
    'estimatedDelivery': estimatedDelivery,
    'subtotal': subtotal,
    'shippingFee': shippingFee,
    'total': total,
    'paymentMethod': paymentMethod,
    'paymentStatus': paymentStatus,
    'paymentReference': paymentReference,
    'paymentProofUrl': paymentProofUrl,
    'status': status,
    'reviewedProductIds': reviewedProductIds,
    'createdAt': createdAt,
  };

  factory OrderModel.fromMap(String id, Map<String, dynamic> map) {
    return OrderModel(
      id: id,
      userId: (map['userId'] ?? '') as String,
      customerName: (map['customerName'] ?? '') as String,
      customerEmail: (map['customerEmail'] ?? '') as String,
      items: ((map['items'] as List?) ?? const [])
          .map((e) => OrderItem.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      address: ShippingAddress.fromMap(
        map['address'] is Map
            ? Map<String, dynamic>.from(map['address'])
            : null,
      ),
      courier: (map['courier'] ?? 'J&T') as String,
      waybillNumber: (map['waybillNumber'] ?? '') as String,
      shipmentStatus: (map['shipmentStatus'] ?? 'Pickup Scheduled') as String,
      estimatedDelivery: (map['estimatedDelivery'] ?? '') as String,
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0,
      shippingFee: (map['shippingFee'] as num?)?.toDouble() ?? 0,
      total: (map['total'] as num?)?.toDouble() ?? 0,
      paymentMethod: (map['paymentMethod'] ?? PaymentMethod.cod) as String,
      paymentStatus: (map['paymentStatus'] ?? 'Unpaid') as String,
      paymentReference: map['paymentReference'] as String?,
      paymentProofUrl: map['paymentProofUrl'] as String?,
      status: (map['status'] ?? OrderStatus.pending) as String,
      reviewedProductIds: ((map['reviewedProductIds'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      createdAt: parseDate(map['createdAt']),
    );
  }
}
