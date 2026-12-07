import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/db/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/voice/cooking_commands.dart';
import '../../../core/voice/listening_dialog.dart';
import '../../../core/voice/step_speech.dart';
import '../../../core/voice/voice_language.dart';
import '../../../core/voice/voice_ports.dart';
import '../../../core/voice/voice_providers.dart';
import '../../cooking_log/widgets/cooking_history.dart';
import '../../recipes/data/recipes_repository.dart';
import '../../recipes/providers/recipes_providers.dart';

/// Hands-busy cooking: one big step at a time, optional read-aloud, voice commands, screen kept on.
/// Works offline (the recipe is already on the phone). See Docs/specs/FL-4-cooking-mode-and-voice.md.
class CookingScreen extends ConsumerStatefulWidget {
  const CookingScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  ConsumerState<CookingScreen> createState() => _CookingScreenState();
}

class _CookingScreenState extends ConsumerState<CookingScreen> with WidgetsBindingObserver {
  // Resolved eagerly in initState: `ref` must not be used while the screen is being torn down, and a lazy field
  // that was never touched would first be read inside dispose().
  late final SpeechOutput _output;
  late final SpeechInput _input;
  late final ScreenAwake _awake;

  int _index = 0;
  bool _announcedFirstStep = false;

  @override
  void initState() {
    super.initState();
    _output = ref.read(speechOutputProvider);
    _input = ref.read(speechInputProvider);
    _awake = ref.read(screenAwakeProvider);
    WidgetsBinding.instance.addObserver(this);
    _awake.enable();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _input.cancel();
    _output.stop();
    _awake.disable();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // V0.5: nothing keeps talking once the app leaves the foreground (the recognizer ends itself there).
    if (state != AppLifecycleState.resumed) _output.stop();
  }

  VoiceLanguage get _language => VoiceLanguage.of(Localizations.localeOf(context).languageCode);

  int _clamped(int stepCount) => stepCount == 0 ? 0 : _index.clamp(0, stepCount - 1);

