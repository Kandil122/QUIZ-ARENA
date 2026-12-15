import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/voice/command_parser.dart';
import '../../services/voice/speech_service.dart';

/// The microphone button of the main screens (B-15).
///
/// Every screen gives it the commands that it understands. The button
/// listens, finds the command in what the player said, and runs it. All
/// the screens share this one button and one command parser.
class VoiceMicButton extends StatefulWidget {
  const VoiceMicButton({required this.commands, super.key});

  /// What the player can say on this screen.
  final List<VoiceCommand> commands;

  @override
  State<VoiceMicButton> createState() => _VoiceMicButtonState();
}

class _VoiceMicButtonState extends State<VoiceMicButton> {
  bool _listening = false;
  SpeechService? _speech;

  Future<void> _onPressed() async {
    final speech = context.read<SpeechService>();
    final messenger = ScaffoldMessenger.of(context);
    _speech = speech;

    if (_listening) {
      await _stopListening();
      return;
    }
    final allowed = await speech.initialize();
    if (!mounted) return;
    if (!allowed) {
      messenger.showSnackBar(
        const SnackBar(content: Text(microphoneDeniedMessage)),
      );
      return;
    }
    setState(() => _listening = true);
    await speech.listen(_onWords);
  }

  void _onWords(String words, bool isFinal) {
    if (!mounted || !_listening) return;
    final command = findCommand(words, widget.commands);
    if (command != null) {
      unawaited(_stopListening());
      command.action();
      return;
    }
    // Wait for the final words before saying that we did not understand.
    if (isFinal) {
      unawaited(_stopListening());
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('I did not understand "$words".')));
    }
  }

  Future<void> _stopListening() async {
    await _speech?.stop();
    if (mounted) setState(() => _listening = false);
  }

  @override
  void dispose() {
    unawaited(_speech?.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey<String>('voice-commands-button'),
      onPressed: _onPressed,
      tooltip: _listening ? 'Stop listening' : 'Voice commands',
      icon: Icon(_listening ? Icons.hearing : Icons.mic_none),
    );
  }
}
