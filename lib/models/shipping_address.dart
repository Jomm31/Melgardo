// lib/models/shipping_address.dart

class ShippingAddress {
  final String recipientName;
  final String phone;
  final String regionCode;
  final String regionName;
  final String islandGroup; // luzon | visayas | mindanao
  final String provinceCode;
  final String provinceName;
  final String cityCode;
  final String cityName;
  final String barangayCode;
  final String barangayName;
  final String street;
  final String postalCode;

  const ShippingAddress({
    this.recipientName = '',
    this.phone = '',
    this.regionCode = '',
    this.regionName = '',
    this.islandGroup = '',
    this.provinceCode = '',
    this.provinceName = '',
    this.cityCode = '',
    this.cityName = '',
    this.barangayCode = '',
    this.barangayName = '',
    this.street = '',
    this.postalCode = '',
  });

  bool get isComplete =>
      recipientName.trim().isNotEmpty &&
      phone.trim().isNotEmpty &&
      regionName.isNotEmpty &&
      cityName.isNotEmpty &&
      barangayName.isNotEmpty &&
      street.trim().isNotEmpty;

  String get singleLine {
    final parts = [
      street,
      if (barangayName.isNotEmpty) 'Brgy. $barangayName',
      cityName,
      provinceName,
      regionName,
      postalCode,
    ].where((p) => p.trim().isNotEmpty);
    return parts.join(', ');
  }

  ShippingAddress copyWith({
    String? recipientName,
    String? phone,
    String? regionCode,
    String? regionName,
    String? islandGroup,
    String? provinceCode,
    String? provinceName,
    String? cityCode,
    String? cityName,
    String? barangayCode,
    String? barangayName,
    String? street,
    String? postalCode,
  }) {
    return ShippingAddress(
      recipientName: recipientName ?? this.recipientName,
      phone: phone ?? this.phone,
      regionCode: regionCode ?? this.regionCode,
      regionName: regionName ?? this.regionName,
      islandGroup: islandGroup ?? this.islandGroup,
      provinceCode: provinceCode ?? this.provinceCode,
      provinceName: provinceName ?? this.provinceName,
      cityCode: cityCode ?? this.cityCode,
      cityName: cityName ?? this.cityName,
      barangayCode: barangayCode ?? this.barangayCode,
      barangayName: barangayName ?? this.barangayName,
      street: street ?? this.street,
      postalCode: postalCode ?? this.postalCode,
    );
  }

  Map<String, dynamic> toMap() => {
    'recipientName': recipientName,
    'phone': phone,
    'regionCode': regionCode,
    'regionName': regionName,
    'islandGroup': islandGroup,
    'provinceCode': provinceCode,
    'provinceName': provinceName,
    'cityCode': cityCode,
    'cityName': cityName,
    'barangayCode': barangayCode,
    'barangayName': barangayName,
    'street': street,
    'postalCode': postalCode,
  };

  factory ShippingAddress.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const ShippingAddress();
    String s(String k) => (map[k] ?? '').toString();
    return ShippingAddress(
      recipientName: s('recipientName'),
      phone: s('phone'),
      regionCode: s('regionCode'),
      regionName: s('regionName'),
      islandGroup: s('islandGroup'),
      provinceCode: s('provinceCode'),
      provinceName: s('provinceName'),
      cityCode: s('cityCode'),
      cityName: s('cityName'),
      barangayCode: s('barangayCode'),
      barangayName: s('barangayName'),
      street: s('street'),
      postalCode: s('postalCode'),
    );
  }
}