  void _notify(String message) {
    if (!mounted) return;
    // Floating and lifted above the Back/Next row: a bottom-docked snackbar would cover the buttons for its whole
    // duration, which is the worst moment to block them in a kitchen.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 112),
      ));
  }

  Future<void> _speakCurrent(List<StepRow> steps) async {
    if (steps.isEmpty) return;
    final i = _clamped(steps.length);
    final text = stepSpeech(language: _language, n: i + 1, total: steps.length, text: steps[i].instruction);
    final failedLine = AppLocalizations.of(context).voiceReadFailed;
    final ok = await _output.speak(text, _language);
    if (!ok) _notify(failedLine);
  }

  Future<void> _goTo(int index, List<StepRow> steps) async {
    await _output.stop();
    if (!mounted) return;
    setState(() => _index = index.clamp(0, steps.length - 1));
    if (ref.read(settingsProvider).cookingReadAloud) await _speakCurrent(steps);
  }

  /// The last step is done: offer to log it in the cooking history, then leave cooking mode either way.
  Future<void> _finish(RecipeDetail detail) async {
    await _output.stop();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final loggedLine = AppLocalizations.of(context).cookedLogged;
    final logged = await logCooked(
      context,
      ref,
      recipeId: detail.recipe.id,
      recipeName: detail.recipe.name,
      servings: detail.recipe.mealsPerCook * 2,
    );
    if (logged) messenger.showSnackBar(SnackBar(content: Text(loggedLine)));
    navigator.maybePop();
  }

  Future<void> _toggleSpeaking(List<StepRow> steps) async {
    if (_output.speaking.value) {
      await _output.stop();
    } else {
      await _speakCurrent(steps);
    }
  }

  Future<void> _listen(RecipeDetail detail) async {
    final l10n = AppLocalizations.of(context);
    final steps = detail.steps;
    await _output.stop(); // the microphone must not hear the phone talking
    if (!mounted) return;
    final result = await listenOnce(context, speech: _input, language: _language);
    if (!mounted) return;

    switch (result) {
      case ListenCancelled():
        return;
      case ListenUnavailable():
        _notify(l10n.voiceUnavailable);
      case Heard(:final text):
        final command = parseCookingCommand(text, language: _language, stepCount: steps.length);
        final i = _clamped(steps.length);
        switch (command) {
          case NextStep():
            if (i < steps.length - 1) await _goTo(i + 1, steps);
          case PreviousStep():
            if (i > 0) await _goTo(i - 1, steps);
          case FirstStep():
            await _goTo(0, steps);
          case GoToStep(:final step):
            await _goTo(step - 1, steps);
          case RepeatStep():
            await _speakCurrent(steps);
          case ShowIngredients():
            await _showIngredients(detail);
          case StopTalking():
            await _output.stop();
          case Unrecognized():
            _notify(l10n.voiceNotUnderstood);
        }
    }
  }

  Future<void> _showIngredients(RecipeDetail detail) {
    final l10n = AppLocalizations.of(context);
    final quantity = NumberFormat.decimalPattern(Localizations.localeOf(context).toLanguageTag());
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          key: const Key('cook-ingredients-sheet'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(l10n.recipesIngredients, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (detail.ingredients.isEmpty) Text(l10n.recipesNoIngredients),
            for (final i in detail.ingredients)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${i.name} — ${quantity.format(i.quantity)} ${i.unit}'.trimRight()),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final detail = ref.watch(recipeDetailProvider(widget.recipeId));

    // With "read each step aloud" on, the first step is read as soon as the recipe has loaded.
    ref.listen(recipeDetailProvider(widget.recipeId), (_, next) {
      final d = next.value;
      if (d == null || d.steps.isEmpty || _announcedFirstStep) return;
      _announcedFirstStep = true;
      if (ref.read(settingsProvider).cookingReadAloud) _speakCurrent(d.steps);
    });

    final loaded = detail.value;
    final steps = loaded?.steps ?? const <StepRow>[];
    final i = _clamped(steps.length);

    return Scaffold(
      appBar: AppBar(
        title: Text(loaded?.recipe.name ?? l10n.recipesTitle),
        actions: [
          if (loaded != null)
            IconButton(
              key: const Key('cook-ingredients'),
              icon: const Icon(Icons.list_alt),
              tooltip: l10n.recipesIngredients,
              onPressed: () => _showIngredients(loaded),
            ),
        ],
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
        data: (d) {
          if (d == null) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.recipesNotFound)));
          }
          if (steps.isEmpty) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.cookNoSteps)));
          }
          final last = i == steps.length - 1;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(key: const Key('cook-progress'), value: (i + 1) / steps.length),
                  const SizedBox(height: 16),
                  Text(
                    l10n.cookStepOf(i + 1, steps.length),
                    key: const Key('cook-step-label'),
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Text(
                          steps[i].instruction,
                          key: const Key('cook-step-text'),
                          style: theme.textTheme.headlineMedium,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: _output.speaking,
                    builder: (context, speaking, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      IconButton.filledTonal(
                        key: const Key('cook-speak'),
                        iconSize: 36,
                        icon: Icon(speaking ? Icons.stop : Icons.volume_up),
                        tooltip: speaking ? l10n.cookStopReading : l10n.cookReadAloud,
                        onPressed: () => _toggleSpeaking(steps),
                      ),
                      const SizedBox(width: 24),
                      IconButton.filledTonal(
                        key: const Key('cook-mic'),
                        iconSize: 36,
                        icon: const Icon(Icons.mic),
                        tooltip: l10n.cookVoiceCommand,
                        onPressed: () => _listen(d),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('cook-back'),
                        onPressed: i == 0 ? null : () => _goTo(i - 1, steps),
                        child: Padding(padding: const EdgeInsets.all(12), child: Text(l10n.cookBack)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        key: Key(last ? 'cook-finish' : 'cook-next'),
                        onPressed: last ? () => _finish(d) : () => _goTo(i + 1, steps),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(last ? l10n.cookFinish : l10n.cookNext),
                        ),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
