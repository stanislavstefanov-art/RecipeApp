import 'voice_language.dart';

/// What the cook said, as far as cooking mode is concerned. Pure (no platform imports): Docs/VOICE-REQUIREMENTS.md V0.3.
sealed class CookingCommand {
  const CookingCommand();
}

class NextStep extends CookingCommand {
  const NextStep();
}

class PreviousStep extends CookingCommand {
  const PreviousStep();
}

class RepeatStep extends CookingCommand {
  const RepeatStep();
}

class FirstStep extends CookingCommand {
  const FirstStep();
}

class ShowIngredients extends CookingCommand {
  const ShowIngredients();
}

class StopTalking extends CookingCommand {
  const StopTalking();
}

/// One-based step number, already checked to exist in the recipe.
class GoToStep extends CookingCommand {
  const GoToStep(this.step);
  final int step;

  @override
  bool operator ==(Object other) => other is GoToStep && other.step == step;

  @override
  int get hashCode => step.hashCode;
}

class Unrecognized extends CookingCommand {
  const Unrecognized();
}

class _Vocabulary {
  const _Vocabulary({
    required this.next,
    required this.back,
    required this.repeat,
    required this.first,
    required this.ingredients,
    required this.stop,
    required this.goToStep,
    required this.politeSuffix,
  });

  final List<String> next;
  final List<String> back;
  final List<String> repeat;
  final List<String> first;
  final List<String> ingredients;
  final List<String> stop;
  final RegExp goToStep;
  final String politeSuffix;
}

// Mirrors Docs/voice-vocabulary.json -> domains.cooking (a test runs that file's vectors against this).
final _vocabulary = {
  'en': _Vocabulary(
    next: const ['next', 'next step', 'go next', 'continue'],
    back: const ['back', 'previous', 'previous step', 'go back'],
    repeat: const ['repeat', 'again', 'say again', 'read again', 'read it again'],
    first: const ['start over', 'first step', 'restart'],
    ingredients: const ['ingredients', 'show ingredients'],
    stop: const ['stop', 'be quiet', 'quiet'],
    goToStep: RegExp(r'^(?:go to )?step (\d+)$'),
    politeSuffix: 'please',
  ),
  'bg': _Vocabulary(
    next: const ['напред', 'следваща', 'следваща стъпка', 'следващата стъпка', 'продължи'],
    back: const ['назад', 'предишна', 'предишна стъпка', 'предишната стъпка'],
    repeat: const ['повтори', 'пак', 'прочети пак', 'прочети отново'],
    first: const ['от началото', 'първа стъпка'],
    ingredients: const ['съставки', 'съставките', 'покажи съставките'],
    stop: const ['стоп', 'спри', 'мълчи'],
    goToStep: RegExp(r'^(?:отиди на )?стъпка (\d+)$'),
    politeSuffix: 'моля',
  ),
};

/// Lower-case, drop punctuation, collapse spaces. Letters (any script) and digits are kept.
String _normalize(String spoken) => spoken
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Interprets one spoken utterance. The whole utterance must be a known phrase (no substring matching, no guessing);
/// "step N" is only accepted when 1 <= N <= [stepCount].
CookingCommand parseCookingCommand(String spoken, {required VoiceLanguage language, required int stepCount}) {
  final vocab = _vocabulary[language.code]!;
  var text = _normalize(spoken);
  final suffix = ' ${vocab.politeSuffix}';
  if (text.endsWith(suffix)) text = text.substring(0, text.length - suffix.length).trim();
  if (text.isEmpty) return const Unrecognized();

  if (vocab.next.contains(text)) return const NextStep();
  if (vocab.back.contains(text)) return const PreviousStep();
  if (vocab.repeat.contains(text)) return const RepeatStep();
  if (vocab.first.contains(text)) return const FirstStep();
  if (vocab.ingredients.contains(text)) return const ShowIngredients();
  if (vocab.stop.contains(text)) return const StopTalking();

  final step = vocab.goToStep.firstMatch(text);
  if (step != null) {
    final n = int.tryParse(step.group(1)!);
    if (n != null && n >= 1 && n <= stepCount) return GoToStep(n);
  }
  return const Unrecognized();
}
