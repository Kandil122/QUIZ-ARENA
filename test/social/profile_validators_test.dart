import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/validation/profile_validators.dart';

void main() {
  group('nickname', () {
    test('accepts 3 to 15 letters, numbers and underscores', () {
      expect(ProfileValidators.nickname('abc'), isNull);
      expect(ProfileValidators.nickname('Quiz_Master_99'), isNull);
      expect(ProfileValidators.nickname('  padded  '), isNull);
    });

    test('rejects empty, too short, too long and symbols', () {
      expect(ProfileValidators.nickname(null), isNotNull);
      expect(ProfileValidators.nickname('   '), isNotNull);
      expect(ProfileValidators.nickname('ab'), contains('3 to 15'));
      expect(ProfileValidators.nickname('a' * 16), contains('3 to 15'));
      expect(ProfileValidators.nickname('bad name'), contains('letters'));
      expect(ProfileValidators.nickname('bad!'), contains('letters'));
    });
  });

  group('email', () {
    test('accepts a normal address, ignoring spaces around it', () {
      expect(ProfileValidators.email('player@example.com'), isNull);
      expect(ProfileValidators.email(' player@example.com '), isNull);
    });

    test('rejects empty and malformed addresses', () {
      expect(ProfileValidators.email(''), 'Enter your email.');
      expect(ProfileValidators.email('player'), isNotNull);
      expect(ProfileValidators.email('player@example'), isNotNull);
      expect(ProfileValidators.email('a b@example.com'), isNotNull);
    });
  });

  group('passwords', () {
    test('sign-in only needs a password to be typed', () {
      expect(ProfileValidators.requiredPassword(''), isNotNull);
      expect(ProfileValidators.requiredPassword('123'), isNull);
    });

    test('registration needs at least 6 characters', () {
      expect(ProfileValidators.newPassword(''), isNotNull);
      expect(ProfileValidators.newPassword('12345'), contains('6'));
      expect(ProfileValidators.newPassword('123456'), isNull);
    });

    test('confirmation must match the password', () {
      expect(ProfileValidators.confirmPassword('', 'secret1'), isNotNull);
      expect(
        ProfileValidators.confirmPassword('secret2', 'secret1'),
        'Passwords do not match.',
      );
      expect(ProfileValidators.confirmPassword('secret1', 'secret1'), isNull);
    });
  });
}
