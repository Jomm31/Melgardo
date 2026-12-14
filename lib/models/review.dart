// lib/models/review.dart

class Review {
  final String id;
  final String productId;
  final String userId;
  final String userName;
  final int rating; // 1–5
  final String comment;
  final DateTime createdAt;
  final String? orderId;

  /// Store owner's public reply, shown under the review.
  final String? adminReply;
  final DateTime? adminRepliedAt;

  /// Set when the customer edited their rating or comment.
  final DateTime? updatedAt;

  const Review({
    required this.id,
    required this.productId,
    required this.userId,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.orderId,
    this.adminReply,
    this.adminRepliedAt,
    this.updatedAt,
  });

  bool get isEdited => updatedAt != null;

  bool get hasReply => (adminReply ?? '').trim().isNotEmpty;

  /// [adminReply] / [adminRepliedAt] are always replaced (null clears them)
  /// unless [keepReply] is true.
  Review copyWith({
    String? adminReply,
    DateTime? adminRepliedAt,
    bool keepReply = false,
    int? rating,
    String? comment,
    DateTime? updatedAt,
  }) => Review(
    id: id,
    productId: productId,
    userId: userId,
    userName: userName,
    rating: rating ?? this.rating,
    comment: comment ?? this.comment,
    createdAt: createdAt,
    orderId: orderId,
    adminReply: keepReply ? this.adminReply : adminReply,
    adminRepliedAt: keepReply ? this.adminRepliedAt : adminRepliedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toMap() => {
    'productId': productId,
    'userId': userId,
    'userName': userName,
    'rating': rating,
    'comment': comment,
    'createdAt': createdAt,
    'orderId': orderId,
  };

  factory Review.fromMap(String id, Map<String, dynamic> map) {
    return Review(
      id: id,
      productId: (map['productId'] ?? '') as String,
      userId: (map['userId'] ?? '') as String,
      userName: (map['userName'] ?? 'Melgardo Customer') as String,
      rating: ((map['rating'] as num?)?.toInt() ?? 5).clamp(1, 5),
      comment: (map['comment'] ?? '') as String,
      createdAt: parseDate(map['createdAt']),
      orderId: map['orderId'] as String?,
      adminReply: map['adminReply'] as String?,
      adminRepliedAt: map['adminRepliedAt'] == null
          ? null
          : parseDate(map['adminRepliedAt']),
      updatedAt: map['updatedAt'] == null ? null : parseDate(map['updatedAt']),
    );
  }
}

/// Accepts a Firestore Timestamp, DateTime, ISO string or millis.
DateTime parseDate(dynamic value) {
  if (value == null) return DateTime.now();
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
  try {
    // cloud_firestore Timestamp, kept dynamic so models stay Firebase-free.
    return (value as dynamic).toDate() as DateTime;
  } catch (_) {
    return DateTime.now();
  }
}
