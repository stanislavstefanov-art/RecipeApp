import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/voice/dictation_button.dart';
import '../providers/recipe_edit_providers.dart';

class NewRecipeScreen extends ConsumerStatefulWidget {
  const NewRecipeScreen({super.key});

  @override
  ConsumerState<NewRecipeScreen> createState() => _NewRecipeScreenState();
}

class _NewRecipeScreenState extends ConsumerState<NewRecipeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  int _type = 1;
  int _origin = 1;
  int? _difficulty;
  bool _noHousehold = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    final editor = ref.read(recipeEditorProvider);
    final household = await editor.defaultHouseholdId();
    if (household == null) {
      setState(() => _noHousehold = true);
      return;
    }
    final id = await editor.createRecipe(
      name: _name.text.trim(),
      householdId: household,
      recipeType: _type,
      origin: _origin,
      difficultyLevel: _difficulty,
    );
    ref.read(editSyncSchedulerProvider).noteEdit();
    if (mounted) context.go('/recipes/$id');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.newRecipeTitle)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const Key('new-recipe-name'),
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: l10n.newRecipeName, suffixIcon: DictationButton(controller: _name)),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? l10n.validationRequired
                  : (v.trim().length > 200 ? l10n.validationMaxLength(200) : null),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              key: const Key('new-recipe-type'),
              initialValue: _type,
              decoration: InputDecoration(labelText: l10n.recipesType),
              items: [for (final v in [1, 2, 3]) DropdownMenuItem(value: v, child: Text(l10n.enumsRecipeType('v$v')))],
              onChanged: (v) => setState(() => _type = v!),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              key: const Key('new-recipe-origin'),
              initialValue: _origin,
              decoration: InputDecoration(labelText: l10n.recipesOrigin),
              items: [for (final v in [1, 2, 3]) DropdownMenuItem(value: v, child: Text(l10n.enumsRecipeOrigin('v$v')))],
              onChanged: (v) => setState(() => _origin = v!),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int?>(
              key: const Key('new-recipe-difficulty'),
              initialValue: _difficulty,
              decoration: InputDecoration(labelText: l10n.recipesDifficulty),
              items: [
                DropdownMenuItem(value: null, child: Text(l10n.commonNotSet)),
                for (final v in [1, 2, 3]) DropdownMenuItem(value: v, child: Text(l10n.enumsDifficulty('v$v'))),
              ],
              onChanged: (v) => setState(() => _difficulty = v),
            ),
            if (_noHousehold) ...[
              const SizedBox(height: 16),
              Text(l10n.newRecipeNeedsSync, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('new-recipe-create'),
              onPressed: _create,
              child: Text(l10n.newRecipeCreate),
            ),
          ],
        ),
      ),
    );
  }
}
