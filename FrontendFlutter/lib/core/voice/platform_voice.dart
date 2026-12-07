import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'voice_language.dart';
import 'voice_ports.dart';

/// The thin wrapper over the platform recognizer. Nothing here is unit-tested (it needs a device); everything the
/// app decides lives in the pure core and in widgets that take the [SpeechInput] port.
class PlatformSpeechInput implements SpeechInput {
  PlatformSpeechInput([SpeechToText? engine]) : _engine = engine ?? SpeechToText();

  final SpeechToText _engine;
  bool _ready = false;
  bool _active = false;
  String _lastWords = '';
  void Function(String text, bool isFinal)? _onResult;

  @override
  Future<bool> listen({
    required void Function(String text, bool isFinal) onResult,
    required VoiceLanguage language,
    Duration listenFor = const Duration(seconds: 20),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    if (_active) return false; // V0.7: one session at a time
    try {
      // Initialised once and reused; the first call asks for the microphone (V1: lazy permission).
      if (!_ready) {
        _ready = await _engine.initialize(onStatus: _onStatus, onError: (_) => _finish(''));
      }
      if (!_ready) return false;

      _active = true;
      _lastWords = '';
      _onResult = onResult;
      await _engine.listen(
        onResult: _onSpeech,
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          localeId: await _localeFor(language),
          listenFor: listenFor,
          pauseFor: pauseFor,
        ),
      );
      return true;
    } catch (_) {
      _active = false;
      _onResult = null;
      return false;
    }
  }

  /// Uses the language's recognizer when the device has it; otherwise the device default (V0.2).
  Future<String?> _localeFor(VoiceLanguage language) async {
    final locales = await _engine.locales();
    for (final l in locales) {
      if (l.localeId.replaceAll('-', '_') == language.recognizerTag) return l.localeId;
    }
    return null;
  }

  void _onSpeech(SpeechRecognitionResult result) {
    _lastWords = result.recognizedWords;
    if (result.finalResult) {
      _finish(result.recognizedWords);
    } else {
      _onResult?.call(result.recognizedWords, false);
    }
  }

  void _onStatus(String status) {
    // The engine reports "done" even when it never produced a final result (silence, timeout): close the session.
    if (status == 'done' || status == 'notListening') _finish(_lastWords);
  }

  void _finish(String text) {
    final callback = _onResult;
    if (!_active || callback == null) return;
    _active = false;
    _onResult = null;
    callback(text, true);
  }

  @override
  Future<void> stop() async {
    try {
      await _engine.stop();
    } catch (_) {}
    _finish(_lastWords);
  }

  @override
  Future<void> cancel() async {
    _active = false;
    _onResult = null;
    try {
      await _engine.cancel();
    } catch (_) {}
  }
}

class PlatformSpeechOutput implements SpeechOutput {
  PlatformSpeechOutput([FlutterTts? tts]) : _tts = tts ?? FlutterTts() {
    _tts.setCompletionHandler(() {
      if (_expectedCancels == 0) _speaking.value = false;
    });
    _tts.setCancelHandler(() {
      // Replacing or stopping speech makes the engine report a cancel for the old utterance: ignore those.
      if (_expectedCancels > 0) {
        _expectedCancels--;
      } else {
        _speaking.value = false;
      }
    });
    _tts.setErrorHandler((_) {
      _expectedCancels = 0;
      _speaking.value = false;
    });
  }

  final FlutterTts _tts;
  final ValueNotifier<bool> _speaking = ValueNotifier(false);
  int _expectedCancels = 0;

  @override
  ValueListenable<bool> get speaking => _speaking;

  @override
  Future<bool> speak(String text, VoiceLanguage language) async {
    try {
      if (_speaking.value) {
        _expectedCancels++;
        await _tts.stop();
      }
      await _tts.setLanguage(language.ttsTag); // if the voice is missing the device default speaks
      await _tts.setSpeechRate(VoiceLanguage.speechRate);
      _speaking.value = true;
      final started = await _tts.speak(text);
      if (started != 1) {
        _speaking.value = false;
        return false;
      }
      return true;
    } catch (_) {
      _expectedCancels = 0;
      _speaking.value = false;
      return false;
    }
  }

  @override
  Future<void> stop() async {
    final wasSpeaking = _speaking.value;
    _speaking.value = false;
    if (!wasSpeaking) return;
    _expectedCancels++;
    try {
      await _tts.stop();
    } catch (_) {
      _expectedCancels = 0;
    }
  }
}

class WakelockScreenAwake implements ScreenAwake {
  const WakelockScreenAwake();

  @override
  Future<void> enable() async {
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }

  @override
  Future<void> disable() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }
}
