class RawMaterialStock {
  final double physicalKg;
  final double reservedKg;
  final double onOrderKg;

  const RawMaterialStock({
    this.physicalKg = 0.0,
    this.reservedKg = 0.0,
    this.onOrderKg = 0.0,
  });

  double get netAvailableKg => physicalKg - reservedKg + onOrderKg;

  Map<String, dynamic> toMap() => {
    'physical_kg': physicalKg,
    'reserved_kg': reservedKg,
    'on_order_kg': onOrderKg,
    'net_available_kg': netAvailableKg,
  };

  factory RawMaterialStock.fromMap(Map<String, dynamic> map) {
    return RawMaterialStock(
      physicalKg: ((map['physical_kg'] ?? map['physicalKg']) as num?)?.toDouble() ?? 0.0,
      reservedKg: ((map['reserved_kg'] ?? map['reservedKg']) as num?)?.toDouble() ?? 0.0,
      onOrderKg: ((map['on_order_kg'] ?? map['onOrderKg']) as num?)?.toDouble() ?? 0.0,
    );
  }

  RawMaterialStock copyWith({
    double? physicalKg,
    double? reservedKg,
    double? onOrderKg,
  }) {
    return RawMaterialStock(
      physicalKg: physicalKg ?? this.physicalKg,
      reservedKg: reservedKg ?? this.reservedKg,
      onOrderKg: onOrderKg ?? this.onOrderKg,
    );
  }
}

class RawMaterialModel {
  final String materialId;
  final String name;
  final String category; // PVC_RESIN, PLASTICIZER, FILLER, STABILIZER, PIGMENT, ADDITIVE
  final String brand;
  final double density; // g/cm³
  final String currency; // USD, EUR, TRY
  final double lastPurchasePrice;
  final double currentMarketPrice;
  final double criticalStockThresholdKg;
  final RawMaterialStock stock;
  final DateTime? lastUpdated;

  const RawMaterialModel({
    required this.materialId,
    required this.name,
    required this.category,
    this.brand = '',
    this.density = 1.40,
    this.currency = 'USD',
    this.lastPurchasePrice = 0.0,
    this.currentMarketPrice = 0.0,
    this.criticalStockThresholdKg = 1000.0,
    this.stock = const RawMaterialStock(),
    this.lastUpdated,
  });

  bool get isCritical => stock.physicalKg <= criticalStockThresholdKg;

  Map<String, dynamic> toMap() => {
    'material_id': materialId,
    'name': name,
    'category': category,
    'brand': brand,
    'density': density,
    'currency': currency,
    'last_purchase_price': lastPurchasePrice,
    'current_market_price': currentMarketPrice,
    'critical_stock_threshold_kg': criticalStockThresholdKg,
    'stock': stock.toMap(),
    'last_updated': lastUpdated?.toIso8601String(),
  };

  factory RawMaterialModel.fromMap(Map<String, dynamic> map) {
    return RawMaterialModel(
      materialId: (map['material_id'] ?? map['materialId'] ?? map['id']) as String? ?? '',
      name: map['name'] as String? ?? '',
      category: map['category'] as String? ?? 'ADDITIVE',
      brand: map['brand'] as String? ?? '',
      density: (map['density'] as num?)?.toDouble() ?? 1.40,
      currency: map['currency'] as String? ?? 'USD',
      lastPurchasePrice: ((map['last_purchase_price'] ?? map['lastPurchasePrice']) as num?)?.toDouble() ?? 0.0,
      currentMarketPrice: ((map['current_market_price'] ?? map['currentMarketPrice']) as num?)?.toDouble() ?? 0.0,
      criticalStockThresholdKg: ((map['critical_stock_threshold_kg'] ?? map['criticalStockThresholdKg']) as num?)?.toDouble() ?? 1000.0,
      stock: RawMaterialStock.fromMap(map['stock'] != null ? Map<String, dynamic>.from(map['stock'] as Map) : {}),
      lastUpdated: map['last_updated'] != null
          ? DateTime.tryParse(map['last_updated'].toString())
          : (map['lastUpdated'] != null ? DateTime.tryParse(map['lastUpdated'].toString()) : null),
    );
  }

  RawMaterialModel copyWith({
    String? materialId,
    String? name,
    String? category,
    String? brand,
    double? density,
    String? currency,
    double? lastPurchasePrice,
    double? currentMarketPrice,
    double? criticalStockThresholdKg,
    RawMaterialStock? stock,
    DateTime? lastUpdated,
  }) {
    return RawMaterialModel(
      materialId: materialId ?? this.materialId,
      name: name ?? this.name,
      category: category ?? this.category,
      brand: brand ?? this.brand,
      density: density ?? this.density,
      currency: currency ?? this.currency,
      lastPurchasePrice: lastPurchasePrice ?? this.lastPurchasePrice,
      currentMarketPrice: currentMarketPrice ?? this.currentMarketPrice,
      criticalStockThresholdKg: criticalStockThresholdKg ?? this.criticalStockThresholdKg,
      stock: stock ?? this.stock,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}
