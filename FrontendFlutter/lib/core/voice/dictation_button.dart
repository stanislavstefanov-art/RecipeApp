import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import 'listening_dialog.dart';
import 'voice_language.dart';
import 'voice_providers.dart';

/// A mic button for a text field (V1). Fills the field verbatim: it appends what was heard, parses nothing and saves
/// nothing. The language is the app's UI language.
class DictationButton extends ConsumerWidget {
  const DictationButton({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      icon: const Icon(Icons.mic),
      tooltip: l10n.voiceDictate,
      onPressed: () async {
        final messenger = ScaffoldMessenger.of(context);
        final language = VoiceLanguage.of(Localizations.localeOf(context).languageCode);
        final result = await listenOnce(context, speech: ref.read(speechInputProvider), language: language);
        switch (result) {
          case Heard(:final text) when text.trim().isNotEmpty:
            final current = controller.text;
            final joined = current.trim().isEmpty ? text.trim() : '${current.trimRight()} ${text.trim()}';
            controller.value = TextEditingValue(text: joined, selection: TextSelection.collapsed(offset: joined.length));
          case ListenUnavailable():
            messenger.showSnackBar(SnackBar(content: Text(l10n.voiceUnavailable)));
          case Heard() || ListenCancelled():
            break;
        }
      },
    );
  }
}
