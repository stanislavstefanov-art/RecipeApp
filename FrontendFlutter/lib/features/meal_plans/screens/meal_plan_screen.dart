import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/db/app_database.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/sync_providers.dart';
import '../../recipes/providers/recipe_edit_providers.dart';
import '../../recipes/widgets/edit_dialogs.dart';
import '../../recipes/providers/recipes_providers.dart';
import '../data/meal_plan_repository.dart';
import '../widgets/ask_assignment.dart';
import '../providers/meal_plan_providers.dart';
import '../widgets/ask_meal.dart';

class MealPlanScreen extends ConsumerWidget {
  const MealPlanScreen({super.key, required this.planId, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final String planId;
  final DateTime Function() _clock;

  /// Runs an edit and restarts the quiet period after which a push may happen. The repository and scheduler are
  /// captured before awaiting so a screen that closed meanwhile is never touched.
  Future<void> _edit(WidgetRef ref, Future<void> Function(MealPlanRepository repo) action) async {
    final repo = ref.read(mealPlanRepositoryProvider);
    final scheduler = ref.read(editSyncSchedulerProvider);
    await action(repo);
    scheduler.noteEdit();
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.planDeleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
          FilledButton(
            key: const Key('confirm-delete-plan'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.planDelete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _edit(ref, (repo) => repo.deletePlan(planId));
    if (context.mounted) context.go('/plans');
  }

  Future<void> _swap(
    BuildContext context,
    WidgetRef ref,
    MealPlanEntryRow entry,
    List<MealPlanEntryRow> all,
  ) async {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final others = [for (final e in all) if (e.id != entry.id) e];
    final picked = await pickOne<String>(
      context,
      title: l10n.planSwapWith,
      options: {
        for (final e in others)
          e.id: '${DateFormat.MMMEd(locale).format(DateTime.parse(e.plannedDate))} · '
              '${l10n.enumsMealType('v${e.mealType}')} · ${e.recipeName}',
      },
      current: null,
    );
    if (!picked.picked || picked.value == null) return;
    await _edit(ref, (repo) => repo.swapEntries(planId, entry.id, picked.value!));
  }

  Future<void> _editPeople(BuildContext context, WidgetRef ref, MealPlanEntryRow entry) async {
    final l10n = AppLocalizations.of(context);
    final all = MealPlanRepository.assignmentsOf(entry);
    if (all.isEmpty) return;
    final recipes = [
      for (final r in await ref.read(recipesRepositoryProvider).watchAll().first) (r.recipe.id, r.recipe.name),
    ];
    if (!context.mounted) return;
    var current = all.first;
    if (all.length > 1) {
      final picked = await pickOne<String>(
        context,
        title: l10n.planWhose,
        options: {for (final a in all) a.personId: a.personName},
        current: null,
      );
      if (!picked.picked || picked.value == null || !context.mounted) return;
      current = all.firstWhere((a) => a.personId == picked.value);
    }
    final input = await askAssignment(context, current: current, recipes: recipes);
    if (input == null) return;
    await _edit(
      ref,
      (repo) => repo.updateAssignment(
        planId,
        entry.id,
        current.personId,
        assignedRecipeId: input.recipeId,
        assignedRecipeName: input.recipeName,
        portionMultiplier: input.portion,
        notes: input.notes,
      ),
    );
  }

  Future<void> _addMeal(BuildContext context, WidgetRef ref, MealPlanDetail detail) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(mealPlanRepositoryProvider);
    final scheduler = ref.read(editSyncSchedulerProvider);
    final people = await ref.read(referenceRepositoryProvider).peopleOf(detail.plan.householdId);
    // Straight from the database: a provider that nothing watches here would still be loading (and empty).
    final recipes = [for (final r in await ref.read(recipesRepositoryProvider).watchAll().first) r.recipe];
    if (!context.mounted) return;
    if (people.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.planNoPeople)));
      return;
    }
    final input = await askMeal(context, recipes: recipes, people: people, today: _clock());
    if (input == null) return;
    final d = input.date;
    final added = await repo.addEntry(
      planId: planId,
      recipeId: input.recipe.id,
      recipeName: input.recipe.name,
      plannedDate: '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      mealType: input.mealType,
      personIds: [for (final p in input.people) p.id],
      personNames: [for (final p in input.people) p.name],
    );
    if (added) {
      scheduler.noteEdit();
    } else {
      messenger.showSnackBar(SnackBar(content: Text(l10n.planMealTaken)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final detail = ref.watch(mealPlanDetailProvider(planId));
    final now = _clock();
    final today = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: Text(detail.value?.plan.name ?? l10n.plansTitle),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/plans')),
        actions: [
          if (detail.value != null)
            IconButton(
              key: const Key('delete-plan'),
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.planDelete,
              onPressed: () => _delete(context, ref),
            ),
        ],
      ),
      floatingActionButton: detail.value == null
          ? null
          : FloatingActionButton(
              key: const Key('add-meal-fab'),
              tooltip: l10n.planAddMeal,
              onPressed: () => _addMeal(context, ref, detail.value!),
              child: const Icon(Icons.add),
            ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
        data: (d) {
          if (d == null) return Center(child: Text(l10n.planNotFound));
          if (d.entries.isEmpty) return Center(child: Text(l10n.planNoMeals));

          final byDate = <String, List<MealPlanEntryRow>>{};
          for (final e in d.entries) {
            byDate.putIfAbsent(e.plannedDate, () => []).add(e);
          }
          return ListView(children: [
            for (final day in byDate.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  '${DateFormat.MMMEd(locale).format(DateTime.parse(day.key))}'
                  '${day.key == today ? ' · ${l10n.planToday}' : ''}',
                  key: Key('day-${day.key}'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: day.key == today ? theme.colorScheme.primary : null,
                  ),
                ),
              ),
              for (final e in day.value)
                ListTile(
                  key: Key('entry-${e.id}'),
                  leading: Icon(_mealIcon(e.mealType)),
                  title: Text(e.recipeName.isEmpty ? l10n.planUnknownRecipe : e.recipeName),
                  subtitle: Text([
                    l10n.enumsMealType('v${e.mealType}'),
                    if (e.saladRecipeName != null && e.saladRecipeName!.isNotEmpty) '+ ${e.saladRecipeName}',
                    if (e.people.isNotEmpty) e.people,
                  ].join(' · ')),
                  onTap: e.recipeName.isEmpty ? null : () => context.go('/recipes/${e.recipeId}'),
                  trailing: PopupMenuButton<String>(
                    key: Key('entry-menu-${e.id}'),
                    onSelected: (v) {
                      if (v == 'swap') _swap(context, ref, e, d.entries);
                      if (v == 'people') _editPeople(context, ref, e);
                      if (v == 'remove') _edit(ref, (repo) => repo.removeEntry(planId, e.id));
                    },
                    itemBuilder: (_) => [
                      if (MealPlanRepository.assignmentsOf(e).isNotEmpty)
                        PopupMenuItem(value: 'people', key: Key('people-${e.id}'), child: Text(l10n.planEditPeople)),
                      if (d.entries.length > 1)
                        PopupMenuItem(value: 'swap', key: Key('swap-${e.id}'), child: Text(l10n.planSwap)),
                      PopupMenuItem(value: 'remove', key: Key('remove-${e.id}'), child: Text(l10n.planRemoveMeal)),
                    ],
                  ),
                ),
            ],
          ]);
        },
      ),
    );
  }

  static IconData _mealIcon(int mealType) => switch (mealType) {
        1 => Icons.free_breakfast_outlined,
        2 => Icons.lunch_dining_outlined,
        3 => Icons.dinner_dining_outlined,
        _ => Icons.cookie_outlined,
      };
}
