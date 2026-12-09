/// Everything the statistics tabs show, worked out from plain data so it is easy to test: no database, no widgets.
/// Dates are local calendar days (a `DateTime` at midnight), the way the cooking log stores them.
library;

/// One "I cooked this", joined with what the phone knows about the recipe ([type], [origin] and [stars] are null
/// when the recipe is no longer on the phone or has no rating).
class StatEntry {
  const StatEntry({
    required this.id,
    required this.recipeId,
    required this.name,
    required this.date,
    required this.servings,
    this.cooks = const [],
    this.type,
    this.origin,
    this.stars,
  });

  final String id;
  final String recipeId;
  final String name;
  final DateTime date;
  final int servings;

  /// Person ids recorded as having cooked it.
  final List<String> cooks;
  final int? type;
  final int? origin;
  final double? stars;
}

enum PeriodKind { week, month, year, all }

/// A run of days: [start] inclusive, [end] exclusive.
class StatsPeriod {
  const StatsPeriod(this.kind, this.start, this.end);

  final PeriodKind kind;
  final DateTime start;
  final DateTime end;

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  int get days => end.difference(start).inDays;
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// The week (Monday first), month or year around [anchor]; [PeriodKind.all] ignores it.
StatsPeriod periodFor(PeriodKind kind, DateTime anchor) {
  final a = dayOf(anchor);
  return switch (kind) {
    PeriodKind.week => () {
      final monday = DateTime(a.year, a.month, a.day - (a.weekday - 1));
      return StatsPeriod(
        kind,
        monday,
        DateTime(monday.year, monday.month, monday.day + 7),
      );
    }(),
    PeriodKind.month => StatsPeriod(
      kind,
      DateTime(a.year, a.month),
      DateTime(a.year, a.month + 1),
    ),
    PeriodKind.year => StatsPeriod(
      kind,
      DateTime(a.year),
      DateTime(a.year + 1),
    ),
    PeriodKind.all => StatsPeriod(kind, DateTime(1970), DateTime(9999)),
  };
}

/// The period [by] steps away (negative = earlier). [PeriodKind.all] has no neighbours and stays as it is.
StatsPeriod shiftPeriod(StatsPeriod p, int by) => switch (p.kind) {
  PeriodKind.week => periodFor(
    p.kind,
    DateTime(p.start.year, p.start.month, p.start.day + 7 * by),
  ),
  PeriodKind.month => periodFor(
    p.kind,
    DateTime(p.start.year, p.start.month + by),
  ),
  PeriodKind.year => periodFor(p.kind, DateTime(p.start.year + by)),
  PeriodKind.all => p,
};

List<StatEntry> inPeriod(List<StatEntry> entries, StatsPeriod p) => [
  for (final e in entries)
    if (p.contains(e.date)) e,
];

class Summary {
  const Summary({
    required this.times,
    required this.recipes,
    required this.servings,
    required this.longestStreak,
    required this.currentStreak,
    required this.previousTimes,
  });

  final int times;
  final int recipes;
  final int servings;

  /// Longest run of consecutive days with cooking inside the period.
  final int longestStreak;

  /// The run that ends today (or yesterday, so it does not drop to 0 each morning), over all entries.
  final int currentStreak;

