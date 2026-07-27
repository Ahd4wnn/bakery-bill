import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Microphone button that transcribes speech and hands the recognized text
/// back to the caller -- used on the Products search bar so a busy counter
/// can search hands-free.
class VoiceSearchButton extends StatefulWidget {
  const VoiceSearchButton({super.key, required this.onResult});

  final ValueChanged<String> onResult;

  @override
  State<VoiceSearchButton> createState() => _VoiceSearchButtonState();
}

class _VoiceSearchButtonState extends State<VoiceSearchButton> {
  final _speech = stt.SpeechToText();
  bool _listening = false;

  Future<void> _toggleListening() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final available = await _speech.initialize(
      // The engine can stop itself (silence timeout, error, or the OS
      // cutting it off) without ever calling onResult with finalResult --
      // without this, the mic icon stayed lit as "listening" forever until
      // manually tapped again. This is the actual source of truth for
      // whether the engine is still listening.
      onStatus: (status) {
        if ((status == 'notListening' || status == 'done') && mounted) {
          setState(() => _listening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _listening = false);
      },
    );
    if (!available) return;
    setState(() => _listening = true);
    await _speech.listen(onResult: (result) => widget.onResult(result.recognizedWords));
  }

  @override
  void dispose() {
    _speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: _listening ? 'Stop listening' : 'Voice search',
      icon: Icon(_listening ? Icons.mic : Icons.mic_none, color: _listening ? Theme.of(context).colorScheme.primary : null),
      onPressed: _toggleListening,
    );
  }
}
