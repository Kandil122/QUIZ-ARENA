import 'speech_text.dart';

/// Words that do not help to find the answer, like "the answer is".
const List<String> _fillerWords = <String>[
  'option',
  'answer',
  'letter',
  'number',
  'choice',
  'the',
  'is',
  'its',
  'it',
  'i',
  'say',
  'choose',
  'pick',
  'select',
  'my',
  'final',
];

/// The words that mean one option. The index 0 is A, 3 is D.
const List<List<String>> _optionNames = <List<String>>[
  <String>['a', 'one', '1', 'first'],
  <String>['b', 'be', 'bee', 'two', '2', 'second'],
  <String>['c', 'see', 'sea', 'three', '3', 'third'],
  <String>['d', 'dee', 'four', '4', 'fourth'],
];

/// B-13.1: finds which answer option the player said.
///
/// It returns 0 to 3 (A to D), or null when nothing matches. The player
/// can say the whole answer ("paris"), a letter ("b", "option b"), or a
/// number ("two", "the second one").
int? parseAnswer(String spoken, List<String> options) {
  final words = cleanSpeech(spoken);
  if (words.isEmpty) return null;

  // 1. The whole answer text, like "paris".
  for (var i = 0; i < options.length; i++) {
    if (cleanSpeech(options[i]) == words) return i;
  }

  // 2. A letter or a number, like "option b".
  final fromName = _indexFromName(words);
  if (fromName != null) return fromName;

  // 3. A part of the answer text, like "it is paris".
  return _indexFromText(words, options);
}

int? _indexFromName(String words) {
  final important = <String>[];
  for (final word in words.split(' ')) {
    if (!_fillerWords.contains(word)) important.add(word);
  }
  if (important.length != 1) return null;
  for (var i = 0; i < _optionNames.length; i++) {
    if (_optionNames[i].contains(important.first)) return i;
  }
  return null;
}

int? _indexFromText(String words, List<String> options) {
  int? found;
  for (var i = 0; i < options.length; i++) {
    final option = cleanSpeech(options[i]);
    if (option.isEmpty) continue;
    final saidTheOption = ' $words '.contains(' $option ');
    final saidPartOfIt = words.length >= 4 && option.contains(words);
    if (saidTheOption || saidPartOfIt) {
      // Two options match, so we cannot be sure.
      if (found != null) return null;
      found = i;
    }
  }
  return found;
}
