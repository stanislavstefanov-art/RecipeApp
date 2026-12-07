import 'package:flutter/foundation.dart';

import 'voice_language.dart';

/// Platform speech recognition (Docs/VOICE-REQUIREMENTS.md V1, V0.1, V0.7). One shared instance.
abstract class SpeechInput {
  /// Starts one listening session. Returns false when the microphone is denied, no recognizer exists, or another
  /// session is already active. [onResult] gets partial text as it settles and one final call (possibly empty).
  Future<bool> listen({
    required void Function(String text, bool isFinal) onResult,
    required VoiceLanguage language,
    Duration listenFor = const Duration(seconds: 20),
    Duration pauseFor = const Duration(seconds: 3),
  });

  /// Finishes and delivers what was heard.
  Future<void> stop();

  /// Discards.
  Future<void> cancel();
}

/// Platform text-to-speech (V2, V0.5).
abstract class SpeechOutput {
  /// True from the moment speech starts until it ends, is stopped, or fails.
  ValueListenable<bool> get speaking;

  /// Stops anything already being spoken, then speaks. Returns false if it could not (V0.6).
  Future<bool> speak(String text, VoiceLanguage language);

  Future<void> stop();
}

/// Keeps the screen on while cooking.
abstract class ScreenAwake {
  Future<void> enable();
  Future<void> disable();
}
