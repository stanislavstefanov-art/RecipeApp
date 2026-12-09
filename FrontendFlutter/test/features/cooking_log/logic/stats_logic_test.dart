import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_flutter/features/cooking_log/logic/stats_logic.dart';

StatEntry e(String recipe, String date, {int servings = 2, List<String> cooks = const [], int? type, int? origin, double? stars}) =>
    StatEntry(
      id: '$recipe$date',
      recipeId: recipe,
      name: recipe,
      date: DateTime.parse(date),
      servings: servings,
      cooks: cooks,
      type: type,
      origin: origin,
      stars: stars,
    );

void main() {
  final dec = periodFor(PeriodKind.month, DateTime(2026, 12, 9));

  group('periods', () {
    test('a week starts on Monday', () {
      final w = periodFor(PeriodKind.week, DateTime(2026, 12, 9)); // a Wednesday
      expect(w.start, DateTime(2026, 12, 7));
      expect(w.end, DateTime(2026, 12, 14));
      expect(w.days, 7);
    });

    test('a month and a year cover their whole span and shifting crosses the boundary', () {
      expect(dec.start, DateTime(2026, 12));
      expect(dec.end, DateTime(2027, 1));
      expect(shiftPeriod(dec, 1).start, DateTime(2027, 1));
      expect(shiftPeriod(dec, -12).start, DateTime(2025, 12));
      expect(shiftPeriod(periodFor(PeriodKind.year, DateTime(2026, 5)), -1).start, DateTime(2025));
      expect(shiftPeriod(periodFor(PeriodKind.week, DateTime(2026, 1, 1)), -1).start, DateTime(2025, 12, 22));
    });

    test('all time has no neighbours', () {
      final all = periodFor(PeriodKind.all, DateTime(2026, 12, 9));
      expect(shiftPeriod(all, 1), same(all));
      expect(all.contains(DateTime(2001)), isTrue);
    });

    test('the end day is not inside the period', () {
      expect(dec.contains(DateTime(2026, 12, 31)), isTrue);
      expect(dec.contains(DateTime(2027, 1, 1)), isFalse);
      expect(dec.contains(DateTime(2026, 11, 30)), isFalse);
    });
  });

  group('summary', () {
    final all = [
      e('soup', '2026-11-30'),
      e('soup', '2026-12-01', servings: 4),
      e('stew', '2026-12-02'),
      e('soup', '2026-12-03'),
      e('pie', '2026-12-08'),
      e('pie', '2026-12-09'),
    ];

    test('counts times, different recipes and servings in the period, and compares with the one before', () {
      final s = summarize(all, dec, DateTime(2026, 12, 9));
      expect(s.times, 5);
      expect(s.recipes, 3);
      expect(s.servings, 4 + 2 + 2 + 2 + 2);
      expect(s.previousTimes, 1);
    });

    test('streaks: the longest inside the period, and the one that ends today', () {
      final s = summarize(all, dec, DateTime(2026, 12, 9));
      expect(s.longestStreak, 3, reason: '1, 2 and 3 December');
      expect(s.currentStreak, 2, reason: '8 and 9 December');
    });

    test('the current streak may end yesterday, so it does not read 0 every morning', () {
      expect(currentStreak({DateTime(2026, 12, 8), DateTime(2026, 12, 7)}, DateTime(2026, 12, 9)), 2);
      expect(currentStreak({DateTime(2026, 12, 6)}, DateTime(2026, 12, 9)), 0);
    });

    test('all time compares with nothing', () {
      expect(summarize(all, periodFor(PeriodKind.all, DateTime(2026, 12, 9)), DateTime(2026, 12, 9)).previousTimes, isNull);
    });

    test('nothing cooked gives zeros', () {
      final s = summarize(const [], dec, DateTime(2026, 12, 9));
      expect([s.times, s.recipes, s.servings, s.longestStreak, s.currentStreak], [0, 0, 0, 0, 0]);
    });
  });

  group('buckets', () {
    test('a month is split in 7-day weeks, the last one shorter', () {
      final b = buckets([e('a', '2026-12-01'), e('a', '2026-12-07'), e('a', '2026-12-08'), e('a', '2026-12-31')], dec);
      expect(b.map((x) => x.count), [2, 1, 0, 0, 1]);
      expect(b.last.from, DateTime(2026, 12, 29));
      expect(b.last.to, DateTime(2026, 12, 31));
    });

    test('a short February has four weeks', () {
      expect(buckets(const [], periodFor(PeriodKind.month, DateTime(2027, 2, 10))).length, 4);
    });

    test('a week has seven days, a year twelve months, all time one bar per year', () {
      expect(buckets(const [], periodFor(PeriodKind.week, DateTime(2026, 12, 9))).length, 7);
      final year = buckets([e('a', '2026-03-05'), e('a', '2026-03-06')], periodFor(PeriodKind.year, DateTime(2026, 6)));
      expect(year.length, 12);
      expect(year[2].count, 2);
      final all = buckets([e('a', '2024-01-01'), e('a', '2026-05-05')], periodFor(PeriodKind.all, DateTime(2026)));
      expect(all.map((x) => x.count), [1, 0, 1]);
    });
  });

  group('ranking', () {
    final all = [
      e('soup', '2026-12-01', type: 2, origin: 1, stars: 4.5, cooks: ['ann']),
      e('soup', '2026-12-05', type: 2, origin: 1, stars: 4.5, cooks: ['ann', 'bob']),
      e('stew', '2026-12-03', type: 1, origin: 1, stars: 3),
      e('pie', '2026-10-01', type: 1, origin: 2, stars: 4.9, cooks: ['bob']),
      e('pie', '2026-12-08', type: 1, origin: 2, stars: 4.9),
      e('dip', '2026-12-09', type: 3),
      e('old', '2026-08-01', type: 1, origin: 1, stars: 4.8),
    ];

    test('most cooked: by count in the period, ties by the latest', () {
      expect(rank(all, dec, RankSort.most).map((r) => r.recipeId), ['soup', 'dip', 'pie', 'stew']);
    });

    test('forgotten: longest since last cooked first, over all time', () {
      expect(rank(all, dec, RankSort.forgotten).map((r) => r.recipeId), ['old', 'stew', 'soup', 'pie', 'dip']);
    });

    test('new: recipes first cooked inside the period, newest first', () {
      expect(rank(all, dec, RankSort.newest).map((r) => r.recipeId), ['dip', 'stew', 'soup']);
    });

    test('best rated: highest stars first, unrated left out', () {
      expect(rank(all, dec, RankSort.best).map((r) => r.recipeId), ['pie', 'soup', 'stew']);
    });

    test('filters by type, cuisine and who cooked, and say whether any is on', () {
      expect(rank(all, dec, RankSort.most, const StatFilter(type: 1)).map((r) => r.recipeId), ['pie', 'stew']);
      expect(rank(all, dec, RankSort.most, const StatFilter(origin: 2)).map((r) => r.recipeId), ['pie']);
      expect(rank(all, dec, RankSort.most, const StatFilter(cook: 'bob')).map((r) => r.recipeId), ['soup']);
      expect(const StatFilter().isActive, isFalse);
      expect(const StatFilter(cook: 'x').isActive, isTrue);
    });

    test('a forgotten favourite is well rated and not cooked for two months', () {
      final r = forgottenFavourite(all, DateTime(2026, 12, 9));
      expect(r?.recipeId, 'old');
      expect(forgottenFavourite(all, DateTime(2026, 8, 20)), isNull, reason: 'nothing is that old yet');
      expect(forgottenFavourite([e('x', '2026-01-01', stars: 3.9)], DateTime(2026, 12, 9)), isNull);
    });
  });

  group('breakdown and calendar', () {
    final all = [
      e('soup', '2026-12-05', type: 2, origin: 1, cooks: ['ann', 'bob']), // a Saturday
      e('stew', '2026-12-06', type: 1, origin: 1), // a Sunday
      e('pie', '2026-12-06', type: 1, origin: 2, cooks: ['ann']),
      e('gone', '2026-12-07'),
      e('old', '2026-11-01', type: 1),
    ];

    test('counts by type, cuisine, cook and weekday inside the period', () {
      final b = breakdown(all, dec);
      expect(b.byType, {2: 1, 1: 2, null: 1});
      expect(b.byOrigin, {1: 2, 2: 1, null: 1});
      expect(b.byCook, {'ann': 2, 'bob': 1, null: 2});
      expect(b.byWeekday, [1, 0, 0, 0, 0, 1, 2]);
      expect(b.total, 4);
    });

    test('groups a month by day of month', () {
      final days = byDayOfMonth(all, DateTime(2026, 12));
      expect(days.keys.toSet(), {5, 6, 7});
      expect(days[6]!.length, 2);
    });
  });
}
