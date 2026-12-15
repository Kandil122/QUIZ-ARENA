import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/voice/answer_parser.dart';
import '../../services/voice/command_parser.dart';
import '../../services/voice/speech_service.dart';
import '../../services/voice/tts_service.dart';
import 'game_view_model.dart';

/// Shown when the player said something that is not an answer.
const String notUnderstoodMessage = 'I did not understand. Say A, B, C or D.';

const List<String> _letters = <String>['A', 'B', 'C', 'D'];

/// The voice of the Question screen: it reads the question aloud (B-12)
/// and listens to the answer (B-13).
///
/// It is provided next to [GameViewModel], so a rotation keeps it. It
/// watches the game: a new question is read by itself when [autoRead] is
/// on, and the reading stops when the player answers or leaves.
class QuestionVoice extends ChangeNotifier {
  QuestionVoice({
    required this._tts,
    required this._speech,
    required this._game,
    required this.autoRead,
  }) {
    _commands = <VoiceCommand>[
      VoiceCommand(
        phrases: const <String>['fifty fifty', '50 50'],
        action: _game.useFiftyFifty,
      ),
      VoiceCommand(phrases: const <String>['skip'], action: _game.skip),
      VoiceCommand(
        phrases: const <String>['repeat', 'read again'],
        action: () => unawaited(readAloud()),
      ),
    ];
    _game.addListener(_onGameChanged);
    _onGameChanged();
  }

  final TtsService _tts;
  final SpeechService _speech;
  final GameViewModel _game;

  /// True when "Voice questions" is on in the settings.
  final bool autoRead;

  late final List<VoiceCommand> _commands;
  String? _lastQuestion;
  bool _listening = false;
  bool _disposed = false;
  String? _message;

  /// True while the microphone is listening.
  bool get isListening => _listening;

  /// A short help line for the player, or null.
  String? get message => _message;

  // ----- Reading -----

  /// Reads the question and its options aloud.
  Future<void> readAloud() async {
    if (_game.loadState != GameLoadState.ready) return;
    await _stopListening();
    await _tts.speak(_textToRead());
  }

  String _textToRead() {
    final question = _game.current;
    final parts = <String>[question.text];
    for (var i = 0; i < question.options.length; i++) {
      // The options that 50/50 removed are not read.
      if (_game.statusOf(i) == OptionStatus.removed) continue;
      parts.add('${_letters[i]}. ${question.options[i]}');
    }
    return parts.join('. ');
  }

  // The game changed: read a new question, or stop reading.
  void _onGameChanged() {
    if (_game.loadState != GameLoadState.ready) return;
    if (_game.isHandOff) return;
    if (_game.answered) {
      unawaited(_tts.stop());
      return;
    }
    final question =
        '${_game.playerName}|${_game.questionNumber}|${_game.current.id}';
    if (question == _lastQuestion) return;
    _lastQuestion = question;
    if (autoRead) unawaited(readAloud());
  }

  // ----- Listening -----

  /// Starts listening, or stops if it is already listening.
  Future<void> listen() async {
    if (_listening) {
      await _stopListening();
      return;
    }
    await _tts.stop();
    final allowed = await _speech.initialize();
    if (_disposed) return;
    if (!allowed) {
      _message = microphoneDeniedMessage;
      _notify();
      return;
    }
    _listening = true;
    _message = null;
    _notify();
    await _speech.listen(_onWords);
  }

  void _onWords(String words, bool isFinal) {
    if (!_listening) return;

    // "fifty fifty", "skip" or "repeat".
    final command = findCommand(words, _commands);
    if (command != null) {
      unawaited(_stopListening());
      command.action();
      return;
    }

    // "A", "option b" or the answer text.
    final index = parseAnswer(words, _game.current.options);
    if (index != null && _game.statusOf(index) != OptionStatus.removed) {
      unawaited(_stopListening());
      _game.selectOption(index);
      return;
    }

    // Wait for the final words before saying that we did not understand.
    if (isFinal) {
      unawaited(_stopListening());
      _message = notUnderstoodMessage;
      _notify();
    }
  }

  Future<void> _stopListening() async {
    final wasListening = _listening;
    _listening = false;
    await _speech.stop();
    if (wasListening) _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _game.removeListener(_onGameChanged);
    unawaited(_tts.stop());
    unawaited(_speech.stop());
    super.dispose();
  }
}
