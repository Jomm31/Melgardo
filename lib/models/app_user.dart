// lib/models/app_user.dart

import 'review.dart' show parseDate;
import 'shipping_address.dart';

class AppUser {
  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String role; // 'customer' | 'admin'
  final String? photoUrl;
  final ShippingAddress? savedAddress;
  final DateTime createdAt;

  const AppUser({
    required this.uid,
    required this.fullName,
    required this.email,
    this.phone = '',
    this.role = 'customer',
    this.photoUrl,
    this.savedAddress,
    required this.createdAt,
  });

  bool get isAdmin => role == 'admin';

  String get displayName =>
      fullName.trim().isNotEmpty ? fullName : email.split('@').first;

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'M';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  AppUser copyWith({
    String? fullName,
    String? phone,
    String? role,
    String? photoUrl,
    ShippingAddress? savedAddress,
  }) {
    return AppUser(
      uid: uid,
      fullName: fullName ?? this.fullName,
      email: email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      photoUrl: photoUrl ?? this.photoUrl,
      savedAddress: savedAddress ?? this.savedAddress,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'fullName': fullName,
    'email': email,
    'phone': phone,
    'role': role,
    'photoUrl': photoUrl,
    'savedAddress': savedAddress?.toMap(),
    'createdAt': createdAt,
  };

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) {
    final addr = map['savedAddress'];
    return AppUser(
      uid: uid,
      fullName: (map['fullName'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      phone: (map['phone'] ?? '') as String,
      role: (map['role'] ?? 'customer') as String,
      photoUrl: map['photoUrl'] as String?,
      savedAddress: addr is Map
          ? ShippingAddress.fromMap(Map<String, dynamic>.from(addr))
          : null,
      createdAt: parseDate(map['createdAt']),
    );
  }
}
