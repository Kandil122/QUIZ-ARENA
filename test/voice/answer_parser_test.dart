import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/voice/answer_parser.dart';
import 'package:quiz_arena/services/voice/speech_text.dart';

const List<String> _planets = <String>['Venus', 'Mars', 'Jupiter', 'Mercury'];
const List<String> _numbers = <String>['5', '6', '7', '8'];

void main() {
  group('cleanSpeech', () {
    test('makes the text lower case and removes the signs', () {
      expect(cleanSpeech('  Option, B!  '), 'option b');
    });

    test('keeps one space between the words', () {
      expect(cleanSpeech('it   is\tParis'), 'it is paris');
    });

    test('gives an empty text for only signs', () {
      expect(cleanSpeech('?!...'), '');
    });
  });

  group('parseAnswer with a letter', () {
    test('a single letter', () {
      expect(parseAnswer('a', _planets), 0);
      expect(parseAnswer('b', _planets), 1);
      expect(parseAnswer('c', _planets), 2);
      expect(parseAnswer('d', _planets), 3);
    });

    test('a capital letter with a dot', () {
      expect(parseAnswer('B.', _planets), 1);
    });

    test('option b', () {
      expect(parseAnswer('option b', _planets), 1);
    });

    test('the answer is c', () {
      expect(parseAnswer('the answer is c', _planets), 2);
    });

    test('a letter with other words is not understood', () {
      expect(parseAnswer('letter d please', _planets), isNull);
    });

    test('how the phone writes the letters', () {
      expect(parseAnswer('bee', _planets), 1);
      expect(parseAnswer('see', _planets), 2);
      expect(parseAnswer('dee', _planets), 3);
    });
  });

  group('parseAnswer with a number', () {
    test('one, two, three, four', () {
      expect(parseAnswer('one', _planets), 0);
      expect(parseAnswer('two', _planets), 1);
      expect(parseAnswer('three', _planets), 2);
      expect(parseAnswer('four', _planets), 3);
    });

    test('the second one', () {
      expect(parseAnswer('the second', _planets), 1);
    });

    test('the number 3', () {
      expect(parseAnswer('number 3', _planets), 2);
    });
  });

  group('parseAnswer with the answer text', () {
    test('the whole answer', () {
      expect(parseAnswer('Mars', _planets), 1);
    });

    test('the answer with other words', () {
      expect(parseAnswer('I think it is jupiter', _planets), 2);
    });

    test('a part of a long answer', () {
      const options = <String>['Carbon dioxide', 'Oxygen', 'Helium', 'Neon'];
      expect(parseAnswer('carbon', options), 0);
    });

    test('an answer that is a number text wins over the number name', () {
      // The player says "7": it is the answer text, not option 7.
      expect(parseAnswer('seven', const <String>['5', 'seven', '9', '3']), 1);
      expect(parseAnswer('7', _numbers), 2);
    });
  });

  group('parseAnswer when it cannot know', () {
    test('nothing was said', () {
      expect(parseAnswer('', _planets), isNull);
      expect(parseAnswer('   ', _planets), isNull);
    });

    test('a phrase that is not an answer', () {
      expect(parseAnswer('what is the time', _planets), isNull);
    });

    test('two answers in one phrase', () {
      expect(parseAnswer('venus or mars', _planets), isNull);
    });

    test('only filler words', () {
      expect(parseAnswer('the answer is', _planets), isNull);
    });
  });
}
