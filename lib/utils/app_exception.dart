// lib/utils/app_exception.dart

/// A user-facing error with a message that is safe to show in a SnackBar.
class AppException implements Exception {
  final String message;
  const AppException(this.message);

  @override
  String toString() => message;
}

String friendlyError(Object error) {
  if (error is AppException) return error.message;
  final text = error.toString();
  if (text.contains('permission-denied')) {
    return 'Permission denied. Check your Firestore security rules.';
  }
  if (text.contains('unavailable') || text.contains('network')) {
    return 'Network unavailable. Please check your connection.';
  }
  return 'Something went wrong. Please try again.';
}
