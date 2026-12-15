import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Shown when the player did not allow the microphone.
const String microphoneDeniedMessage =
    'Allow the microphone in the phone settings to use your voice.';

/// Called with the words the player said. [isFinal] is true when the phone
/// is sure that the player finished speaking.
typedef WordsHeard = void Function(String words, bool isFinal);

/// Listens to the microphone (B-13). Owner: Member B.
///
/// The screens only know this small class, so a test can use
/// [FakeSpeechService] and no microphone is needed.
abstract class SpeechService {
  /// Gets the recogniser ready and asks for the microphone permission.
  /// Returns false when the permission is denied or the phone cannot
  /// recognise speech.
  Future<bool> initialize();

  /// Starts listening. [onWords] is called while the player speaks.
  Future<void> listen(WordsHeard onWords);

  /// Stops listening.
  Future<void> stop();
}

/// The real one, with the `speech_to_text` package.
class SpeechToTextService implements SpeechService {
  SpeechToTextService() : _speech = SpeechToText();

  final SpeechToText _speech;

  @override
  Future<bool> initialize() async {
    try {
      return await _speech.initialize();
    } catch (error) {
      debugPrint('Speech recognition failed: $error');
      return false;
    }
  }

  @override
  Future<void> listen(WordsHeard onWords) async {
    await _speech.listen(
      onResult: (result) => onWords(result.recognizedWords, result.finalResult),
    );
  }

  @override
  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (error) {
      debugPrint('Speech recognition failed: $error');
    }
  }
}

/// Has no microphone. A test calls [say] to act as the player.
class FakeSpeechService implements SpeechService {
  FakeSpeechService({this.allowed = true});

  /// False acts like a player who denied the permission.
  final bool allowed;

  /// True between [listen] and [stop].
  bool listening = false;
  WordsHeard? _onWords;

  @override
  Future<bool> initialize() async => allowed;

  @override
  Future<void> listen(WordsHeard onWords) async {
    listening = true;
    _onWords = onWords;
  }

  @override
  Future<void> stop() async {
    listening = false;
  }

  /// Acts like the player said [words] and finished speaking.
  void say(String words) {
    _onWords?.call(words, true);
  }
}
