import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../../home/providers/home_providers.dart';
import '../../people/providers/people_providers.dart';
import '../logic/stats_logic.dart';
import '../providers/cooking_log_providers.dart';
import '../widgets/stats_breakdown.dart';
import '../widgets/stats_calendar.dart';
import '../widgets/stats_overview.dart';
import '../widgets/stats_ranking.dart';

/// What have I cooked: four tabs (overview, ranking, calendar, breakdown) over one period picker, all worked out
/// from the local cooking log, so it works offline.
class CookingStatsScreen extends ConsumerStatefulWidget {
  const CookingStatsScreen({super.key});

  @override
  ConsumerState<CookingStatsScreen> createState() => _CookingStatsScreenState();
}

class _CookingStatsScreenState extends ConsumerState<CookingStatsScreen> {
  static const _calendarTab = 2;

  int _tab = 0;
  PeriodKind _kind = PeriodKind.month;
  late DateTime _anchor = ref.read(homeClockProvider)();
  RankSort _sort = RankSort.most;
  StatFilter _filter = const StatFilter();

  /// The calendar always shows a month, whatever period the other tabs use.
  PeriodKind get _shownKind => _tab == _calendarTab ? PeriodKind.month : _kind;

  StatsPeriod get _period => periodFor(_shownKind, _anchor);

  void _shift(int by) =>
      setState(() => _anchor = shiftPeriod(_period, by).start);

  String _periodLabel(
    AppLocalizations l10n,
    StatsPeriod p,
    String locale,
  ) => switch (p.kind) {
    PeriodKind.week => () {
      final last = DateTime(p.end.year, p.end.month, p.end.day - 1);
      return '${DateFormat.MMMd(locale).format(p.start)} – ${DateFormat.MMMd(locale).format(last)}';
    }(),
    PeriodKind.month =>
      toBeginningOfSentenceCase(
            DateFormat.yMMMM(locale).format(p.start),
            locale,
          ) ??
          '',
    PeriodKind.year => '${p.start.year}',
    PeriodKind.all => l10n.statsPeriodAll,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final entries = ref.watch(statEntriesProvider);
    final names =
        ref.watch(peopleNamesProvider).value ?? const <String, String>{};
    final today = ref.watch(homeClockProvider)();
    final period = _period;
    void open(String recipeId) => context.push('/recipes/$recipeId');

    return Scaffold(
      appBar: AreaAppBar(
        area: AppArea.cooked,
        title: l10n.statsTitle,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/'),
        ),
        belowHeight: 34 + 12 + 36,
        below: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (i, label) in [
                    l10n.statsTabOverview,
                    l10n.statsTabRanking,
                    l10n.statsTabCalendar,
                    l10n.statsTabBreakdown,
                  ].indexed)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        key: Key('stats-tab-$i'),
                        borderRadius: BorderRadius.circular(17),
                        onTap: () => setState(() => _tab = i),
                        child: Container(
                          height: 34,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _tab == i
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _tab == i
                                  ? areaStyles[AppArea.cooked]!.color
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              height: 36,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('period-previous'),
                    tooltip: l10n.statsPeriodPrevious,
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.chevron_left, color: Colors.white),
                    onPressed: period.kind == PeriodKind.all
                        ? null
                        : () => _shift(-1),
                  ),
                  Expanded(
                    child: _tab == _calendarTab
                        ? Center(
                            child: _PeriodText(
                              _periodLabel(l10n, period, locale),
                            ),
                          )
                        : PopupMenuButton<PeriodKind>(
                            key: const Key('period-kind'),
                            initialValue: _kind,
                            onSelected: (k) => setState(() => _kind = k),
                            itemBuilder: (_) => [
                              for (final (k, label) in [
                                (PeriodKind.week, l10n.statsPeriodWeek),
                                (PeriodKind.month, l10n.statsPeriodMonth),
                                (PeriodKind.year, l10n.statsPeriodYear),
                                (PeriodKind.all, l10n.statsPeriodAll),
                              ])
                                PopupMenuItem(
                                  key: Key('period-${k.name}'),
                                  value: k,
                                  child: Text(label),
                                ),
                            ],
                            child: Center(
                              child: _PeriodText(
                                _periodLabel(l10n, period, locale),
                                dropdown: true,
                              ),
                            ),
                          ),
                  ),
                  IconButton(
                    key: const Key('period-next'),
                    tooltip: l10n.statsPeriodNext,
                    padding: EdgeInsets.zero,
                    icon: const Icon(Icons.chevron_right, color: Colors.white),
                    onPressed: period.kind == PeriodKind.all
                        ? null
                        : () => _shift(1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: entries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.errorsUnknown)),
        data: (all) {
          if (all.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l10n.statsEmpty, textAlign: TextAlign.center),
              ),
            );
          }
          return switch (_tab) {
            0 => StatsOverview(
              entries: all,
              period: period,
              today: today,
              onOpenRecipe: open,
            ),
            1 => StatsRanking(
              entries: all,
              period: period,
              today: today,
              names: names,
              sort: _sort,
              filter: _filter,
              onSort: (s) => setState(() => _sort = s),
              onFilter: (f) => setState(() => _filter = f),
              onOpenRecipe: open,
            ),
            2 => StatsCalendar(
              entries: all,
              month: period.start,
              today: today,
              names: names,
              onOpenRecipe: open,
            ),
            _ => StatsBreakdown(entries: all, period: period, names: names),
          };
        },
      ),
    );
  }
}

class _PeriodText extends StatelessWidget {
  const _PeriodText(this.text, {this.dropdown = false});

  final String text;
  final bool dropdown;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: Text(
          text,
          key: const Key('period-label'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
      if (dropdown) const Icon(Icons.arrow_drop_down, color: Colors.white),
    ],
  );
}
