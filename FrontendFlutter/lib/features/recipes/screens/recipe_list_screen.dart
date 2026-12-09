import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/outbox/outbox_command.dart';
import '../../../core/sync/sync_ports.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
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
      appBar: AreaAppBar(
        area: AppArea.recipes,
        title: l10n.recipesTitle,
        count: recipes.value?.length,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/')),
        search: TextField(
          key: const Key('recipe-search'),
          decoration: areaSearchDecoration(context, AppArea.recipes, l10n.recipesSearchHint),
          onChanged: (v) => setState(() => _query = v),
        ),
        actions: [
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
        ],
      ),
      floatingActionButton: AreaSpeedDial(
        key: const Key('recipes-fab'),
        area: AppArea.recipes,
        tooltip: l10n.newRecipeTitle,
        actions: [
          DialAction(
            key: const Key('new-recipe-fab'),
            icon: Icons.edit_outlined,
            label: l10n.newRecipeTitle,
            onTap: () => context.go('/recipes/new'),
          ),
          DialAction(
            key: const Key('import-recipe'),
            icon: Icons.auto_awesome_outlined,
            label: l10n.importAction,
            onTap: () => context.go('/recipes/import'),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusLine(),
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
      separatorBuilder: (_, _) => const SizedBox.shrink(),
      itemBuilder: (context, i) {
        final r = visible[i].recipe;
        final badge = switch (states[r.id]) {
          RecipeOutboxState.waiting => Tooltip(
              message: l10n.recipeWaiting,
              child: const Icon(Icons.cloud_upload_outlined, key: Key('badge-waiting')),
            ),
          RecipeOutboxState.needsAttention => Tooltip(
              message: l10n.recipeNeedsAttention,
              child: Icon(Icons.warning_amber, key: const Key('badge-attention'), color: Theme.of(context).colorScheme.error),
            ),
          null => null,
        };
        return ListTile(
          tileColor: zebraColor(context, AppArea.recipes, i),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: RecipeImage(url: r.imageUrl, size: 56),
          ),
          title: Text(r.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          subtitle: Text([
            l10n.enumsRecipeType('v${r.recipeType}'),
            l10n.enumsRecipeOrigin('v${r.origin}'),
          ].join(' · ')),
          trailing: (r.averageStars == null && badge == null)
              ? null
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  if (r.averageStars != null)
                    AreaPill(
                      key: Key('rating-${r.id}'),
                      area: AppArea.recipes,
                      text: '★ ${r.averageStars!.toStringAsFixed(1)} (${r.ratingCount})',
                    ),
                  if (badge != null) ...[const SizedBox(width: 6), badge],
                ]),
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
