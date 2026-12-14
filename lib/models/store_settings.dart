// lib/models/store_settings.dart
//
// Store-wide settings the admin manages (Firestore `settings/store`).

class StoreSettings {
  /// GCash mobile number customers send payment to, e.g. 0917 123 4567.
  final String gcashNumber;

  /// Name registered on the GCash account (shown so buyers can double-check).
  final String gcashAccountName;

  /// GCash QR code image (Cloudinary URL or inline image).
  final String gcashQrUrl;

  const StoreSettings({
    this.gcashNumber = '',
    this.gcashAccountName = '',
    this.gcashQrUrl = '',
  });

  /// True once the admin has set at least the number and account name.
  bool get gcashReady =>
      gcashNumber.trim().isNotEmpty && gcashAccountName.trim().isNotEmpty;

  StoreSettings copyWith({
    String? gcashNumber,
    String? gcashAccountName,
    String? gcashQrUrl,
  }) {
    return StoreSettings(
      gcashNumber: gcashNumber ?? this.gcashNumber,
      gcashAccountName: gcashAccountName ?? this.gcashAccountName,
      gcashQrUrl: gcashQrUrl ?? this.gcashQrUrl,
    );
  }

  Map<String, dynamic> toMap() => {
    'gcashNumber': gcashNumber,
    'gcashAccountName': gcashAccountName,
    'gcashQrUrl': gcashQrUrl,
  };

  factory StoreSettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const StoreSettings();
    return StoreSettings(
      gcashNumber: (map['gcashNumber'] ?? '') as String,
      gcashAccountName: (map['gcashAccountName'] ?? '') as String,
      gcashQrUrl: (map['gcashQrUrl'] ?? '') as String,
    );
  }
}
