import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_exceptions.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../../../core/l10n/error_messages.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/db/app_database.dart';
import '../../expenses/widgets/ask_expense.dart';
import '../../recipes/providers/recipe_edit_providers.dart';
import '../../recipes/widgets/edit_dialogs.dart';
import '../../recipes/providers/recipes_providers.dart';
import '../data/shopping_repository.dart';
import '../widgets/fill_list_dialog.dart';
import '../providers/shopping_providers.dart';

class ShoppingListScreen extends ConsumerWidget {
  const ShoppingListScreen({super.key, required this.listId});

  final String listId;

  /// Runs an edit and restarts the quiet period after which a push may happen. The repository and scheduler are
  /// captured before awaiting so a screen that closed meanwhile is never touched.
  Future<void> _edit(WidgetRef ref, Future<void> Function(ShoppingRepository repo) action) async {
    final repo = ref.read(shoppingRepositoryProvider);
    final scheduler = ref.read(editSyncSchedulerProvider);
    await action(repo);
    scheduler.noteEdit();
  }

  /// Adds a recipe's ingredients, or a whole meal plan's, to this list. The server merges them, so this needs a
  /// connection: pending changes are sent first (so the server knows this list), then the list is pulled afterwards.
  Future<void> _fill(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final api = ref.read(listFillApiProvider);
    final sync = ref.read(syncControllerProvider.notifier);
    final recipes = [for (final r in await ref.read(recipesRepositoryProvider).watchAll().first) (r.recipe.id, r.recipe.name)];
    final plans = [for (final p in await ref.read(mealPlanRepositoryProvider).watchPlans().first) (p.plan.id, p.plan.name)];
    if (!context.mounted) return;
    final choice = await askFillList(context, recipes: recipes, plans: plans);
    if (choice == null) return;
    try {
      await sync.sync(manual: true);
      if (choice.isPlan) {
        await api.addMealPlan(listId, choice.id);
      } else {
        await api.addRecipe(listId, choice.id);
      }
      await sync.sync(manual: true);
      messenger.showSnackBar(SnackBar(content: Text(l10n.shoppingFillDone)));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(l10n, e))));
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.shoppingDeleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
          FilledButton(
            key: const Key('confirm-delete-list'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.shoppingDeleteList),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _edit(ref, (repo) => repo.deleteList(listId));
    if (context.mounted) context.go('/shopping');
  }

  /// Ticks the item as bought and records what it cost, offline: one request later buys it and records the expense.
  Future<void> _purchaseWithExpense(BuildContext context, WidgetRef ref, String? householdId, ShoppingItemRow item) async {
    final l10n = AppLocalizations.of(context);
    final expenses = ref.read(expenseRepositoryProvider);
    final scheduler = ref.read(editSyncSchedulerProvider);
    final input = await askExpense(
      context,
      households: [HouseholdRow(id: householdId ?? '', name: '')],
      title: l10n.shoppingBoughtWithExpense,
      categoryLocked: true,
      initialDescription: item.productName,
    );
    if (input == null) return;
    final d = input.date;
    await expenses.purchaseWithExpense(
      listId: listId,
      itemId: item.id,
      householdId: householdId,
      amountCents: input.amountCents,
      currency: input.currency,
      expenseDate: '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      description: input.description,
    );
    scheduler.noteEdit();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final detail = ref.watch(shoppingDetailProvider(listId));
    final pending = ref.watch(shoppingPendingCountProvider).value ?? 0;
    final quantity = NumberFormat.decimalPattern(Localizations.localeOf(context).toLanguageTag());

    return Scaffold(
      appBar: AreaAppBar(
        area: AppArea.shopping,
        title: detail.value?.list.name ?? l10n.shoppingTitle,
        subtitle: detail.value == null || detail.value!.items.isEmpty
            ? null
            : l10n.shoppingItemsLeft(
                detail.value!.items.where((i) => !i.isPurchased).length, detail.value!.items.length),
        progress: detail.value == null || detail.value!.items.isEmpty
            ? null
            : detail.value!.items.where((i) => i.isPurchased).length / detail.value!.items.length,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/shopping')),
        actions: [
          if (detail.value != null)
            IconButton(
              key: const Key('fill-list'),
              icon: const Icon(Icons.playlist_add),
              tooltip: l10n.shoppingFill,
              onPressed: () => _fill(context, ref),
            ),
          if (detail.value != null)
            IconButton(
              key: const Key('delete-list'),
              icon: const Icon(Icons.delete_outline),
              tooltip: l10n.shoppingDeleteList,
              onPressed: () => _delete(context, ref),
            ),
        ],
      ),
      floatingActionButton: detail.value == null
          ? null
          : AreaFab(
              key: const Key('add-item-fab'),
              area: AppArea.shopping,
              label: l10n.shoppingAddItem,
              onPressed: () async {
                final input = await askIngredient(context, title: l10n.shoppingAddItem);
                if (input == null) return;
                await _edit(
                  ref,
                  (repo) => repo.addItem(listId, name: input.name, quantity: input.quantity, unit: input.unit),
                );
              },
            ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
        data: (d) {
          if (d == null) return Center(child: Text(l10n.shoppingNotFound));
          final open = [for (final i in d.items) if (!i.isPurchased) i];
          final bought = [for (final i in d.items) if (i.isPurchased) i];
          return Column(children: [
            if (pending > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(l10n.syncChangesWaiting(pending),
                      key: const Key('shopping-waiting'), style: Theme.of(context).textTheme.bodySmall),
                ),
              ),
            Expanded(
              child: d.items.isEmpty
                  ? Center(child: Text(l10n.shoppingNoItems))
                  : ListView(padding: const EdgeInsets.only(bottom: 88), children: [
                      for (final (index, item) in [...open, ...bought].indexed) ...[
                        if (index == 0 && open.isNotEmpty)
                          AreaSectionLabel('${l10n.shoppingToBuyHeader} · ${open.length}', area: AppArea.shopping),
                        if (index == open.length && bought.isNotEmpty)
                          AreaSectionLabel('${l10n.shoppingBoughtHeader} · ${bought.length}',
                              area: AppArea.shopping, muted: true),
                        Dismissible(
                          key: Key('dismiss-item-${item.id}'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: Theme.of(context).colorScheme.errorContainer,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 16),
                            child: const Icon(Icons.delete_outline),
                          ),
                          onDismissed: (_) => _edit(ref, (repo) => repo.removeItem(listId, item.id)),
                          child: CheckboxListTile(
                            key: Key('item-${item.id}'),
                            tileColor: zebraColor(context, AppArea.shopping, index < open.length ? index : index - open.length),
                            activeColor: areaStyles[AppArea.shopping]!.color,
                            checkboxShape: const CircleBorder(),
                            value: item.isPurchased,
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (v) => _edit(ref, (repo) => repo.setPurchased(listId, item.id, v ?? false)),
                            title: Text(
                              item.productName,
                              style: item.isPurchased
                                  ? TextStyle(
                                      fontSize: 17,
                                      decoration: TextDecoration.lineThrough,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    )
                                  : const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                            ),
                            secondary: Row(mainAxisSize: MainAxisSize.min, children: [
                              AreaPill(
                                key: Key('quantity-${item.id}'),
                                area: AppArea.shopping,
                                text: '${quantity.format(item.quantity)} ${item.unit}'.trimRight(),
                              ),
                              if (!item.isPurchased)
                                IconButton(
                                  key: Key('purchase-expense-${item.id}'),
                                  icon: const Icon(Icons.payments_outlined),
                                  tooltip: l10n.shoppingBoughtWithExpense,
                                  onPressed: () => _purchaseWithExpense(context, ref, d.list.householdId, item),
                                ),
                              IconButton(
                                key: Key('remove-${item.id}'),
                                icon: const Icon(Icons.close),
                                tooltip: l10n.shoppingRemoveItem,
                                onPressed: () => _edit(ref, (repo) => repo.removeItem(listId, item.id)),
                              ),
                            ]),
                          ),
                        ),
                      ],
                    ]),
            ),
          ]);
        },
      ),
    );
  }
}
