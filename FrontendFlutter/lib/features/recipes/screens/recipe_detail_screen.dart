import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../ai/providers/ai_providers.dart';
import '../../ai/widgets/recipe_ai_tools.dart';
import '../../ai/widgets/substitutions_dialog.dart';
import '../data/recipe_editor.dart';
import '../data/recipes_repository.dart';
import '../providers/recipe_edit_providers.dart';
import '../providers/recipes_providers.dart';
import '../../cooking_log/widgets/cooking_history.dart';
import '../widgets/edit_dialogs.dart';
import '../widgets/photo_actions.dart';
import '../widgets/recipe_image.dart';

class RecipeDetailScreen extends ConsumerWidget {
  const RecipeDetailScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(recipeDetailProvider(recipeId));
    final loaded = detail.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(loaded?.recipe.name ?? l10n.recipesTitle),
        actions: [
          if (loaded != null && loaded.steps.isNotEmpty)
            IconButton(
              key: const Key('cook-recipe'),
              icon: const Icon(Icons.restaurant_menu),
              tooltip: l10n.cookStart,
              onPressed: () => context.push('/recipes/$recipeId/cook'),
            ),
          if (loaded != null)
            IconButton(
              key: const Key('recipe-ai-tools'),
              icon: const Icon(Icons.auto_awesome_outlined),
              tooltip: l10n.aiTools,
              onPressed: () => showRecipeAiTools(context, ref.read(aiApiProvider), recipeId: recipeId),
            ),
          if (loaded != null)
            IconButton(
              key: const Key('rename-recipe'),
              icon: const Icon(Icons.edit),
              tooltip: l10n.editRename,
              onPressed: () async {
                final name = await askText(context,
                    title: l10n.editRename, label: l10n.newRecipeName, initial: loaded.recipe.name);
                if (name != null) await _edit(ref, (e) => e.rename(recipeId, name));
              },
            ),
          if (loaded != null)
            IconButton(
              key: const Key('delete-recipe'),
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.editDeleteRecipe,
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    content: Text(l10n.editDeleteRecipeConfirm),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
                      FilledButton(
                        key: const Key('confirm-delete-recipe'),
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(l10n.editDeleteRecipe),
                      ),
                    ],
                  ),
                );
                if (confirmed != true) return;
                await _edit(ref, (e) => e.deleteRecipe(recipeId));
                if (context.mounted) context.go('/recipes');
              },
            ),
        ],
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
        data: (d) => d == null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.recipesNotFound)))
            : _DetailBody(detail: d),
      ),
    );
  }
}

