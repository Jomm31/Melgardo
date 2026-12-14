// lib/services/image_upload_service.dart
//
// Picks an image from the gallery and turns it into a URL the app can store:
//  • Cloudinary configured → uploads and returns the `https://` URL.
//  • Not configured (Demo Mode or before setup) → returns a small inline
//    `data:image/...;base64,` image, kept under Firestore's 1 MB doc limit.
// Used for the GCash QR, GCash payment receipts and profile pictures.

import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../config/app_config.dart';
import '../utils/app_exception.dart';
import 'cloudinary_service.dart';

class PickedImage {
  final Uint8List bytes;
  final String name;
  const PickedImage(this.bytes, this.name);
}

class ImageUploadService {
  ImageUploadService._();

  /// Tests replace this because the gallery picker can't open in tests.
  static Future<PickedImage?> Function({required double maxWidth})? debugPicker;

  /// Largest inline image when Cloudinary is off (Firestore docs max 1 MB).
  static const int _maxInlineBytes = 700 * 1024;

  /// Opens the gallery, then uploads. Returns null if the user cancels.
  static Future<String?> pickAndUpload({
    required String folder,
    double maxWidth = 1200,
  }) async {
    final picked = await _pick(maxWidth: maxWidth);
    if (picked == null) return null;
    return upload(picked, folder: folder);
  }

  static Future<String> upload(
    PickedImage image, {
    required String folder,
  }) async {
    if (AppConfig.cloudinaryEnabled) {
      return CloudinaryService().uploadImage(
        image.bytes,
        image.name,
        folder: folder,
      );
    }
    if (image.bytes.length > _maxInlineBytes) {
      throw const AppException(
        'That image is too large. Choose a smaller screenshot, or set up '
        'Cloudinary in app_config.dart.',
      );
    }
    final lower = image.name.toLowerCase();
    final mime = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.webp')
        ? 'image/webp'
        : 'image/jpeg';
    return 'data:$mime;base64,${base64Encode(image.bytes)}';
  }

  static Future<PickedImage?> _pick({required double maxWidth}) async {
    final override = debugPicker;
    if (override != null) return override(maxWidth: maxWidth);
    // Smaller and more compressed when stored inline.
    final inline = !AppConfig.cloudinaryEnabled;
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: inline ? (maxWidth > 900 ? 900 : maxWidth) : maxWidth,
      imageQuality: inline ? 70 : 85,
    );
    if (file == null) return null;
    return PickedImage(await file.readAsBytes(), file.name);
  }
}
