import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/validation/game_validators.dart';

void main() {
  group('number of questions', () {
    test('5 to 50 is valid', () {
      expect(GameValidators.amount(5), isNull);
      expect(GameValidators.amount(20), isNull);
      expect(GameValidators.amount(50), isNull);
    });

    test('below 5 is rejected', () {
      expect(GameValidators.amount(4), isNotNull);
      expect(GameValidators.amount(0), isNotNull);
      expect(GameValidators.amount(-3), isNotNull);
    });

    test('above 50 is rejected', () {
      expect(GameValidators.amount(51), isNotNull);
      expect(GameValidators.amount(500), isNotNull);
    });

    test('nothing entered is rejected', () {
      expect(GameValidators.amount(null), isNotNull);
    });

    test('text field: numbers with spaces are accepted', () {
      expect(GameValidators.amountText('10'), isNull);
      expect(GameValidators.amountText(' 25 '), isNull);
    });

    test('text field: not a whole number is rejected', () {
      expect(GameValidators.amountText(''), isNotNull);
      expect(GameValidators.amountText(null), isNotNull);
      expect(GameValidators.amountText('abc'), isNotNull);
      expect(GameValidators.amountText('7.5'), isNotNull);
    });

    test('text field: the range is still checked', () {
      expect(GameValidators.amountText('3'), isNotNull);
      expect(GameValidators.amountText('60'), isNotNull);
    });
  });

  group('number of players', () {
    test('2 to 4 is valid', () {
      expect(GameValidators.playerCount(2), isNull);
      expect(GameValidators.playerCount(3), isNull);
      expect(GameValidators.playerCount(4), isNull);
    });

    test('fewer than 2 or more than 4 is rejected', () {
      expect(GameValidators.playerCount(0), isNotNull);
      expect(GameValidators.playerCount(1), isNotNull);
      expect(GameValidators.playerCount(5), isNotNull);
    });
  });

  group('player names', () {
    test('different names are valid', () {
      expect(GameValidators.playerNames(['Ali', 'Mona']), isNull);
      expect(GameValidators.playerNames(['A', 'B', 'C', 'D']), isNull);
    });

    test('an empty name is rejected', () {
      expect(GameValidators.playerNames(['Ali', '']), isNotNull);
    });

    test('a name with only spaces is rejected', () {
      expect(GameValidators.playerNames(['Ali', '   ']), isNotNull);
    });

    test('the same name twice is rejected', () {
      expect(GameValidators.playerNames(['Ali', 'Ali']), isNotNull);
    });

    test('capital letters and spaces do not make a name different', () {
      expect(GameValidators.playerNames(['Ali', ' ali ']), isNotNull);
      expect(GameValidators.playerNames(['MONA', 'mona']), isNotNull);
    });

    test('the number of players is checked too', () {
      expect(GameValidators.playerNames(['Ali']), isNotNull);
      expect(GameValidators.playerNames(['a', 'b', 'c', 'd', 'e']), isNotNull);
    });

    test('errors are given for each field', () {
      final errors = GameValidators.playerNameErrors([
        'Ali',
        '',
        'ali',
        'Mona',
      ]);
      expect(errors[0], isNull);
      expect(errors[1], isNotNull);
      expect(errors[2], isNotNull);
      expect(errors[3], isNull);
    });

    test('the first of two equal names is fine, the second is wrong', () {
      final errors = GameValidators.playerNameErrors(['Sara', 'sara']);
      expect(errors, [null, isNotNull]);
    });
  });
}
