import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:recipes_flutter/core/voice/voice_language.dart';
import 'package:recipes_flutter/core/voice/voice_ports.dart';
import 'package:recipes_flutter/core/voice/voice_providers.dart';

class FakeSpeechInput implements SpeechInput {
  /// What `listen` returns; false simulates a denied microphone or a missing recognizer.
  bool available = true;
  int listens = 0;
  int cancels = 0;
  VoiceLanguage? lastLanguage;
  void Function(String text, bool isFinal)? _onResult;

  bool get isListening => _onResult != null;

  @override
  Future<bool> listen({
    required void Function(String text, bool isFinal) onResult,
    required VoiceLanguage language,
    Duration listenFor = const Duration(seconds: 20),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    if (!available || _onResult != null) return false;
    listens++;
    lastLanguage = language;
    _onResult = onResult;
    return true;
  }

  /// Delivers a recognizer result; a final one ends the session.
  void emit(String text, {bool isFinal = true}) {
    final callback = _onResult;
    if (isFinal) _onResult = null;
    callback?.call(text, isFinal);
  }

  @override
  Future<void> stop() async => emit('', isFinal: true);

  @override
  Future<void> cancel() async {
    cancels++;
    _onResult = null;
  }
}

class FakeSpeechOutput implements SpeechOutput {
  final ValueNotifier<bool> _speaking = ValueNotifier(false);
  final List<String> spoken = [];
  final List<VoiceLanguage> languages = [];
  int stops = 0;

  /// Makes `speak` fail, like a missing TTS engine.
  bool fail = false;

  @override
  ValueListenable<bool> get speaking => _speaking;

  @override
  Future<bool> speak(String text, VoiceLanguage language) async {
    if (fail) return false;
    spoken.add(text);
    languages.add(language);
    _speaking.value = true;
    return true;
  }

  /// The engine finished the utterance by itself.
  void finish() => _speaking.value = false;

  @override
  Future<void> stop() async {
    stops++;
    _speaking.value = false;
  }
}

class FakeScreenAwake implements ScreenAwake {
  bool on = false;
  int enables = 0;
  int disables = 0;

  @override
  Future<void> enable() async {
    on = true;
    enables++;
  }

  @override
  Future<void> disable() async {
    on = false;
    disables++;
  }
}

class FakeVoice {
  final input = FakeSpeechInput();
  final output = FakeSpeechOutput();
  final awake = FakeScreenAwake();

  List<Override> get overrides => [
        speechInputProvider.overrideWithValue(input),
        speechOutputProvider.overrideWithValue(output),
        screenAwakeProvider.overrideWithValue(awake),
      ];
}
