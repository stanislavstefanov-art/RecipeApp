import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../logic/stats_logic.dart';
import 'stats_widgets.dart';

/// Recipes ranked four ways, with type / cuisine / cook filters. The sort and the filters live in the screen so they
/// survive a switch of tab.
class StatsRanking extends StatelessWidget {
  const StatsRanking({
    super.key,
    required this.entries,
    required this.period,
    required this.today,
    required this.names,
    required this.sort,
    required this.filter,
    required this.onSort,
    required this.onFilter,
    required this.onOpenRecipe,
  });

  final List<StatEntry> entries;
  final StatsPeriod period;
  final DateTime today;

  /// Person id -> name.
  final Map<String, String> names;
  final RankSort sort;
  final StatFilter filter;
  final ValueChanged<RankSort> onSort;
  final ValueChanged<StatFilter> onFilter;
  final void Function(String recipeId) onOpenRecipe;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat.MMMd(locale);
    final items = rank(entries, period, sort, filter);
    final types = ({for (final e in entries) ?e.type}.toList()..sort());
    final origins = ({for (final e in entries) ?e.origin}.toList()..sort());
    final cooks = ({for (final e in entries) ...e.cooks}.toList()
      ..sort((a, b) => (names[a] ?? a).compareTo(names[b] ?? b)));

    // The bar of each row: how much of the biggest one it is.
    double metric(RecipeStat r) => switch (sort) {
      RankSort.forgotten => dayOf(today).difference(r.last).inDays.toDouble(),
      RankSort.best => r.stars ?? 0,
      _ => r.count.toDouble(),
    };
    final biggest = items.fold(0.0, (m, r) => metric(r) > m ? metric(r) : m);

    return ListView(
      key: const Key('stats-ranking'),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (s, label) in [
                (RankSort.most, l10n.statsSortMost),
                (RankSort.forgotten, l10n.statsSortForgotten),
                (RankSort.newest, l10n.statsSortNew),
                (RankSort.best, l10n.statsSortBest),
              ])
                ChoiceChip(
                  key: Key('sort-${s.name}'),
                  label: Text(label),
                  selected: sort == s,
                  showCheckmark: false,
                  selectedColor: statsColor,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: sort == s ? Colors.white : null,
                  ),
                  onSelected: (_) => onSort(s),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (types.isNotEmpty)
                _FilterMenu<int>(
                  key: const Key('filter-type'),
                  label: l10n.statsFilterType,
                  any: l10n.statsFilterAny,
                  value: filter.type,
                  options: [
                    for (final t in types) (t, l10n.enumsRecipeType('v$t')),
                  ],
                  onChanged: (v) => onFilter(
                    StatFilter(
                      type: v,
                      origin: filter.origin,
                      cook: filter.cook,
                    ),
                  ),
                ),
              if (origins.isNotEmpty)
                _FilterMenu<int>(
                  key: const Key('filter-origin'),
                  label: l10n.statsFilterOrigin,
                  any: l10n.statsFilterAny,
                  value: filter.origin,
                  options: [
                    for (final o in origins) (o, l10n.enumsRecipeOrigin('v$o')),
                  ],
                  onChanged: (v) => onFilter(
                    StatFilter(type: filter.type, origin: v, cook: filter.cook),
                  ),
                ),
              if (cooks.isNotEmpty)
                _FilterMenu<String>(
                  key: const Key('filter-cook'),
                  label: l10n.statsFilterCook,
                  any: l10n.statsFilterAny,
                  value: filter.cook,
                  options: [for (final c in cooks) (c, names[c] ?? '?')],
                  onChanged: (v) => onFilter(
                    StatFilter(
                      type: filter.type,
                      origin: filter.origin,
                      cook: v,
                    ),
                  ),
                ),
              if (filter.isActive)
                TextButton(
                  key: const Key('filter-clear'),
                  onPressed: () => onFilter(const StatFilter()),
                  child: Text(l10n.statsFilterClear),
                ),
            ],
          ),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              filter.isActive
                  ? l10n.statsNothingMatches
                  : l10n.statsNothingInPeriod,
              key: const Key('stats-none'),
              textAlign: TextAlign.center,
            ),
          ),
        for (final (i, r) in items.indexed)
          ListTile(
            key: Key('rank-${r.recipeId}'),
            tileColor: zebraColor(context, AppArea.cooked, i),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 2,
            ),
            leading: SizedBox(
              width: 28,
              child: Text(
                '${i + 1}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: i < 3
                      ? statsColor
                      : Theme.of(context).colorScheme.outline,
                ),
              ),
            ),
            title: Text(
              r.name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sort == RankSort.newest
                      ? l10n.statsFirstOn(date.format(r.first))
                      : l10n.statsLastOn(date.format(r.last)),
                ),
                const SizedBox(height: 4),
                StatBar(
                  fraction: biggest == 0 ? 0 : metric(r) / biggest,
                  height: 5,
                ),
              ],
            ),
            trailing: AreaPill(
              area: AppArea.cooked,
              text: switch (sort) {
                RankSort.forgotten => l10n.statsDays(
                  dayOf(today).difference(r.last).inDays,
                ),
                RankSort.best => '★ ${r.stars!.toStringAsFixed(1)}',
                _ => '${r.count}×',
              },
            ),
            onTap: () => onOpenRecipe(r.recipeId),
          ),
      ],
    );
  }
}

/// "Label: value ▾" that opens a menu of the choices (and "all").
class _FilterMenu<T> extends StatelessWidget {
  const _FilterMenu({
    super.key,
    required this.label,
    required this.any,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String any;
  final T? value;
  final List<(T, String)> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final current =
        options.where((o) => o.$1 == value).map((o) => o.$2).firstOrNull ?? any;
    return PopupMenuButton<int>(
      tooltip: label,
      onSelected: (i) => onChanged(i < 0 ? null : options[i].$1),
      itemBuilder: (_) => [
        PopupMenuItem(value: -1, child: Text(any)),
        for (final (i, o) in options.indexed)
          PopupMenuItem(value: i, child: Text(o.$2)),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: value == null
              ? Theme.of(context).colorScheme.surfaceContainerHighest
              : statsSoft(context),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$label: $current',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            const Icon(Icons.arrow_drop_down, size: 18),
          ],
        ),
      ),
    );
  }
}
