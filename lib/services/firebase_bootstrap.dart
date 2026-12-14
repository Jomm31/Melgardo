// lib/services/firebase_bootstrap.dart

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Initializes Firebase once and remembers whether it worked.
///
/// When `firebase_options.dart` is still the placeholder (or the platform is
/// not configured), the app falls back to Demo Mode instead of crashing.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static bool _isConfigured = false;
  static String? _error;

  /// True when Firebase initialized and Auth/Firestore can be used.
  static bool get isConfigured => _isConfigured;

  /// Why Firebase is unavailable (shown in Demo Mode banners / logs).
  static String? get error => _error;

  static Future<void> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      _isConfigured = true;
    } catch (e) {
      _isConfigured = false;
      _error = e.toString();
      debugPrint('[Melgardo] Firebase unavailable, running in Demo Mode: $e');
    }
  }
}
