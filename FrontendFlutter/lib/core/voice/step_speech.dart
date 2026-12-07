import 'voice_language.dart';

/// What is spoken for a cooking step (Docs/voice-vocabulary.json -> domains.cooking.phrases.stepSpoken).
String stepSpeech({required VoiceLanguage language, required int n, required int total, required String text}) =>
    language.code == 'bg' ? 'Стъпка $n от $total: $text' : 'Step $n of $total: $text';
