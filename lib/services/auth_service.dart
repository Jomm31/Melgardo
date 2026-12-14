// lib/services/auth_service.dart
//
// Firebase Authentication (Google, Email/Password, password reset, sign out)
// with a Demo Mode fallback when Firebase is not configured yet.

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/app_config.dart';
import '../models/app_user.dart';
import '../models/shipping_address.dart';
import '../utils/app_exception.dart';
import 'firebase_bootstrap.dart';
import 'firestore_service.dart';

class AuthService extends ChangeNotifier {
  AuthService({FirestoreService? firestore})
    : _fs = firestore ?? FirestoreService.instance {
    if (isDemoMode) {
      _initializing = false;
    } else {
      _authSub = FirebaseAuth.instance.authStateChanges().listen(_onAuthUser);
    }
  }

  final FirestoreService _fs;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<AppUser?>? _profileSub;

  AppUser? _user;
  bool _initializing = true;
  bool _googleInitialized = false;
  String? _pendingFullName;

  /// True when Firebase is not configured and sign-in is simulated locally.
  bool get isDemoMode => !FirebaseBootstrap.isConfigured;
  bool get isInitializing => _initializing;
  AppUser? get currentUser => _user;
  String? get uid => _user?.uid;
  bool get isSignedIn => _user != null;

  /// True for the store-owner session opened with the admin credentials
  /// (or a Firestore user whose role is `admin`).
  bool get isAdmin {
    final u = _user;
    if (u == null) return false;
    return u.isAdmin || u.email.toLowerCase() == AppConfig.adminAuthEmail;
  }

  static bool isAdminCredentials(String username, String password) =>
      username.trim().toLowerCase() == AppConfig.adminUsername &&
      password == AppConfig.adminPassword;

  // ───────────────────────────── Firebase listener ─────────────────────────────

  Future<void> _onAuthUser(User? firebaseUser) async {
    await _profileSub?.cancel();
    _profileSub = null;

    if (firebaseUser == null) {
      _user = null;
      _initializing = false;
      notifyListeners();
      return;
    }

    final fullName = _pendingFullName ?? firebaseUser.displayName ?? '';
    // Provisional profile so the UI can move on immediately.
    _user = AppUser(
      uid: firebaseUser.uid,
      fullName: fullName,
      email: firebaseUser.email ?? '',
      photoUrl: firebaseUser.photoURL,
      createdAt: DateTime.now(),
    );
    _initializing = false;
    notifyListeners();

    try {
      await _fs.ensureUserDocument(
        uid: firebaseUser.uid,
        fullName: fullName,
        email: firebaseUser.email ?? '',
        photoUrl: firebaseUser.photoURL,
      );
    } catch (e) {
      debugPrint('[Melgardo] Could not create user profile: $e');
    }

    _profileSub = _fs.streamUser(firebaseUser.uid).listen(
      (profile) {
        if (profile != null && _user?.uid == profile.uid) {
          _user = profile;
          notifyListeners();
        }
      },
      onError: (Object e) => debugPrint('[Melgardo] Profile stream error: $e'),
    );
  }

  // ───────────────────────────── Google ─────────────────────────────

