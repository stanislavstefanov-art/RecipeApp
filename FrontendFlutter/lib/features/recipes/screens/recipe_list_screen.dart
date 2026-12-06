import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/sync/sync_ports.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/sync/sync_status_line.dart';
import '../data/recipes_repository.dart';
import '../logic/recipe_search.dart';
import '../providers/recipes_providers.dart';
import '../widgets/recipe_image.dart';

class RecipeListScreen extends ConsumerStatefulWidget {
  const RecipeListScreen({super.key});

  @override
  ConsumerState<RecipeListScreen> createState() => _RecipeListScreenState();
}

class _RecipeListScreenState extends ConsumerState<RecipeListScreen> {
  String _query = '';

  Future<void> _refresh() => ref.read(syncControllerProvider.notifier).sync(manual: true);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final recipes = ref.watch(recipeListProvider);
    final sync = ref.watch(syncControllerProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recipesTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: l10n.navSettings,
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusLine(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: recipes.when(
                loading: () => const _Centered(child: CircularProgressIndicator()),
                error: (_, _) => _Centered(child: Text(l10n.errorsUnknown)),
                data: (items) => _body(context, l10n, items, sync),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n, List<RecipeListItem> items, SyncStatus? sync) {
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

    final visible = filterRecipes(items, _query);
    if (visible.isEmpty) return _Centered(child: Text(l10n.recipesNoMatches));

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
