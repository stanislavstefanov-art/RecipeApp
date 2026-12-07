import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/sync_providers.dart';
import '../../recipes/providers/recipe_edit_providers.dart';
import '../data/cooking_log_repository.dart';
import '../providers/cooking_log_providers.dart';
import 'ask_cooked.dart';

/// Asks "I cooked this" and, if the user confirms, logs it offline (queued for the next sync). Returns whether it was
/// logged. The repository and scheduler are read before the first await, so a screen that closed meanwhile is never
/// touched.
Future<bool> logCooked(
  BuildContext context,
  WidgetRef ref, {
  required String recipeId,
  required String recipeName,
  int servings = 2,
}) async {
  final repository = ref.read(cookingLogRepositoryProvider);
  final scheduler = ref.read(editSyncSchedulerProvider);
  final input = await askCooked(context, servings: servings);
  if (input == null) return false;
  await repository.log(
    recipeId: recipeId,
    recipeName: recipeName,
    cookedOn: input.cookedOn,
    servings: input.servings,
    notes: input.notes,
  );
  scheduler.noteEdit();
  return true;
}

/// "Cooking history" on the recipe screen: an "I cooked this" button and the last times it was cooked.
class CookingHistory extends ConsumerWidget {
  const CookingHistory({super.key, required this.recipeId, required this.recipeName, required this.mealsPerCook});

  final String recipeId;
  final String recipeName;
  final int mealsPerCook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final history = ref.watch(cookingHistoryProvider(recipeId)).value ?? const <HistoryItem>[];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Row(children: [
          Expanded(child: Text(l10n.historyTitle, style: theme.textTheme.titleMedium)),
          FilledButton.tonalIcon(
            key: const Key('cooked-button'),
            onPressed: () => logCooked(context, ref, recipeId: recipeId, recipeName: recipeName, servings: mealsPerCook * 2),
            icon: const Icon(Icons.check_circle_outline),
            label: Text(l10n.cookedTitle),
          ),
        ]),
      ),
      if (history.isEmpty) Text(l10n.historyEmpty),
      for (final item in history)
        ListTile(
          key: Key('history-${item.entry.id}'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: Icon(
            switch (item.state) {
              HistoryState.synced => Icons.check_circle_outline,
              HistoryState.waiting => Icons.schedule,
              HistoryState.refused => Icons.error_outline,
            },
            color: item.state == HistoryState.refused ? theme.colorScheme.error : null,
          ),
          title: Text('${DateFormat.yMMMd(locale).format(DateTime.parse(item.entry.cookedOn))} · '
              '${l10n.historyServings(item.entry.servings)}'),
          subtitle: switch (item.state) {
            HistoryState.refused => Text(
                '${l10n.historyRefused}${item.command?.errorMessage == null ? '' : ': ${item.command!.errorMessage}'}',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            HistoryState.waiting => Text(l10n.historyWaiting),
            HistoryState.synced => item.entry.notes == null ? null : Text(item.entry.notes!),
          },
          trailing: item.state == HistoryState.refused
              ? TextButton(
                  key: Key('history-dismiss-${item.entry.id}'),
                  onPressed: () => ref.read(cookingLogRepositoryProvider).dismiss(item.command!),
                  child: Text(l10n.shoppingDismiss),
                )
              : IconButton(
                  key: Key('history-delete-${item.entry.id}'),
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.editRemove,
                  onPressed: () async {
                    final repository = ref.read(cookingLogRepositoryProvider);
                    final scheduler = ref.read(editSyncSchedulerProvider);
                    await repository.deleteEntry(item.entry.id);
                    scheduler.noteEdit();
                  },
                ),
        ),
    ]);
  }
}
