// lib/services/cloudinary_service.dart
//
// Unsigned Cloudinary uploads (product photos, GCash QR, payment receipts,
// profile pictures). Configure AppConfig.cloudinaryCloudName +
// AppConfig.cloudinaryUploadPreset.

import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../utils/app_exception.dart';

class CloudinaryService {
  Future<String> uploadImage(
    Uint8List bytes,
    String filename, {
    String folder = 'melgardo/products',
  }) async {
    if (!AppConfig.cloudinaryEnabled) {
      throw const AppException(
        'Cloudinary is not configured. Paste an image URL instead.',
      );
    }
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/${AppConfig.cloudinaryCloudName}/image/upload',
    );
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = AppConfig.cloudinaryUploadPreset
      ..fields['folder'] = folder
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );
    final response = await http.Response.fromStream(await request.send());
    if (response.statusCode != 200) {
      throw AppException('Image upload failed (${response.statusCode}).');
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return body['secure_url'] as String;
  }
}
