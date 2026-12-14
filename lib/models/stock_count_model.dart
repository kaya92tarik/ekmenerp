class StockCountItem {
  final String itemId;
  final String itemName;
  final String category; // 'MAMUL' veya 'HAMMADDE'
  final double systemKg;
  final double countedKg;
  final String notes;

  const StockCountItem({
    required this.itemId,
    required this.itemName,
    required this.category,
    required this.systemKg,
    required this.countedKg,
    this.notes = '',
  });

  double get differenceKg => countedKg - systemKg;

  Map<String, dynamic> toMap() => {
    'item_id': itemId,
    'item_name': itemName,
    'category': category,
    'system_kg': systemKg,
    'counted_kg': countedKg,
    'notes': notes,
  };

  factory StockCountItem.fromMap(Map<String, dynamic> map) {
    return StockCountItem(
      itemId: map['item_id'] as String? ?? '',
      itemName: map['item_name'] as String? ?? '',
      category: map['category'] as String? ?? 'MAMUL',
      systemKg: (map['system_kg'] as num?)?.toDouble() ?? 0.0,
      countedKg: (map['counted_kg'] as num?)?.toDouble() ?? 0.0,
      notes: map['notes'] as String? ?? '',
    );
  }
}

class StockCountModel {
  final String countId;
  final String countType; // 'FINISHED_GOODS', 'RAW_MATERIALS', 'FULL_INVENTORY'
  final String countedBy;
  final DateTime countDate;
  final List<StockCountItem> items;
  final String notes;
  final bool isApplied;

  const StockCountModel({
    required this.countId,
    required this.countType,
    required this.countedBy,
    required this.countDate,
    required this.items,
    this.notes = '',
    this.isApplied = false,
  });

  double get totalSystemKg => items.fold(0.0, (sum, i) => sum + i.systemKg);
  double get totalCountedKg => items.fold(0.0, (sum, i) => sum + i.countedKg);
  double get totalDifferenceKg => items.fold(0.0, (sum, i) => sum + i.differenceKg);

  Map<String, dynamic> toMap() => {
    'count_id': countId,
    'count_type': countType,
    'counted_by': countedBy,
    'count_date': countDate.toIso8601String(),
    'items': items.map((i) => i.toMap()).toList(),
    'notes': notes,
    'is_applied': isApplied,
  };

  factory StockCountModel.fromMap(Map<String, dynamic> map) {
    return StockCountModel(
      countId: map['count_id'] as String? ?? '',
      countType: map['count_type'] as String? ?? 'FINISHED_GOODS',
      countedBy: map['counted_by'] as String? ?? '',
      countDate: map['count_date'] != null ? DateTime.parse(map['count_date']) : DateTime.now(),
      items: (map['items'] as List<dynamic>?)
              ?.map((i) => StockCountItem.fromMap(Map<String, dynamic>.from(i as Map)))
              .toList() ??
          [],
      notes: map['notes'] as String? ?? '',
      isApplied: map['is_applied'] as bool? ?? false,
    );
  }

  StockCountModel copyWith({
    String? countId,
    String? countType,
    String? countedBy,
    DateTime? countDate,
    List<StockCountItem>? items,
    String? notes,
    bool? isApplied,
  }) {
    return StockCountModel(
      countId: countId ?? this.countId,
      countType: countType ?? this.countType,
      countedBy: countedBy ?? this.countedBy,
      countDate: countDate ?? this.countDate,
      items: items ?? this.items,
      notes: notes ?? this.notes,
      isApplied: isApplied ?? this.isApplied,
    );
  }
}
