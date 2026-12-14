// lib/services/psgc_service.dart
//
// Free Philippine Standard Geographic Code API: https://psgc.gitlab.io/api
// Used for cascading Region → Province → City/Municipality → Barangay pickers.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class PsgcPlace {
  final String code;
  final String name;

  /// luzon | visayas | mindanao (regions only)
  final String islandGroup;

  const PsgcPlace({
    required this.code,
    required this.name,
    this.islandGroup = '',
  });

  factory PsgcPlace.fromJson(Map<String, dynamic> json) {
    final regionName = (json['regionName'] ?? '').toString();
    final name = (json['name'] ?? '').toString();
    return PsgcPlace(
      code: (json['code'] ?? '').toString(),
      // Regions read better as "Davao Region (Region XI)".
      name: regionName.isNotEmpty && regionName != name
          ? '$name ($regionName)'
          : name,
      islandGroup: (json['islandGroupCode'] ?? '').toString(),
    );
  }

  @override
  bool operator ==(Object other) => other is PsgcPlace && other.code == code;

  @override
  int get hashCode => code.hashCode;
}

class PsgcService {
  PsgcService({http.Client? client}) : _client = client ?? http.Client();

  static const String baseUrl = 'https://psgc.gitlab.io/api';

  /// NCR has no provinces; its cities hang directly off the region.
  static const String ncrRegionCode = '130000000';

  final http.Client _client;
  final Map<String, List<PsgcPlace>> _cache = {};

  Future<List<PsgcPlace>> getRegions() => _get('/regions/');

  /// Empty list for regions without provinces (NCR).
  Future<List<PsgcPlace>> getProvinces(String regionCode) {
    if (regionCode == ncrRegionCode) return Future.value(const []);
    return _get('/regions/$regionCode/provinces/');
  }

  Future<List<PsgcPlace>> getCitiesByProvince(String provinceCode) =>
      _get('/provinces/$provinceCode/cities-municipalities/');

  Future<List<PsgcPlace>> getCitiesByRegion(String regionCode) =>
      _get('/regions/$regionCode/cities-municipalities/');

  Future<List<PsgcPlace>> getBarangays(String cityCode) =>
      _get('/cities-municipalities/$cityCode/barangays/');

  Future<List<PsgcPlace>> _get(String path) async {
    final cached = _cache[path];
    if (cached != null) return cached;
    final res = await _client
        .get(Uri.parse('$baseUrl$path'))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception('PSGC request failed (${res.statusCode}) for $path');
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
    final list =
        data
            .map((e) => PsgcPlace.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    _cache[path] = list;
    debugPrint('[Melgardo] PSGC $path → ${list.length} entries');
    return list;
  }
}