  /// Entries in the period before this one; null for [PeriodKind.all].
  final int? previousTimes;
}

Summary summarize(List<StatEntry> all, StatsPeriod p, DateTime today) {
  final mine = inPeriod(all, p);
  return Summary(
    times: mine.length,
    recipes: {for (final e in mine) e.recipeId}.length,
    servings: mine.fold(0, (sum, e) => sum + e.servings),
    longestStreak: longestStreak({for (final e in mine) e.date}),
    currentStreak: currentStreak({for (final e in all) e.date}, today),
    previousTimes: p.kind == PeriodKind.all
        ? null
        : inPeriod(all, shiftPeriod(p, -1)).length,
  );
}

int longestStreak(Set<DateTime> days) {
  var best = 0;
  for (final d in days) {
    // Only count from the start of a run.
    if (days.contains(DateTime(d.year, d.month, d.day - 1))) {
      continue;
    }
    var length = 1;
    while (days.contains(DateTime(d.year, d.month, d.day + length))) {
      length++;
    }
    if (length > best) best = length;
  }
  return best;
}

int currentStreak(Set<DateTime> days, DateTime today) {
  final t = dayOf(today);
  var d = days.contains(t) ? t : DateTime(t.year, t.month, t.day - 1);
  var length = 0;
  while (days.contains(d)) {
    length++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return length;
}

/// A bar of the "how often" chart: [from]..[to] inclusive.
class Bucket {
  const Bucket(this.from, this.to, this.count);

  final DateTime from;
  final DateTime to;
  final int count;
}

/// The chart bars for a period: days of a week, weeks of a month (1–7, 8–14, ...), months of a year, years for all.
List<Bucket> buckets(List<StatEntry> all, StatsPeriod p) {
  final spans = <(DateTime, DateTime)>[];
  switch (p.kind) {
    case PeriodKind.week:
      for (var i = 0; i < 7; i++) {
        final d = DateTime(p.start.year, p.start.month, p.start.day + i);
        spans.add((d, d));
      }
    case PeriodKind.month:
      final last = DateTime(p.end.year, p.end.month, 0).day;
      for (var from = 1; from <= last; from += 7) {
        final to = from + 6 > last ? last : from + 6;
        spans.add((
          DateTime(p.start.year, p.start.month, from),
          DateTime(p.start.year, p.start.month, to),
        ));
      }
    case PeriodKind.year:
      for (var m = 1; m <= 12; m++) {
        spans.add((
          DateTime(p.start.year, m),
          DateTime(p.start.year, m + 1, 0),
        ));
      }
    case PeriodKind.all:
      if (all.isEmpty) break;
      final first = all.map((e) => e.date.year).reduce((a, b) => a < b ? a : b);
      final last = all.map((e) => e.date.year).reduce((a, b) => a > b ? a : b);
      for (var y = first; y <= last; y++) {
        spans.add((DateTime(y), DateTime(y, 12, 31)));
      }
  }
  return [
    for (final (from, to) in spans)
      Bucket(
        from,
        to,
        all.where((e) => !e.date.isBefore(from) && !e.date.isAfter(to)).length,
      ),
  ];
}

/// One recipe with what the ranking needs.
class RecipeStat {
  const RecipeStat({
    required this.recipeId,
    required this.name,
    required this.count,
    required this.first,
    required this.last,
    this.type,
    this.origin,
    this.stars,
  });

  final String recipeId;
  final String name;
  final int count;
  final DateTime first;
  final DateTime last;
  final int? type;
  final int? origin;
  final double? stars;
}

List<RecipeStat> perRecipe(List<StatEntry> entries) {
  final groups = <String, List<StatEntry>>{};
  for (final e in entries) {
    (groups[e.recipeId] ??= []).add(e);
  }
  return [
    for (final g in groups.values)
      RecipeStat(
        recipeId: g.first.recipeId,
        name: g.first.name,
        count: g.length,
        first: g.map((e) => e.date).reduce((a, b) => a.isBefore(b) ? a : b),
        last: g.map((e) => e.date).reduce((a, b) => a.isAfter(b) ? a : b),
        type: g.first.type,
        origin: g.first.origin,
        stars: g.first.stars,
      ),
  ];
}

enum RankSort { most, forgotten, newest, best }

class StatFilter {
  const StatFilter({this.type, this.origin, this.cook});

  final int? type;
  final int? origin;
  final String? cook;

  bool get isActive => type != null || origin != null || cook != null;

  bool allows(StatEntry e) =>
      (type == null || e.type == type) &&
      (origin == null || e.origin == origin) &&
      (cook == null || e.cooks.contains(cook));
}

/// The ranking tab. [most] and [best] look at the period; [forgotten] ranks by the longest time since the recipe was
/// last cooked (over everything); [newest] lists recipes first cooked inside the period.
List<RecipeStat> rank(
  List<StatEntry> all,
  StatsPeriod p,
  RankSort sort, [
  StatFilter filter = const StatFilter(),
]) {
  final allowed = [
    for (final e in all)
      if (filter.allows(e)) e,
  ];
  switch (sort) {
    case RankSort.most:
      return perRecipe(inPeriod(allowed, p))..sort(_byCountThenLast);
    case RankSort.best:
      return [
        for (final r in perRecipe(inPeriod(allowed, p)))
          if (r.stars != null) r,
      ]..sort((a, b) {
        final byStars = b.stars!.compareTo(a.stars!);
        return byStars != 0 ? byStars : _byCountThenLast(a, b);
      });
    case RankSort.forgotten:
      return perRecipe(allowed)..sort((a, b) => a.last.compareTo(b.last));
    case RankSort.newest:
      return [
        for (final r in perRecipe(allowed))
          if (p.contains(r.first)) r,
      ]..sort((a, b) => b.first.compareTo(a.first));
  }
}

int _byCountThenLast(RecipeStat a, RecipeStat b) {
  final byCount = b.count.compareTo(a.count);
  return byCount != 0 ? byCount : b.last.compareTo(a.last);
}

/// A well-liked recipe (4 stars or more) that has not been cooked for [minDays] days, the one longest ago.
RecipeStat? forgottenFavourite(
  List<StatEntry> all,
  DateTime today, {
  int minDays = 60,
}) {
  final t = dayOf(today);
  final candidates = [
    for (final r in perRecipe(all))
      if ((r.stars ?? 0) >= 4 && t.difference(r.last).inDays >= minDays) r,
  ]..sort((a, b) => a.last.compareTo(b.last));
  return candidates.firstOrNull;
}

/// Counts for the breakdown tab, inside the period. [cooks] counts each recorded cook once per entry.
class Breakdown {
  const Breakdown({
    required this.byType,
    required this.byOrigin,
    required this.byCook,
    required this.byWeekday,
  });

  /// Keyed by the recipe's type/origin; null = recipe no longer on the phone.
  final Map<int?, int> byType;
  final Map<int?, int> byOrigin;

  /// Keyed by person id; null = nobody recorded.
  final Map<String?, int> byCook;

  /// Index 0 = Monday .. 6 = Sunday.
  final List<int> byWeekday;

  int get total => byType.values.fold(0, (a, b) => a + b);
}

Breakdown breakdown(List<StatEntry> all, StatsPeriod p) {
  final byType = <int?, int>{};
  final byOrigin = <int?, int>{};
  final byCook = <String?, int>{};
  final byWeekday = List.filled(7, 0);
  for (final e in inPeriod(all, p)) {
    byType[e.type] = (byType[e.type] ?? 0) + 1;
    byOrigin[e.origin] = (byOrigin[e.origin] ?? 0) + 1;
    if (e.cooks.isEmpty) {
      byCook[null] = (byCook[null] ?? 0) + 1;
    } else {
      for (final c in e.cooks) {
        byCook[c] = (byCook[c] ?? 0) + 1;
      }
    }
    byWeekday[e.date.weekday - 1]++;
  }
  return Breakdown(
    byType: byType,
    byOrigin: byOrigin,
    byCook: byCook,
    byWeekday: byWeekday,
  );
}

/// Entries per day of [month] (the first of the month), day number -> entries that day.
Map<int, List<StatEntry>> byDayOfMonth(List<StatEntry> all, DateTime month) {
  final out = <int, List<StatEntry>>{};
  for (final e in all) {
    if (e.date.year == month.year && e.date.month == month.month) {
      (out[e.date.day] ??= []).add(e);
    }
  }
  return out;
}
