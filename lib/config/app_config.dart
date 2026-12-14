// lib/config/app_config.dart
//
// Central switches for the MelgardoStyle app. Change these values instead of
// hunting through services.

class AppConfig {
  AppConfig._();

  /// The J&T Express PH API runs in sandbox-mock mode until real J&T merchant
  /// credentials are issued. Set to false (and fill in the keys below) to make
  /// [CourierService] call the live REST endpoints.
  static const bool courierUseSandboxMock = true;

  /// Store-owner login typed on the normal Login screen. Customers never see
  /// an admin entry point; only these credentials open the Admin Dashboard.
  /// CHANGE THESE before a real launch.
  static const String adminUsername = 'admin';
  static const String adminPassword = 'admin';

  /// With Firebase connected, the admin login signs in to this Firebase Auth
  /// account (created automatically on the first admin login). Firestore rules
  /// treat this email as the store admin. Firebase needs a 6+ character
  /// password, so it is separate from [adminPassword].
  static const String adminAuthEmail = 'admin@melgardo.ph';
  static const String adminAuthPassword = 'MelgardoAdmin#2026';

  /// Melgardo pickup origin used for shipping quotes and pickup requests.
  static const String originCity = 'Davao City';
  static const String originRegion = 'Davao Region (Region XI)';
  static const String originAddress =
      'MelgardoStyle Studio, Davao City, Davao del Sur 8000';
  static const String originContactName = 'MelgardoStyle Fulfillment';
  static const String originContactPhone = '+63 900 000 0000';

  /// Android/iOS Google Sign-In: the **Web client ID** from Firebase Console →
  /// Authentication → Sign-in method → Google → Web SDK configuration.
  /// Usually read automatically from google-services.json; only fill this in
  /// if Android says "serverClientId must be provided".
  static const String googleServerClientId = '';

  /// Optional Cloudinary unsigned upload preset for admin product images.
  /// Leave empty to use plain image URLs / bundled asset paths only.
  static const String cloudinaryCloudName = '';
  static const String cloudinaryUploadPreset = '';

  static bool get cloudinaryEnabled =>
      cloudinaryCloudName.isNotEmpty && cloudinaryUploadPreset.isNotEmpty;

  /// Live courier credentials. Never commit real secrets: for production,
  /// move these behind a Cloud Function or backend proxy.
  static const String jntApiAccount = '';
  static const String jntPrivateKey = '';
  static const String jntCustomerCode = '';
}
