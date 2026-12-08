import '../../../core/db/app_database.dart';

/// The numbers the home screen shows, all from the phone's own database (FL-17).
class HomeSummary {
  const HomeSummary({
    this.recipes = 0,
    this.plans = 0,
    this.toBuy = 0,
    this.timesCooked = 0,
    this.mostCooked,
    this.people = 0,
    this.monthSpend,
  });

  final int recipes;
  final int plans;

  /// Items not yet bought, over all lists.
  final int toBuy;
  final int timesCooked;
  final String? mostCooked;
  final int people;

  /// This month's spending in the currency used most this month; null when nothing was spent.
  final MoneyTotal? monthSpend;
}

class MoneyTotal {
  const MoneyTotal(this.cents, this.currency);

  final int cents;
  final String currency;
}

/// `yyyy-MM-dd`, the way plans, expenses and the cooking log store a day.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The total for [now]'s month in the currency with the most expenses that month (on a tie, the larger total).
/// Mixing currencies into one number would be wrong, and one line is all the home screen has room for.
MoneyTotal? monthSpend(Iterable<ExpenseRow> rows, DateTime now) {
  final prefix = dayKey(now).substring(0, 8);
  final cents = <String, int>{};
  final counts = <String, int>{};
  for (final r in rows) {
    if (!r.expenseDate.startsWith(prefix)) continue;
    cents[r.currency] = (cents[r.currency] ?? 0) + r.amountCents;
    counts[r.currency] = (counts[r.currency] ?? 0) + 1;
  }
  if (cents.isEmpty) return null;
  final best = counts.keys.reduce((a, b) {
    final byCount = counts[a]!.compareTo(counts[b]!);
    if (byCount != 0) return byCount > 0 ? a : b;
    return cents[a]! >= cents[b]! ? a : b;
  });
  return MoneyTotal(cents[best]!, best);
}
