/// Wire shapes of `GET /api/shopping-lists/sync`.
class ShoppingItemDto {
  const ShoppingItemDto({
    required this.id,
    required this.productName,
    required this.quantity,
    required this.unit,
    required this.isPurchased,
    this.notes,
  });

  factory ShoppingItemDto.fromJson(Map<String, dynamic> j) => ShoppingItemDto(
        id: j['id'] as String,
        productName: j['productName'] as String,
        quantity: (j['quantity'] as num).toDouble(),
        unit: j['unit'] as String? ?? '',
        isPurchased: j['isPurchased'] as bool? ?? false,
        notes: j['notes'] as String?,
      );

  final String id;
  final String productName;
  final double quantity;
  final String unit;
  final bool isPurchased;
  final String? notes;
}

class ShoppingListDto {
  const ShoppingListDto({
    required this.id,
    required this.name,
    required this.householdId,
    required this.updatedAt,
    required this.items,
  });

  factory ShoppingListDto.fromJson(Map<String, dynamic> j) => ShoppingListDto(
        id: j['id'] as String,
        name: j['name'] as String,
        householdId: j['householdId'] as String?,
        updatedAt: DateTime.parse(j['updatedAt'] as String).toUtc(),
        items: [for (final i in j['items'] as List? ?? const []) ShoppingItemDto.fromJson(i as Map<String, dynamic>)],
      );

  final String id;
  final String name;
  final String? householdId;
  final DateTime updatedAt;
  final List<ShoppingItemDto> items;
}

class ShoppingSyncPage {
  const ShoppingSyncPage({required this.serverTime, required this.items, required this.liveIds});

  factory ShoppingSyncPage.fromJson(Map<String, dynamic> j) => ShoppingSyncPage(
        serverTime: DateTime.parse(j['serverTime'] as String).toUtc(),
        items: [for (final i in j['items'] as List) ShoppingListDto.fromJson(i as Map<String, dynamic>)],
        liveIds: [for (final id in j['liveIds'] as List) id as String],
      );

  final DateTime serverTime;
  final List<ShoppingListDto> items;
  final List<String> liveIds;
}
