import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../logic/stats_logic.dart';
import 'stats_widgets.dart';

/// Where the cooking goes: by dish type, who cooked, weekday and cuisine, inside the period.
class StatsBreakdown extends StatelessWidget {
  const StatsBreakdown({
    super.key,
    required this.entries,
    required this.period,
    required this.names,
  });

  final List<StatEntry> entries;
  final StatsPeriod period;

  /// Person id -> name.
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final b = breakdown(entries, period);
    if (b.total == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            l10n.statsNothingInPeriod,
            key: const Key('stats-none'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final types = b.byType.entries.toList()
      ..sort((a, c) => c.value.compareTo(a.value));
    final cooks = b.byCook.entries.toList()
      ..sort((a, c) => c.value.compareTo(a.value));
    final origins = b.byOrigin.entries.toList()
      ..sort((a, c) => c.value.compareTo(a.value));
    final maxCook = cooks.fold(0, (m, e) => e.value > m ? e.value : m);
    String typeName(int? t) =>
        t == null ? l10n.statsUnknown : l10n.enumsRecipeType('v$t');
    String originName(int? o) =>
        o == null ? l10n.statsUnknown : l10n.enumsRecipeOrigin('v$o');
    String cookName(String? c) =>
        c == null ? l10n.statsUnknown : (names[c] ?? '?');

    return ListView(
      key: const Key('stats-breakdown'),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        StatsHeading(l10n.statsByType),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Donut(
                key: const Key('type-donut'),
                values: [for (final t in types) t.value],
                colors: donutColors,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${b.total}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      l10n.statsTimesShort,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: [
                    for (final (i, t) in types.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: donutColors[i % donutColors.length],
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                typeName(t.key),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${(t.value * 100 / b.total).round()}%',
                              key: Key('type-${t.key}'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        StatsHeading(l10n.statsByCook),
        for (final c in cooks)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    cookName(c.key),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(
                  child: StatBar(
                    fraction: maxCook == 0 ? 0 : c.value / maxCook,
                    height: 14,
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    '${c.value}',
                    key: Key('cook-${c.key}'),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        StatsHeading(l10n.statsByWeekday),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: BarChart(
            maxBarHeight: 90,
            values: b.byWeekday,
            labels: [
              for (var i = 0; i < 7; i++)
                DateFormat.E(locale).format(DateTime(2026, 12, 7 + i)),
            ],
          ),
        ),
        StatsHeading(l10n.statsByOrigin),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in origins)
                AreaPill(
                  key: Key('origin-${o.key}'),
                  area: AppArea.cooked,
                  text: '${originName(o.key)} · ${o.value}',
                ),
            ],
          ),
        ),
      ],
    );
  }
}
