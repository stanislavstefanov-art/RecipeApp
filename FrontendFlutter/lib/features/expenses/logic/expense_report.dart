/// The monthly picture, computed on the phone from the expenses it already has (so it works offline). Pure.
class ExpenseLine {
  const ExpenseLine({required this.amountCents, required this.currency, required this.category, required this.date});

  final int amountCents;
  final String currency;
  final int category;

  /// `yyyy-MM-dd`.
  final String date;
}

class CurrencyTotal {
  const CurrencyTotal({required this.currency, required this.totalCents, required this.byCategory});

  final String currency;
  final int totalCents;

  /// Category -> cents, biggest first.
  final Map<int, int> byCategory;
}

/// Totals for one month, one entry per currency (amounts in different currencies are never added together), biggest
/// total first. [month] is 1..12.
List<CurrencyTotal> monthlyReport(Iterable<ExpenseLine> lines, {required int year, required int month}) {
  final prefix = '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';
  final totals = <String, int>{};
  final categories = <String, Map<int, int>>{};

  for (final l in lines) {
    if (!l.date.startsWith(prefix)) continue;
    totals[l.currency] = (totals[l.currency] ?? 0) + l.amountCents;
    final byCategory = categories.putIfAbsent(l.currency, () => {});
    byCategory[l.category] = (byCategory[l.category] ?? 0) + l.amountCents;
  }

  return [
    for (final e in totals.entries)
      CurrencyTotal(
        currency: e.key,
        totalCents: e.value,
        byCategory: Map.fromEntries(categories[e.key]!.entries.toList()..sort((a, b) => b.value.compareTo(a.value))),
      ),
  ]..sort((a, b) => b.totalCents.compareTo(a.totalCents));
}

/// "12.50", with the cents never rounded away. Locale-independent: the screen formats the grouping itself.
String centsToDecimal(int cents) {
  final sign = cents < 0 ? '-' : '';
  final abs = cents.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// Parses what a person types ("12,5", "12.50", " 7 ") into whole cents. Null when it is not a positive amount with at
/// most two decimals.
int? parseAmountToCents(String? text) {
  final t = (text ?? '').trim().replaceAll(',', '.');
  final match = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(t);
  if (match == null) return null;
  final cents = int.parse(match.group(1)!) * 100 + int.parse((match.group(2) ?? '').padRight(2, '0'));
  return cents > 0 ? cents : null;
}