  Future<void> signInWithGoogle() async {
    if (isDemoMode) {
      return _demoSignIn(
        email: 'google.demo@melgardo.ph',
        fullName: 'Melgardo Google Demo',
      );
    }
    try {
      if (kIsWeb) {
        final provider = GoogleAuthProvider()
          ..setCustomParameters({'prompt': 'select_account'});
        await FirebaseAuth.instance.signInWithPopup(provider);
        return;
      }
      final google = GoogleSignIn.instance;
      if (!_googleInitialized) {
        await google.initialize(
          serverClientId: AppConfig.googleServerClientId.isEmpty
              ? null
              : AppConfig.googleServerClientId,
        );
        _googleInitialized = true;
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AppException('Google did not return an ID token.');
      }
      await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(idToken: idToken),
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        // On Android, Credential Manager also reports "canceled" when the
        // app's SHA-1 / OAuth client is not set up in Firebase.
        debugPrint('[Melgardo] Google sign-in canceled: ${e.description}');
        throw AppException(
          'Google sign-in was cancelled or is not set up for this Android '
          'build (check SHA-1 + Web client ID in SETUP.md 3b/3c).'
          '${e.description == null ? '' : '\n${e.description}'}',
        );
      }
      throw AppException(
        'Google sign-in failed: ${e.description ?? e.code.name}',
      );
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    }
  }

  // ───────────────────────────── Email / Password ─────────────────────────────

  Future<void> signInWithEmail(String email, String password) async {
    if (isAdminCredentials(email, password)) return _signInAsAdmin();
    _validateEmail(email);
    if (email.trim().toLowerCase() == AppConfig.adminAuthEmail) {
      throw const AppException('Incorrect email or password.');
    }
    if (isDemoMode) {
      if (password.length < 6) {
        throw const AppException('Incorrect email or password.');
      }
      return _demoSignIn(email: email.trim(), fullName: '');
    }
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    }
  }

  /// Creates the account and saves `uid, fullName, email, role: customer,
  /// createdAt` to Firestore `users/{uid}`.
  Future<void> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _validateEmail(email);
    if (email.trim().toLowerCase() == AppConfig.adminAuthEmail) {
      throw const AppException('This email address is reserved.');
    }
    if (password.length < 6) {
      throw const AppException('Password must be at least 6 characters.');
    }
    if (isDemoMode) {
      return _demoSignIn(email: email.trim(), fullName: fullName.trim());
    }
    _pendingFullName = fullName.trim();
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user != null) {
        await user.updateDisplayName(fullName.trim());
        await _fs.ensureUserDocument(
          uid: user.uid,
          fullName: fullName.trim(),
          email: email.trim(),
        );
        await _fs.updateUserProfile(user.uid, fullName: fullName.trim());
      }
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    } finally {
      _pendingFullName = null;
    }
  }

  Future<void> sendPasswordReset(String email) async {
    _validateEmail(email);
    if (isDemoMode) return; // Nothing to send in Demo Mode.
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AppException(_authMessage(e));
    }
  }

  // ───────────────────────────── Profile ─────────────────────────────

  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? photoUrl,
    ShippingAddress? savedAddress,
  }) async {
    final u = _user;
    if (u == null) return;
    await _fs.updateUserProfile(
      u.uid,
      fullName: fullName,
      phone: phone,
      photoUrl: photoUrl,
      savedAddress: savedAddress,
    );
    if (!isDemoMode) {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fullName != null) await fbUser?.updateDisplayName(fullName);
      // Firebase Auth only takes short http(s) URLs; inline images stay in
      // Firestore only.
      if (photoUrl != null && photoUrl.startsWith('http')) {
        try {
          await fbUser?.updatePhotoURL(photoUrl);
        } catch (e) {
          debugPrint('[Melgardo] Could not update Auth photo: $e');
        }
      }
    }
    // Update the local copy right away instead of waiting for the profile
    // stream, so the new name / picture shows immediately.
    if (_user?.uid == u.uid) {
      _user = (_user ?? u).copyWith(
        fullName: fullName,
        phone: phone,
        photoUrl: photoUrl,
        savedAddress: savedAddress,
      );
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    if (isDemoMode) {
      _profileSub?.cancel();
      _profileSub = null;
      _user = null;
      notifyListeners();
      return;
    }
    if (!kIsWeb && _googleInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    await FirebaseAuth.instance.signOut();
  }

  // ───────────────────────────── Admin ─────────────────────────────

  /// Opens the store-owner session. In Demo Mode it is local only; with
  /// Firebase it signs in to [AppConfig.adminAuthEmail], creating that Auth
  /// account on the very first admin login.
  Future<void> _signInAsAdmin() async {
    if (isDemoMode) {
      return _demoSignIn(
        email: AppConfig.adminAuthEmail,
        fullName: 'Melgardo Admin',
      );
    }
    final auth = FirebaseAuth.instance;
    try {
      await auth.signInWithEmailAndPassword(
        email: AppConfig.adminAuthEmail,
        password: AppConfig.adminAuthPassword,
      );
    } on FirebaseAuthException catch (e) {
      final missing =
          e.code == 'user-not-found' || e.code == 'invalid-credential';
      if (!missing) throw AppException(_authMessage(e));
      try {
        _pendingFullName = 'Melgardo Admin';
        final cred = await auth.createUserWithEmailAndPassword(
          email: AppConfig.adminAuthEmail,
          password: AppConfig.adminAuthPassword,
        );
        await cred.user?.updateDisplayName('Melgardo Admin');
      } on FirebaseAuthException catch (e2) {
        if (e2.code == 'email-already-in-use') {
          throw const AppException(
            'Admin account exists with a different password. Update '
            'AppConfig.adminAuthPassword or reset it in Firebase Console.',
          );
        }
        throw AppException(_authMessage(e2));
      } finally {
        _pendingFullName = null;
      }
    }
  }

  // ───────────────────────────── Helpers ─────────────────────────────

  Future<void> _demoSignIn({
    required String email,
    required String fullName,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final uid = 'demo-${email.toLowerCase().hashCode.abs()}';
    final name = fullName.isNotEmpty ? fullName : _nameFromEmail(email);
    await _fs.ensureUserDocument(uid: uid, fullName: name, email: email);
    // Not awaited: cancelling the in-memory async* stream completes lazily.
    _profileSub?.cancel();
    _user = AppUser(
      uid: uid,
      fullName: name,
      email: email,
      role: email.toLowerCase() == AppConfig.adminAuthEmail
          ? 'admin'
          : 'customer',
      createdAt: DateTime.now(),
    );
    _profileSub = _fs.streamUser(uid).listen((p) {
      if (p != null && _user?.uid == p.uid) {
        _user = p;
        notifyListeners();
      }
    });
    notifyListeners();
  }

  String _nameFromEmail(String email) {
    final local = email.split('@').first.replaceAll(RegExp(r'[._\-]+'), ' ');
    return local
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  void _validateEmail(String email) {
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());
    if (!ok) throw const AppException('Please enter a valid email address.');
  }

  String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your connection.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'Google sign-in was cancelled.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase Console.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
