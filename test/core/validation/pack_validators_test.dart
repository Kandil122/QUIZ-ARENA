import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/validation/pack_validators.dart';
import 'package:quiz_arena/domain/models/question_pack.dart';

final _t0 = DateTime.utc(2026, 12, 15, 10);

PackQuestion question(
  int position, {
  String? text,
  List<String> options = const <String>['Red', 'Green', 'Blue', 'Yellow'],
  int correctIndex = 0,
}) => PackQuestion(
  id: 'q$position',
  packId: 'p1',
  position: position,
  text: text ?? 'Question $position?',
  options: options,
  correctIndex: correctIndex,
);

QuestionPack pack({
  String title = 'Colours',
  String description = '',
  int count = 5,
  List<PackQuestion>? questions,
}) => QuestionPack(
  id: 'p1',
  title: title,
  description: description,
  authorUid: 'owner',
  createdAt: _t0,
  updatedAt: _t0,
  questions:
      questions ?? <PackQuestion>[for (var i = 0; i < count; i++) question(i)],
);

void main() {
  group('title', () {
    test('is required', () {
      expect(PackValidators.title(null), 'Give the pack a title.');
      expect(PackValidators.title(''), 'Give the pack a title.');
      expect(PackValidators.title('   '), 'Give the pack a title.');
    });

    test('accepts up to the maximum length after trimming', () {
      final max = 'a' * PackValidators.titleMaxLength;
      expect(PackValidators.title('  $max  '), isNull);
      expect(PackValidators.title('${max}a'), isNotNull);
    });
  });

  group('description', () {
    test('is optional', () {
      expect(PackValidators.description(null), isNull);
      expect(PackValidators.description(''), isNull);
    });

    test('has a maximum length', () {
      final max = 'a' * PackValidators.descriptionMaxLength;
      expect(PackValidators.description(max), isNull);
      expect(PackValidators.description('${max}a'), isNotNull);
    });
  });

  group('questionText', () {
    test('is required', () {
      expect(PackValidators.questionText(''), 'Write the question.');
      expect(PackValidators.questionText(' \n '), 'Write the question.');
      expect(PackValidators.questionText(null), 'Write the question.');
    });

    test('has a maximum length', () {
      final max = 'a' * PackValidators.questionMaxLength;
      expect(PackValidators.questionText(max), isNull);
      expect(PackValidators.questionText('${max}a'), isNotNull);
    });
  });

  group('optionErrors', () {
    test('four different options are fine', () {
      expect(
        PackValidators.optionErrors(<String>['A', 'B', 'C', 'D']),
        <String?>[null, null, null, null],
      );
    });

    test('empty and blank options are errors', () {
      expect(
        PackValidators.optionErrors(<String>['A', '', '  ', 'D']),
        <String?>[null, 'Fill in this option.', 'Fill in this option.', null],
      );
    });

    test('duplicates are compared trimmed and ignoring case', () {
      expect(
        PackValidators.optionErrors(<String>[
          'Cairo',
          ' cairo ',
          'Giza',
          'CAIRO',
        ]),
        <String?>[null, 'Same as option A.', null, 'Same as option A.'],
      );
    });

    test('a duplicate names the first option it repeats', () {
      expect(
        PackValidators.optionErrors(<String>['A', 'B', 'b', 'C']),
        <String?>[null, null, 'Same as option B.', null],
      );
    });

    test('an option has a maximum length', () {
      final long = 'a' * (PackValidators.optionMaxLength + 1);
      expect(
        PackValidators.optionErrors(<String>[long, 'B', 'C', 'D']).first,
        isNotNull,
      );
    });

    test('missing options count as empty', () {
      expect(PackValidators.optionErrors(<String>['A', 'B']), <String?>[
        null,
        null,
        'Fill in this option.',
        'Fill in this option.',
      ]);
    });
  });

  group('options', () {
    test('returns the first problem', () {
      expect(PackValidators.options(<String>['A', 'B', 'C', 'D']), isNull);
      expect(
        PackValidators.options(<String>['A', 'a', '', 'D']),
        'Same as option A.',
      );
    });

    test('more than four options are rejected', () {
      expect(
        PackValidators.options(<String>['A', 'B', 'C', 'D', 'E']),
        'A question has exactly 4 options.',
      );
    });
  });

  group('correctIndex', () {
    test('exactly one of the four options must be correct', () {
      for (var i = 0; i < 4; i++) {
        expect(PackValidators.correctIndex(i), isNull);
      }
      expect(PackValidators.correctIndex(null), 'Mark the correct answer.');
      expect(PackValidators.correctIndex(-1), 'Mark the correct answer.');
      expect(PackValidators.correctIndex(4), 'Mark the correct answer.');
    });
  });

  group('question', () {
    test('checks text, then options, then the correct answer', () {
      expect(
        PackValidators.question(
          text: '',
          options: const <String>['A', 'A', 'C', 'D'],
          correctIndex: 9,
        ),
        'Write the question.',
      );
      expect(
        PackValidators.question(
          text: 'Q?',
          options: const <String>['A', 'A', 'C', 'D'],
          correctIndex: 9,
        ),
        'Same as option A.',
      );
      expect(
        PackValidators.question(
          text: 'Q?',
          options: const <String>['A', 'B', 'C', 'D'],
          correctIndex: 9,
        ),
        'Mark the correct answer.',
      );
      expect(
        PackValidators.question(
          text: 'Q?',
          options: const <String>['A', 'B', 'C', 'D'],
          correctIndex: 3,
        ),
        isNull,
      );
    });

    test('packQuestion checks a stored question', () {
      expect(PackValidators.packQuestion(question(0)), isNull);
      expect(PackValidators.packQuestion(question(0, text: ' ')), isNotNull);
    });
  });

  group('questionCount', () {
    test('a pack is saved with 1 to 50 questions', () {
      expect(PackValidators.questionCount(0), 'Add at least one question.');
      expect(PackValidators.questionCount(1), isNull);
      expect(PackValidators.questionCount(50), isNull);
      expect(PackValidators.questionCount(51), isNotNull);
    });
  });

  group('pack', () {
    test('a valid pack has no error', () {
      expect(PackValidators.pack(pack()), isNull);
    });

    test('names the first invalid question', () {
      final questions = <PackQuestion>[
        question(0),
        question(1),
        question(2, options: const <String>['Yes', 'No', 'yes', 'Maybe']),
        question(3, text: ''),
      ];
      expect(
        PackValidators.pack(pack(questions: questions)),
        'Question 3: Same as option A.',
      );
    });

    test('checks the title and the number of questions', () {
      expect(PackValidators.pack(pack(title: ' ')), 'Give the pack a title.');
      expect(PackValidators.pack(pack(count: 0)), 'Add at least one question.');
    });

    test('a pack with fewer than 5 questions can still be saved', () {
      expect(PackValidators.pack(pack(count: 1)), isNull);
    });
  });

  group('playable', () {
    test('needs at least 5 questions', () {
      expect(
        PackValidators.playable(pack(count: 4)),
        'Add at least 5 questions to play this pack.',
      );
      expect(PackValidators.playable(pack()), isNull);
      expect(pack(count: 4).isPlayable, isFalse);
      expect(pack().isPlayable, isTrue);
    });

    test('an invalid question stops the pack from being played', () {
      final questions = <PackQuestion>[for (var i = 0; i < 5; i++) question(i)]
        ..[4] = question(4, options: const <String>['A', 'B', 'C', 'c']);
      final invalid = pack(questions: questions);
      expect(PackValidators.playable(invalid), isNotNull);
      expect(invalid.isPlayable, isFalse);
    });
  });

  test('optionLabel gives A to D', () {
    expect(
      <String>[for (var i = 0; i < 4; i++) optionLabel(i)],
      <String>['A', 'B', 'C', 'D'],
    );
  });
}
