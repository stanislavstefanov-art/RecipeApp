import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exceptions.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/l10n/error_messages.dart';
import '../../recipes/providers/recipe_edit_providers.dart';
import '../api/ai_models.dart';
import '../providers/ai_providers.dart';

/// Bring a recipe in from pasted text or a web address. The server reads it; the result is shown for review and only
/// becomes a recipe (saved on the phone, synced later like any other) when the user presses Create.
class ImportRecipeScreen extends ConsumerStatefulWidget {
  const ImportRecipeScreen({super.key});

  @override
  ConsumerState<ImportRecipeScreen> createState() => _ImportRecipeScreenState();
}

class _ImportRecipeScreenState extends ConsumerState<ImportRecipeScreen> {
  final _text = TextEditingController();
  final _url = TextEditingController();
  bool _busy = false;
  String? _error;
  ImportedRecipe? _draft;
  bool _noHousehold = false;

  @override
  void dispose() {
    _text.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final l10n = AppLocalizations.of(context);
    final api = ref.read(aiApiProvider);
    final url = _url.text.trim();
    final text = _text.text.trim();
    if (url.isEmpty && text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _draft = null;
    });
    try {
      final draft = url.isNotEmpty ? await api.importFromUrl(url) : await api.importFromText(text);
      if (!mounted) return;
      setState(() {
        _draft = draft;
        if (draft.ingredients.isEmpty && draft.steps.isEmpty) _error = l10n.importNothing;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = errorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final draft = _draft!;
    final fallbackName = AppLocalizations.of(context).newRecipeTitle;
    final editor = ref.read(recipeEditorProvider);
    final scheduler = ref.read(editSyncSchedulerProvider);
    final household = await editor.defaultHouseholdId();
    if (household == null) {
      if (mounted) setState(() => _noHousehold = true);
      return;
    }
    final title = (draft.title ?? '').trim();
    final id = await editor.createRecipe(
      name: title.isEmpty ? fallbackName : (title.length > 200 ? title.substring(0, 200) : title),
      householdId: household,
      recipeType: 1,
      origin: 1,
    );
    for (final i in draft.ingredients) {
      if (i.name.trim().isEmpty) continue;
      final q = i.quantity;
      await editor.addIngredient(id, name: i.name.trim(), quantity: (q == null || q <= 0) ? 1 : q, unit: (i.unit ?? '').trim());
    }
    for (final s in draft.steps) {
      if (s.trim().isNotEmpty) await editor.addStep(id, s.trim());
    }
    scheduler.noteEdit();
    if (mounted) context.go('/recipes/$id');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final draft = _draft;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.importTitle)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          key: const Key('import-text'),
          controller: _text,
          minLines: 4,
          maxLines: 10,
          decoration: InputDecoration(labelText: l10n.importFromText, alignLabelWithHint: true),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('import-url'),
          controller: _url,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(labelText: l10n.importFromUrl),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('import-read'),
          onPressed: _busy ? null : _read,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_awesome_outlined),
          label: Text(l10n.importRead),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, key: const Key('import-error'))),
        if (draft != null && (draft.ingredients.isNotEmpty || draft.steps.isNotEmpty)) ...[
          const SizedBox(height: 16),
          Text(draft.title ?? '', key: const Key('import-title'), style: theme.textTheme.titleLarge),
          if (draft.needsReview) Text(l10n.importReview, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          Text(l10n.importIngredients, style: theme.textTheme.titleSmall),
          for (final i in draft.ingredients)
            Text('• ${[if (i.quantity != null) '${i.quantity}', if (i.unit != null) i.unit!, i.name].join(' ')}'),
          const SizedBox(height: 8),
          Text(l10n.importSteps, style: theme.textTheme.titleSmall),
          for (var n = 0; n < draft.steps.length; n++) Text('${n + 1}. ${draft.steps[n]}'),
          if (_noHousehold) ...[
            const SizedBox(height: 12),
            Text(l10n.importNeedsSync, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 16),
          FilledButton(key: const Key('import-create'), onPressed: _create, child: Text(l10n.importCreate)),
        ],
      ]),
    );
  }
}
