/// Form validators for sign-in, registration and profiles. Owner: Member D.
///
/// Each returns an error message to show under the field, or null when the
/// value is fine, so they plug straight into `TextFormField.validator`.
abstract final class ProfileValidators {
  static const int nicknameMinLength = 3;
  static const int nicknameMaxLength = 15;

  /// Firebase Auth rejects passwords shorter than this.
  static const int passwordMinLength = 6;

  static final RegExp _nicknamePattern = RegExp(r'^[A-Za-z0-9_]+$');
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? nickname(String? value) {
    final nickname = value?.trim() ?? '';
    if (nickname.isEmpty) return 'Enter a nickname.';
    if (nickname.length < nicknameMinLength ||
        nickname.length > nicknameMaxLength) {
      return 'Use $nicknameMinLength to $nicknameMaxLength characters.';
    }
    if (!_nicknamePattern.hasMatch(nickname)) {
      return 'Use letters, numbers and _ only.';
    }
    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter your email.';
    if (!_emailPattern.hasMatch(email)) return 'Enter a valid email address.';
    return null;
  }

  /// For sign-in: only checks that something was typed, so players with an
  /// older, shorter password can still sign in.
  static String? requiredPassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter your password.';
    return null;
  }

  /// For registration: enforces the minimum length.
  static String? newPassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter a password.';
    if (value.length < passwordMinLength) {
      return 'Use at least $passwordMinLength characters.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Confirm your password.';
    if (value != password) return 'Passwords do not match.';
    return null;
  }
}
