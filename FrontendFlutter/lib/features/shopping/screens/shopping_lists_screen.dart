import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';
import '../../recipes/providers/recipe_edit_providers.dart';
import '../../recipes/widgets/edit_dialogs.dart';
import '../data/shopping_outbox.dart';
import '../providers/shopping_providers.dart';

class ShoppingListsScreen extends ConsumerWidget {
  const ShoppingListsScreen({super.key});

  Future<void> _newList(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(shoppingRepositoryProvider);
    final scheduler = ref.read(editSyncSchedulerProvider);
    final household = await ref.read(shoppingHouseholdProvider)();
    if (!context.mounted) return;
    if (household == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.shoppingNeedsSync)));
      return;
    }
    final name = await askText(context, title: l10n.shoppingNewList, label: l10n.shoppingListName);
    if (name == null) return;
    final id = await repo.createList(name: name, householdId: household);
    scheduler.noteEdit();
    if (context.mounted) context.go('/shopping/$id');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lists = ref.watch(shoppingListsProvider);
    final rejected = ref.watch(shoppingRejectedProvider).value ?? const <ShoppingCommand>[];

    return Scaffold(
      appBar: AreaAppBar(
        area: AppArea.shopping,
        title: l10n.shoppingTitle,
        count: lists.value?.length,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/')),
      ),
      floatingActionButton: AreaFab(
        key: const Key('new-list-fab'),
        area: AppArea.shopping,
        label: l10n.shoppingNewList,
        onPressed: () => _newList(context, ref),
      ),
      body: Column(
        children: [
          const SyncStatusLine(),
          if (rejected.isNotEmpty) RejectedShoppingChanges(commands: rejected),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.read(syncControllerProvider.notifier).sync(manual: true),
              child: lists.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
                data: (items) => items.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(32),
                        children: [
                          Text(l10n.shoppingNoLists,
                              textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(l10n.shoppingNoListsDesc, textAlign: TextAlign.center),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox.shrink(),
                        itemBuilder: (context, i) {
                          final s = items[i];
                          return ListTile(
                            key: Key('list-${s.list.id}'),
                            tileColor: zebraColor(context, AppArea.shopping, i),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            leading: Icon(Icons.shopping_cart_outlined, color: areaStyles[AppArea.shopping]!.color),
                            title: Text(s.list.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                            subtitle: Text(l10n.shoppingItemsLeft(s.openCount, s.totalCount)),
                            trailing: AreaPill(area: AppArea.shopping, text: '${s.openCount}'),
                            onTap: () => context.go('/shopping/${s.list.id}'),
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shopping changes the server refused (for example a list that was deleted elsewhere). Nothing is dropped
/// silently: each one stays here until the owner dismisses it.
class RejectedShoppingChanges extends ConsumerWidget {
  const RejectedShoppingChanges({super.key, required this.commands});

  final List<ShoppingCommand> commands;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      key: const Key('shopping-rejected'),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.shoppingRejectedTitle, style: theme.textTheme.titleSmall),
            for (final c in commands)
              Row(children: [
                Expanded(
                  child: Text(
                    '${l10n.shoppingCommandLabel(c.type.name)}'
                    '${c.payload['name'] == null ? '' : ': ${c.payload['name']}'}'
                    '${c.errorMessage == null ? '' : ' — ${c.errorMessage}'}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  key: Key('dismiss-${c.id}'),
                  onPressed: () => ref.read(shoppingRepositoryProvider).dismiss(c),
                  child: Text(l10n.shoppingDismiss),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}
