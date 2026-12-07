/// Wire shapes of `GET /api/expenses/sync`.
class ExpenseDto {
  const ExpenseDto({
    required this.id,
    required this.householdId,
    required this.amountCents,
    required this.currency,
    required this.expenseDate,
    required this.category,
    required this.description,
    required this.sourceType,
    required this.sourceReferenceId,
    required this.createdAt,
  });

  factory ExpenseDto.fromJson(Map<String, dynamic> j) => ExpenseDto(
        id: j['id'] as String,
        householdId: j['householdId'] as String?,
        amountCents: ((j['amount'] as num) * 100).round(),
        currency: j['currency'] as String,
        expenseDate: j['expenseDate'] as String,
        category: j['category'] as int,
        description: j['description'] as String? ?? '',
        sourceType: j['sourceType'] as int? ?? 1,
        sourceReferenceId: j['sourceReferenceId'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String).toUtc(),
      );

  final String id;
  final String? householdId;
  final int amountCents;
  final String currency;
  final String expenseDate;
  final int category;
  final String description;
  final int sourceType;
  final String? sourceReferenceId;
  final DateTime createdAt;
}

class ExpenseSyncPage {
  const ExpenseSyncPage({required this.serverTime, required this.items, required this.liveIds});

  factory ExpenseSyncPage.fromJson(Map<String, dynamic> j) => ExpenseSyncPage(
        serverTime: DateTime.parse(j['serverTime'] as String).toUtc(),
        items: [for (final i in j['items'] as List) ExpenseDto.fromJson(i as Map<String, dynamic>)],
        liveIds: [for (final id in j['liveIds'] as List) id as String],
      );

  final DateTime serverTime;
  final List<ExpenseDto> items;
  final List<String> liveIds;
}
