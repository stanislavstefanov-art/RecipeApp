import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'platform_voice.dart';
import 'voice_ports.dart';

// One shared recognizer and one TTS engine for the whole app (V0.7). Tests override these with fakes.
final speechInputProvider = Provider<SpeechInput>((ref) {
  final input = PlatformSpeechInput();
  ref.onDispose(input.cancel);
  return input;
});

final speechOutputProvider = Provider<SpeechOutput>((ref) {
  final output = PlatformSpeechOutput();
  ref.onDispose(output.stop);
  return output;
});

final screenAwakeProvider = Provider<ScreenAwake>((ref) => const WakelockScreenAwake());
