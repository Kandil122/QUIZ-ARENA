import 'package:flutter/foundation.dart' show VoidCallback;

import 'speech_text.dart';

/// One thing the player can say on a screen, and what it does (B-15).
class VoiceCommand {
  const VoiceCommand({required this.phrases, required this.action});

  /// The different ways to say it, like ['play solo', 'solo'].
  final List<String> phrases;

  /// What happens when the player says one of the [phrases].
  final VoidCallback action;
}

/// Finds the command that the player said, or null when there is none.
///
/// A command matches when the player said one of its phrases. A short
/// part of a phrase also matches ("video games" for "Entertainment: Video
/// Games"), so the player does not need to say the full name.
VoiceCommand? findCommand(String spoken, List<VoiceCommand> commands) {
  final words = cleanSpeech(spoken);
  if (words.isEmpty) return null;
  for (final command in commands) {
    for (final phrase in command.phrases) {
      final clean = cleanSpeech(phrase);
      if (clean.isEmpty) continue;
      final saidThePhrase = ' $words '.contains(' $clean ');
      final saidPartOfIt = words.length >= 4 && clean.contains(words);
      if (saidThePhrase || saidPartOfIt) return command;
    }
  }
  return null;
}
