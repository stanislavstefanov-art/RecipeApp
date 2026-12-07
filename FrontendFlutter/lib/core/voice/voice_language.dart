/// Language tags for the platform recognizer and TextToSpeech, taken from the app's in-app language (never the
/// device's). Docs/VOICE-REQUIREMENTS.md V0.2: `bg` and `en` only; anything else falls back to English.
class VoiceLanguage {
  const VoiceLanguage._(this.code, this.recognizerTag, this.ttsTag);

  static const en = VoiceLanguage._('en', 'en_US', 'en-US');
  static const bg = VoiceLanguage._('bg', 'bg_BG', 'bg-BG');

  /// Speech rate for TTS (V2).
  static const speechRate = 0.48;

  final String code;
  final String recognizerTag;
  final String ttsTag;

  static VoiceLanguage of(String languageCode) => languageCode == 'bg' ? bg : en;
}
