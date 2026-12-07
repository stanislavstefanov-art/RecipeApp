import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/core/voice/cooking_commands.dart';
import 'package:recipes_flutter/core/voice/step_speech.dart';
import 'package:recipes_flutter/core/voice/voice_language.dart';

Map<String, dynamic> _vocabulary() {
  // flutter test runs with FrontendFlutter as the working directory; the shared file lives in the repo's Docs.
  final file = File('../Docs/voice-vocabulary.json');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

String _describe(CookingCommand c) => switch (c) {
      NextStep() => 'next',
      PreviousStep() => 'back',
      RepeatStep() => 'repeat',
      FirstStep() => 'first',
      ShowIngredients() => 'ingredients',
      StopTalking() => 'stop',
      GoToStep() => 'goToStep',
      Unrecognized() => 'unrecognized',
    };

void main() {
  final cooking = (_vocabulary()['testVectors'] as Map<String, dynamic>)['cooking'] as Map<String, dynamic>;
  final stepCount = cooking['stepCount'] as int;

  group('shared vectors (Docs/voice-vocabulary.json)', () {
    for (final v in (cooking['commands'] as List).cast<Map<String, dynamic>>()) {
      test('${v['lang']}: "${v['say']}" -> ${v['result']}', () {
        final command = parseCookingCommand(
          v['say'] as String,
          language: VoiceLanguage.of(v['lang'] as String),
          stepCount: stepCount,
        );
        expect(_describe(command), v['result']);
        if (v['result'] == 'goToStep') expect((command as GoToStep).step, v['step']);
      });
    }

    for (final v in (cooking['spoken'] as List).cast<Map<String, dynamic>>()) {
      test('${v['lang']}: spoken step wording', () {
        expect(
          stepSpeech(
            language: VoiceLanguage.of(v['lang'] as String),
            n: v['n'] as int,
            total: v['total'] as int,
            text: v['text'] as String,
          ),
          v['say'],
        );
      });
    }
  });

  test('the Dart vocabulary covers every phrase in the shared file, in both languages', () {
    final domain = ((_vocabulary()['domains'] as Map<String, dynamic>)['cooking'] as Map<String, dynamic>)['commands']
        as Map<String, dynamic>;
    for (final lang in ['en', 'bg']) {
      final phrases = domain[lang] as Map<String, dynamic>;
      const expected = {
        'next': 'next',
        'back': 'back',
        'repeat': 'repeat',
        'first': 'first',
        'ingredients': 'ingredients',
        'stop': 'stop',
      };
      for (final entry in expected.entries) {
        for (final phrase in (phrases[entry.key] as List).cast<String>()) {
          final command = parseCookingCommand(phrase, language: VoiceLanguage.of(lang), stepCount: 3);
          expect(_describe(command), entry.value, reason: '$lang "$phrase"');
        }
      }
      final pattern = RegExp(phrases['goToStepPattern'] as String);
      expect(pattern.hasMatch(lang == 'en' ? 'step 2' : 'стъпка 2'), isTrue);
    }
  });

  test('step number is checked against the recipe length', () {
    const en = VoiceLanguage.en;
    expect(parseCookingCommand('step 3', language: en, stepCount: 3), const GoToStep(3));
    expect(parseCookingCommand('step 4', language: en, stepCount: 3), isA<Unrecognized>());
    expect(parseCookingCommand('step 1', language: en, stepCount: 0), isA<Unrecognized>());
    expect(parseCookingCommand('step 99999999999999999999', language: en, stepCount: 3), isA<Unrecognized>());
  });

  test('unknown language codes fall back to English', () {
    expect(VoiceLanguage.of('fr'), VoiceLanguage.en);
    expect(VoiceLanguage.bg.recognizerTag, 'bg_BG');
    expect(VoiceLanguage.bg.ttsTag, 'bg-BG');
    expect(VoiceLanguage.en.recognizerTag, 'en_US');
    expect(VoiceLanguage.speechRate, 0.48);
  });
}
