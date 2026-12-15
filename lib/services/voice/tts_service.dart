import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads text aloud (B-12). Owner: Member B.
///
/// The screens only know this small class, so a test can use
/// [FakeTtsService] and no sound is needed.
abstract class TtsService {
  /// Starts reading [text]. Anything that was being read stops first.
  Future<void> speak(String text);

  /// Stops reading.
  Future<void> stop();
}

/// The real one, with the phone's text-to-speech.
class FlutterTtsService implements TtsService {
  FlutterTtsService() : _tts = FlutterTts();

  final FlutterTts _tts;

  @override
  Future<void> speak(String text) async {
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (error) {
      // A phone with no voice installed must not crash the game.
      debugPrint('Text-to-speech failed: $error');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (error) {
      debugPrint('Text-to-speech failed: $error');
    }
  }
}

/// Makes no sound. It remembers what it was asked, so tests can check it.
class FakeTtsService implements TtsService {
  /// Everything that was read, in order.
  final List<String> spoken = <String>[];

  /// How many times [stop] was called.
  int stopCount = 0;

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }
}
