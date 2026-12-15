/// Cleans what the player said so it is easy to compare (B-13).
///
/// It makes everything lower case, changes every sign (comma, dot, ...) to
/// a space, and keeps one space between the words.
String cleanSpeech(String text) {
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    final isLetter = char.compareTo('a') >= 0 && char.compareTo('z') <= 0;
    final isDigit = char.compareTo('0') >= 0 && char.compareTo('9') <= 0;
    if (isLetter || isDigit) {
      buffer.write(char);
    } else {
      buffer.write(' ');
    }
  }
  final words = buffer.toString().split(' ');
  final kept = <String>[];
  for (final word in words) {
    if (word.isNotEmpty) kept.add(word);
  }
  return kept.join(' ');
}
