import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/area_style.dart';
import '../../../core/theme/area_widgets.dart';
import '../logic/stats_logic.dart';
import 'stats_widgets.dart';

/// A month grid coloured by how many times you cooked each day. Tap a day to list what was cooked.
class StatsCalendar extends StatefulWidget {
  const StatsCalendar({
    super.key,
    required this.entries,
    required this.month,
    required this.today,
    required this.names,
    required this.onOpenRecipe,
  });

  final List<StatEntry> entries;

  /// The first day of the month to show.
  final DateTime month;
  final DateTime today;
  final Map<String, String> names;
  final void Function(String recipeId) onOpenRecipe;

  @override
  State<StatsCalendar> createState() => _StatsCalendarState();
}

class _StatsCalendarState extends State<StatsCalendar> {
  int? _picked;

  /// The day shown below the grid: the one tapped, else today when it is in this month.
  int? get _selected {
    final m = widget.month;
    final t = dayOf(widget.today);
    return _picked ?? (t.year == m.year && t.month == m.month ? t.day : null);
  }

  @override
  void didUpdateWidget(StatsCalendar old) {
    super.didUpdateWidget(old);
    if (old.month != widget.month) _picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final m = widget.month;
    final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
    final byDay = byDayOfMonth(widget.entries, m);
    final today = dayOf(widget.today);
    final isToday = today.year == m.year && today.month == m.month;
    final elapsed = isToday
        ? today.day
        : (DateTime(m.year, m.month).isBefore(DateTime(today.year, today.month))
              ? daysInMonth
              : 0);
    final streak = currentStreak({
      for (final e in widget.entries) e.date,
    }, widget.today);
    final selected = _selected;
    final chosen = selected == null
        ? const <StatEntry>[]
        : (byDay[selected] ?? const <StatEntry>[]);
    final scheme = Theme.of(context).colorScheme;
    final empty = scheme.surfaceContainerHighest;
    final weekdayHeads = [
      for (var i = 0; i < 7; i++)
        DateFormat.E(locale).format(DateTime(2026, 12, 7 + i)),
    ]; // Monday first

    return ListView(
      key: const Key('stats-calendar'),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            children: [
              Row(
                children: [
                  for (final d in weekdayHeads)
                    Expanded(
                      child: Text(
                        d,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 0.9,
                children: [
                  for (
                    var i = 0;
                    i < DateTime(m.year, m.month).weekday - 1;
                    i++
                  )
                    const SizedBox.shrink(),
                  for (var d = 1; d <= daysInMonth; d++)
                    _Day(
                      key: Key('day-$d'),
                      day: d,
                      count: byDay[d]?.length ?? 0,
                      isToday: isToday && d == today.day,
                      isSelected: d == selected,
                      empty: empty,
                      future: isToday ? d > today.day : elapsed == 0,
                      onTap: () => setState(() => _picked = d),
                    ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (streak > 0)
                AreaPill(
                  key: const Key('calendar-streak'),
                  area: AppArea.cooked,
                  text: '🔥 ${l10n.statsStreakChip(l10n.statsDays(streak))}',
                ),
              if (elapsed > 0)
                AreaPill(
                  key: const Key('calendar-days'),
                  area: AppArea.cooked,
                  text: l10n.statsDaysWithCooking(
                    byDay.keys.where((d) => d <= elapsed).length,
                    elapsed,
                  ),
                ),
            ],
          ),
        ),
        if (selected == null)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l10n.statsPickDay, textAlign: TextAlign.center),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Text(
              DateFormat.MMMMEEEEd(
                locale,
              ).format(DateTime(m.year, m.month, selected)).toUpperCase(),
              key: const Key('calendar-selected'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: statsColor,
              ),
            ),
          ),
          if (chosen.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text(
                l10n.statsNothingInPeriod,
                key: const Key('calendar-none'),
              ),
            ),
          for (final (i, e) in chosen.indexed)
            ListTile(
              key: Key('entry-${e.id}'),
              tileColor: zebraColor(context, AppArea.cooked, i),
              title: Text(
                e.name,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                [
                  l10n.statsServings(e.servings),
                  if (e.cooks.isNotEmpty)
                    l10n.statsCookedBy(
                      e.cooks.map((c) => widget.names[c] ?? '?').join(', '),
                    ),
                ].join(' · '),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => widget.onOpenRecipe(e.recipeId),
            ),
        ],
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    super.key,
    required this.day,
    required this.count,
    required this.isToday,
    required this.isSelected,
    required this.empty,
    required this.future,
    required this.onTap,
  });

  final int day;
  final int count;
  final bool isToday;
  final bool isSelected;
  final Color empty;
  final bool future;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strong = count >= 2;
    final bg = strong ? statsColor : (count == 1 ? statsSoft(context) : empty);
    final fg = strong
        ? Colors.white
        : (future && count == 0
              ? Theme.of(context).colorScheme.outline
              : Theme.of(context).colorScheme.onSurface);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: isSelected || isToday
              ? Border.all(
                  color: isSelected
                      ? Theme.of(context).colorScheme.onSurface
                      : statsColor,
                  width: 2,
                )
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$day',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 5,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < (count > 3 ? 3 : count); i++)
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        color: fg,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
