import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/outbox/outbox_command.dart';
import '../../../core/sync/sync_ports.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';
import '../data/recipes_repository.dart';
import '../logic/recipe_search.dart';
import '../providers/recipes_providers.dart';
import '../widgets/recipe_filter_sheet.dart';
import '../widgets/recipe_image.dart';

class RecipeListScreen extends ConsumerStatefulWidget {
  const RecipeListScreen({super.key});

  @override
  ConsumerState<RecipeListScreen> createState() => _RecipeListScreenState();
}

class _RecipeListScreenState extends ConsumerState<RecipeListScreen> {
  String _query = '';
  RecipeFilter _filter = const RecipeFilter();

  Future<void> _askFilter() async {
    final next = await askRecipeFilter(context, _filter);
    if (next != null) setState(() => _filter = next);
  }

  Future<void> _refresh() => ref.read(syncControllerProvider.notifier).sync(manual: true);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recipes = ref.watch(recipeListProvider);
    final sync = ref.watch(syncControllerProvider).value;
    final states = ref.watch(recipeOutboxStatesProvider).value ?? const <String, RecipeOutboxState>{};

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recipesTitle),
        actions: [
          IconButton(
            key: const Key('open-plans'),
            icon: const Icon(Icons.calendar_month_outlined),
            tooltip: l10n.plansTitle,
            onPressed: () => context.go('/plans'),
          ),
          IconButton(
            key: const Key('open-shopping'),
            icon: const Icon(Icons.shopping_cart_outlined),
            tooltip: l10n.shoppingTitle,
            onPressed: () => context.go('/shopping'),
          ),
          IconButton(
            key: const Key('import-recipe'),
            icon: const Icon(Icons.auto_awesome_outlined),
            tooltip: l10n.importAction,
            onPressed: () => context.go('/recipes/import'),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: l10n.navSettings,
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('new-recipe-fab'),
        tooltip: l10n.newRecipeTitle,
        onPressed: () => context.go('/recipes/new'),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          const SyncStatusLine(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  key: const Key('recipe-search'),
                  decoration: InputDecoration(
                    hintText: l10n.recipesSearchHint,
                    prefixIcon: const Icon(Icons.search),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                key: const Key('recipe-filter'),
                tooltip: l10n.filterTitle,
                onPressed: _askFilter,
                icon: Badge(
                  isLabelVisible: _filter.isActive,
                  label: Text('${_filter.activeCount}'),
                  child: const Icon(Icons.filter_list),
                ),
              ),
            ]),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: recipes.when(
                loading: () => const _Centered(child: CircularProgressIndicator()),
                error: (_, _) => _Centered(child: Text(l10n.errorsUnknown)),
                data: (items) => _body(context, l10n, items, sync, states),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AppLocalizations l10n,
    List<RecipeListItem> items,
    SyncStatus? sync,
    Map<String, RecipeOutboxState> states,
  ) {
    if (items.isEmpty) {
      final meta = sync?.meta;
      final neverSynced = meta?.lastSuccessAt == null;
      if (neverSynced && meta?.lastOutcome == SyncOutcome.failed) {
        return _Centered(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(l10n.errorsNetwork, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _refresh, child: Text(l10n.commonRetry)),
          ]),
        );
      }
      if (neverSynced) return const _Centered(child: CircularProgressIndicator());
      return _Centered(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.recipesNoRecipes, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(l10n.recipesNoRecipesDesc, textAlign: TextAlign.center),
        ]),
      );
    }

    final visible = filterRecipes(items, _query, filter: _filter);
    if (visible.isEmpty) {
      return _Centered(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.recipesNoMatches),
          if (_filter.isActive)
            TextButton(
              key: const Key('filter-clear-inline'),
              onPressed: () => setState(() => _filter = const RecipeFilter()),
              child: Text(l10n.filterClear),
            ),
        ]),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: visible.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final r = visible[i].recipe;
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: RecipeImage(url: r.imageUrl, size: 56),
          ),
          title: Text(r.name),
          subtitle: Text([
            l10n.enumsRecipeType('v${r.recipeType}'),
            l10n.enumsRecipeOrigin('v${r.origin}'),
            if (r.averageStars != null) '★ ${r.averageStars!.toStringAsFixed(1)} (${r.ratingCount})',
          ].join(' · ')),
          trailing: switch (states[r.id]) {
            RecipeOutboxState.waiting => Tooltip(
                message: l10n.recipeWaiting,
                child: const Icon(Icons.cloud_upload_outlined, key: Key('badge-waiting')),
              ),
            RecipeOutboxState.needsAttention => Tooltip(
                message: l10n.recipeNeedsAttention,
                child: Icon(Icons.warning_amber, key: const Key('badge-attention'), color: Theme.of(context).colorScheme.error),
              ),
            null => null,
          },
          onTap: () => context.go('/recipes/${r.id}'),
        );
      },
    );
  }
}

/// Centered content that still allows pull-to-refresh.
class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: constraints.maxHeight,
            child: Center(child: Padding(padding: const EdgeInsets.all(24), child: child)),
          ),
        ),
      );
}