/// Runs an edit and restarts the quiet period after which a push may happen.
Future<void> _edit(WidgetRef ref, Future<void> Function(RecipeEditor editor) action) async {
  // Capture before awaiting: the screen may be gone (user pressed Back) by the time the edit finishes, and `ref`
  // must not be used after that. The edit is saved and should still arm the push timer.
  final editor = ref.read(recipeEditorProvider);
  final scheduler = ref.read(editSyncSchedulerProvider);
  await action(editor);
  scheduler.noteEdit();
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.detail});

  final RecipeDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final quantity = NumberFormat.decimalPattern(locale);
    final r = detail.recipe;
    final id = r.id;
    final mealTypes = [for (final m in r.appropriateForMealTypes.split(',')) if (m.isNotEmpty) int.parse(m)];

    Widget section(String title, {Widget? action}) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Row(children: [
            Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ?action,
          ]),
        );

    Future<void> chooseEnum({
      required String title,
      required Map<int?, String> options,
      required int? current,
      required Future<void> Function(RecipeEditor, int?) apply,
    }) async {
      final result = await pickOne<int>(context, title: title, options: options, current: current);
      if (result.picked) await _edit(ref, (e) => apply(e, result.value));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Above the photo so they stay reachable however tall the photo is.
        PhotoActions(recipeId: id, hasImage: r.imageUrl != null && r.imageUrl!.isNotEmpty),
        const SizedBox(height: 8),
        if (r.imageUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(aspectRatio: 4 / 3, child: RecipeImage(url: r.imageUrl)),
          ),
        const SizedBox(height: 12),
        Text(r.name, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ActionChip(
            key: const Key('chip-type'),
            label: Text('${l10n.recipesType}: ${l10n.enumsRecipeType('v${r.recipeType}')}'),
            onPressed: () => chooseEnum(
              title: l10n.recipesType,
              options: <int?, String>{for (final v in [1, 2, 3]) v: l10n.enumsRecipeType('v$v')},
              current: r.recipeType,
              apply: (e, v) => e.setType(id, v!),
            ),
          ),
          ActionChip(
            key: const Key('chip-origin'),
            label: Text('${l10n.recipesOrigin}: ${l10n.enumsRecipeOrigin('v${r.origin}')}'),
            onPressed: () => chooseEnum(
              title: l10n.recipesOrigin,
              // The server only lets an existing recipe be switched to Home or Borrowed; Bought (3) can exist
              // but is refused by PUT /origin, so offering it would just queue an edit that gets rejected.
              options: <int?, String>{for (final v in [1, 2]) v: l10n.enumsRecipeOrigin('v$v')},
              current: r.origin,
              apply: (e, v) => e.setOrigin(id, v!),
            ),
          ),
          ActionChip(
            key: const Key('chip-difficulty'),
            label: Text(
              '${l10n.recipesDifficulty}: '
              '${r.difficultyLevel == null ? l10n.commonNotSet : l10n.enumsDifficulty('v${r.difficultyLevel}')}',
            ),
            onPressed: () => chooseEnum(
              title: l10n.recipesDifficulty,
              options: <int?, String>{
                null: l10n.commonNotSet,
                for (final v in [1, 2, 3]) v: l10n.enumsDifficulty('v$v'),
              },
              current: r.difficultyLevel,
              apply: (e, v) => e.setDifficulty(id, v),
            ),
          ),
          ActionChip(
            key: const Key('chip-season'),
            label: Text('${l10n.recipesSeasonality}: ${l10n.enumsSeason('v${r.seasonality}')}'),
            onPressed: () => chooseEnum(
              title: l10n.recipesSeasonality,
              options: <int?, String>{for (final v in [0, 1, 2, 3, 4]) v: l10n.enumsSeason('v$v')},
              current: r.seasonality,
              apply: (e, v) => e.setSeasonality(id, v!),
            ),
          ),
          ActionChip(
            key: const Key('chip-meals'),
            label: Text('${l10n.recipesMealsPerCook}: ${r.mealsPerCook}'),
            onPressed: () => chooseEnum(
              title: l10n.recipesMealsPerCook,
              options: const <int?, String>{1: '1', 2: '2'},
              current: r.mealsPerCook,
              apply: (e, v) => e.setMealsPerCook(id, v!),
            ),
          ),
          ActionChip(
            key: const Key('chip-mealtypes'),
            label: Text(
              '${l10n.recipesAppropriateFor}: '
              '${mealTypes.isEmpty ? l10n.commonNotSet : mealTypes.map((m) => l10n.enumsMealType('v$m')).join(', ')}',
            ),
            onPressed: () async {
              final picked = await pickMany(
                context,
                title: l10n.recipesAppropriateFor,
                options: {for (final v in [1, 2, 3, 4]) v: l10n.enumsMealType('v$v')},
                current: mealTypes.toSet(),
              );
              if (picked != null) await _edit(ref, (e) => e.setSuitableMealTypes(id, picked));
            },
          ),
        ]),
        section(
          l10n.recipesIngredients,
          action: IconButton(
            key: const Key('add-ingredient'),
            icon: const Icon(Icons.add),
            tooltip: l10n.editAddIngredient,
            onPressed: () async {
              final input = await askIngredient(context, title: l10n.editAddIngredient);
              if (input != null) {
                await _edit(ref, (e) => e.addIngredient(id, name: input.name, quantity: input.quantity, unit: input.unit));
              }
            },
          ),
        ),
        if (detail.ingredients.isEmpty) Text(l10n.recipesNoIngredients),
        for (final i in detail.ingredients)
          ListTile(
            key: Key('ingredient-${i.id}'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('${i.name} — ${quantity.format(i.quantity)} ${i.unit}'.trimRight()),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                key: Key('ingredient-substitute-${i.id}'),
                icon: const Icon(Icons.swap_horiz),
                tooltip: l10n.substituteFor,
                onPressed: () async {
                  final chosen = await showSubstitutions(
                    context,
                    ref.read(aiApiProvider),
                    ingredient: i.name,
                    recipeName: detail.recipe.name,
                  );
                  if (chosen != null) {
                    await _edit(
                      ref,
                      (e) => e.updateIngredient(id, i.id, name: chosen, quantity: i.quantity, unit: i.unit),
                    );
                  }
                },
              ),
              IconButton(
                key: Key('ingredient-remove-${i.id}'),
                icon: const Icon(Icons.delete_outline),
                tooltip: l10n.editRemove,
                onPressed: () => _edit(ref, (e) => e.removeIngredient(id, i.id)),
              ),
            ]),
            onTap: () async {
              final input = await askIngredient(
                context,
                title: l10n.editEditIngredient,
                initial: (name: i.name, quantity: i.quantity, unit: i.unit),
              );
              if (input != null) {
                await _edit(
                  ref,
                  (e) => e.updateIngredient(id, i.id, name: input.name, quantity: input.quantity, unit: input.unit),
                );
              }
            },
          ),
        section(
          l10n.recipesSteps,
          action: IconButton(
            key: const Key('add-step'),
            icon: const Icon(Icons.add),
            tooltip: l10n.editAddStep,
            onPressed: () async {
              final text = await askText(context, title: l10n.editAddStep, label: l10n.editInstruction, multiline: true);
              if (text != null) await _edit(ref, (e) => e.addStep(id, text));
            },
          ),
        ),
        if (detail.steps.isEmpty) Text(l10n.recipesNoSteps),
        for (final s in detail.steps)
          ListTile(
            key: Key('step-${s.id}'),
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(radius: 14, child: Text('${s.stepOrder}')),
            title: Text(s.instruction),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                key: Key('step-up-${s.id}'),
                icon: const Icon(Icons.arrow_upward),
                tooltip: l10n.editMoveUp,
                onPressed: () => _edit(ref, (e) => e.moveStep(id, s.id, 'up')),
              ),
              IconButton(
                key: Key('step-down-${s.id}'),
                icon: const Icon(Icons.arrow_downward),
                tooltip: l10n.editMoveDown,
                onPressed: () => _edit(ref, (e) => e.moveStep(id, s.id, 'down')),
              ),
              IconButton(
                key: Key('step-remove-${s.id}'),
                icon: const Icon(Icons.delete_outline),
                tooltip: l10n.editRemove,
                onPressed: () => _edit(ref, (e) => e.removeStep(id, s.id)),
              ),
            ]),
            onTap: () async {
              final text = await askText(
                context,
                title: l10n.editEditStep,
                label: l10n.editInstruction,
                initial: s.instruction,
                multiline: true,
              );
              if (text != null) await _edit(ref, (e) => e.updateStep(id, s.id, text));
            },
          ),
        CookingHistory(recipeId: id, recipeName: r.name, mealsPerCook: r.mealsPerCook),
        section(l10n.ratingsTitle),
        Text(r.averageStars == null
            ? l10n.ratingsNoRatings
            : '★ ${r.averageStars!.toStringAsFixed(1)} · ${l10n.ratingsCount(r.ratingCount)}'),
        const SizedBox(height: 4),
        Text(l10n.ratingsYourRating, style: theme.textTheme.bodySmall),
        Row(children: [
          for (var n = 1; n <= 5; n++)
            IconButton(
              key: Key('rate-$n'),
              tooltip: l10n.editRate,
              icon: Icon((r.myRatingStars ?? 0) >= n ? Icons.star : Icons.star_border),
              onPressed: () => _edit(ref, (e) => e.rate(id, stars: n)),
            ),
        ]),
        if (r.myRatingStars != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('rating-remove'),
              onPressed: () => _edit(ref, (e) => e.deleteMyRating(id)),
              child: Text(l10n.editDeleteMyRating),
            ),
          ),
        for (final rating in detail.ratings)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('★' * rating.stars),
            subtitle: rating.comment == null ? null : Text(rating.comment!),
            trailing: Text(DateFormat.yMd(locale).format(rating.createdAt.toLocal())),
          ),
      ],
    );
  }
}
