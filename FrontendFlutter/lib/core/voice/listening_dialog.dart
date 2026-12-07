import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'voice_language.dart';
import 'voice_ports.dart';

sealed class ListenResult {
  const ListenResult();
}

/// The recognizer finished. [text] may be empty (silence, nothing recognised).
class Heard extends ListenResult {
  const Heard(this.text);
  final String text;
}

class ListenCancelled extends ListenResult {
  const ListenCancelled();
}

/// No microphone permission, no recognizer on the device, or the recognizer failed to start (V0.6: show one plain line).
class ListenUnavailable extends ListenResult {
  const ListenUnavailable();
}

bool _sessionOpen = false;

/// The one shared "Listening…" dialog (V1): live partial text, Cancel, closes itself on the final result.
/// A second call while one is open returns [ListenCancelled] straight away (V0.7: double taps).
Future<ListenResult> listenOnce(
  BuildContext context, {
  required SpeechInput speech,
  required VoiceLanguage language,
}) async {
  if (_sessionOpen) return const ListenCancelled();
  _sessionOpen = true;
  try {
    final result = await showDialog<ListenResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ListeningDialog(speech: speech, language: language),
    );
    return result ?? const ListenCancelled();
  } finally {
    _sessionOpen = false;
  }
}

class _ListeningDialog extends StatefulWidget {
  const _ListeningDialog({required this.speech, required this.language});

  final SpeechInput speech;
  final VoiceLanguage language;

  @override
  State<_ListeningDialog> createState() => _ListeningDialogState();
}

class _ListeningDialogState extends State<_ListeningDialog> {
  String _heard = '';
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final started = await widget.speech.listen(
      language: widget.language,
      onResult: (text, isFinal) {
        if (_done || !mounted) return;
        if (isFinal) return _finish(Heard(text));
        setState(() => _heard = text);
      },
    );
    if (!started) _finish(const ListenUnavailable());
  }

  void _finish(ListenResult result) {
    if (_done) return;
    _done = true;
    if (mounted) Navigator.of(context).pop(result);
  }

  @override
  void dispose() {
    // Closed from outside (route removed): never leave the microphone open.
    if (!_done) widget.speech.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const Key('listening-dialog'),
      title: Row(children: [
        const Icon(Icons.mic),
        const SizedBox(width: 12),
        Expanded(child: Text(l10n.voiceListening)),
      ]),
      content: Text(_heard.isEmpty ? ' ' : _heard, key: const Key('listening-text')),
      actions: [
        TextButton(
          key: const Key('listening-cancel'),
          onPressed: () {
            widget.speech.cancel();
            _finish(const ListenCancelled());
          },
          child: Text(l10n.commonCancel),
        ),
      ],
    );
  }
}
