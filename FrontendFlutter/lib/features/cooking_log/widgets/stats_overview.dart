import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../logic/stats_logic.dart';
import 'stats_widgets.dart';

/// Key numbers, how often over the period, the top three recipes and a nudge about a forgotten favourite.
class StatsOverview extends StatelessWidget {
  const StatsOverview({
    super.key,
    required this.entries,
    required this.period,
    required this.today,
    required this.onOpenRecipe,
  });

  final List<StatEntry> entries;
  final StatsPeriod period;
  final DateTime today;
  final void Function(String recipeId) onOpenRecipe;

  static String bucketLabel(PeriodKind kind, Bucket b, String locale) =>
      switch (kind) {
        PeriodKind.week => DateFormat.E(locale).format(b.from),
        PeriodKind.month =>
          b.from.day == b.to.day
              ? '${b.from.day}'
              : '${b.from.day}–${b.to.day}',
        PeriodKind.year => DateFormat.MMM(locale).format(b.from),
        PeriodKind.all => '${b.from.year}',
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final summary = summarize(entries, period, today);
    final bars = buckets(inPeriod(entries, period), period);
    final top = rank(entries, period, RankSort.most).take(3).toList();
    final nudge = forgottenFavourite(entries, today);

    final change = summary.previousTimes == null
        ? null
        : summary.times > summary.previousTimes!
        ? '▲ ${l10n.statsMore(summary.times - summary.previousTimes!)}'
        : summary.times < summary.previousTimes!
        ? '▼ ${l10n.statsLess(summary.previousTimes! - summary.times)}'
        : l10n.statsSame;

    return ListView(
      key: const Key('stats-overview'),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Kpi(
                        key: const Key('kpi-times'),
                        value: '${summary.times}',
                        label: l10n.statsKpiTimes,
                        sub: change,
                        strong: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Kpi(
                        key: const Key('kpi-recipes'),
                        value: '${summary.recipes}',
                        label: l10n.statsKpiRecipes,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Kpi(
                        key: const Key('kpi-servings'),
                        value: '${summary.servings}',
                        label: l10n.statsKpiServings,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Kpi(
                        key: const Key('kpi-streak'),
                        value: l10n.statsDays(summary.longestStreak),
                        label: l10n.statsKpiStreak,
                        sub: l10n.statsStreakNow(
                          l10n.statsDays(summary.currentStreak),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (summary.times == 0)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.statsNothingInPeriod,
              key: const Key('stats-none'),
              textAlign: TextAlign.center,
            ),
          )
        else ...[
          StatsHeading(switch (period.kind) {
            PeriodKind.week => l10n.statsByDay,
            PeriodKind.month => l10n.statsByWeek,
            PeriodKind.year => l10n.statsByMonth,
            PeriodKind.all => l10n.statsByYear,
          }),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: BarChart(
              values: [for (final b in bars) b.count],
              labels: [
                for (final b in bars) bucketLabel(period.kind, b, locale),
              ],
            ),
          ),
          if (top.isNotEmpty) ...[
            StatsHeading(l10n.statsMostCooked),
            _Podium(top: top, onOpen: onOpenRecipe),
          ],
        ],
        if (nudge != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: InkWell(
              key: const Key('stats-nudge'),
              borderRadius: BorderRadius.circular(18),
              onTap: () => onOpenRecipe(nudge.recipeId),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: statsSoft(context), width: 2),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_outline_rounded),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.statsForgottenNudge(
                              nudge.name,
                              l10n.statsDays(
                                dayOf(today).difference(nudge.last).inDays,
                              ),
                            ),
                            style: const TextStyle(fontSize: 14, height: 1.3),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.statsOpenRecipe,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: statsColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    super.key,
    required this.value,
    required this.label,
    this.sub,
    this.strong = false,
  });

  final String value;
  final String label;
  final String? sub;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final fg = strong ? Colors.white : Theme.of(context).colorScheme.onSurface;
    final muted = strong
        ? Colors.white.withValues(alpha: 0.85)
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      constraints: const BoxConstraints(minHeight: 96),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: strong ? statsColor : zebraColor(context, AppArea.cooked, 1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                height: 1.1,
                color: fg,
              ),
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
          if (sub != null)
            Text(
              sub!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: muted),
            ),
        ],
      ),
    );
  }
}

/// The top three as a podium, first place in the middle.
class _Podium extends StatelessWidget {
  const _Podium({required this.top, required this.onOpen});

  final List<RecipeStat> top;
  final void Function(String recipeId) onOpen;

  @override
  Widget build(BuildContext context) {
    final order = [
      if (top.length > 1) 1,
      0,
      if (top.length > 2) 2,
    ]; // 2nd, 1st, 3rd
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final i in order)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: InkWell(
                  key: Key('podium-${top[i].recipeId}'),
                  onTap: () => onOpen(top[i].recipeId),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        top[i].name,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: [120.0, 92.0, 70.0][i],
                        decoration: BoxDecoration(
                          color: i == 0 ? statsColor : statsSoft(context),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(16),
                            bottom: Radius.circular(6),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                color: i == 0 ? Colors.white : null,
                              ),
                            ),
                            Text(
                              '${top[i].count}×',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: i == 0 ? Colors.white : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
