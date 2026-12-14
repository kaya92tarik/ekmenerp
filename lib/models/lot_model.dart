class LotModel {
  final String lotNumber; // örn: "IE1044-0410-P01"
  final String workOrderId; // örn: "IE-1044"
  final String orderId; // örn: "SIP-2026-1044"
  final String recipeId;
  final String recipeName;
  final String packageType; // "BIG_BAG", "TORBA_25KG", "PALET"
  final double netWeightKg;
  final DateTime createdAt;
  final String operatorId;
  final String operatorName;
  final String status; // "IN_WAREHOUSE", "SHIPPED", "CANCELLED"
  final String? shipmentId; // Sevk edildiğinde irsaliye referansı
  final String? cancellationReason;

  const LotModel({
    required this.lotNumber,
    required this.workOrderId,
    required this.orderId,
    required this.recipeId,
    this.recipeName = 'Granül Compound',
    this.packageType = 'BIG_BAG',
    required this.netWeightKg,
    required this.createdAt,
    this.operatorId = 'USER-001',
    this.operatorName = 'Mehmet Usta',
    this.status = 'IN_WAREHOUSE',
    this.shipmentId,
    this.cancellationReason,
  });

  bool get isInWarehouse => status == 'IN_WAREHOUSE';
  bool get isShipped => status == 'SHIPPED';
  bool get isCancelled => status == 'CANCELLED';
  DateTime get productionTime => createdAt;

  Map<String, dynamic> toMap() => {
    'lot_number': lotNumber,
    'work_order_id': workOrderId,
    'order_id': orderId,
    'recipe_id': recipeId,
    'recipe_name': recipeName,
    'package_type': packageType,
    'net_weight_kg': netWeightKg,
    'created_at': createdAt.toIso8601String(),
    'operator_id': operatorId,
    'operator_name': operatorName,
    'status': status,
    'shipment_id': shipmentId,
    'cancellation_reason': cancellationReason,
  };

  factory LotModel.fromMap(Map<String, dynamic> map) {
    return LotModel(
      lotNumber: map['lot_number'] as String? ?? '',
      workOrderId: map['work_order_id'] as String? ?? '',
      orderId: map['order_id'] as String? ?? '',
      recipeId: map['recipe_id'] as String? ?? '',
      recipeName: map['recipe_name'] as String? ?? 'Granül Compound',
      packageType: map['package_type'] as String? ?? 'BIG_BAG',
      netWeightKg: (map['net_weight_kg'] as num?)?.toDouble() ?? 0.0,
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at']) : DateTime.now(),
      operatorId: map['operator_id'] as String? ?? 'USER-001',
      operatorName: map['operator_name'] as String? ?? 'Mehmet Usta',
      status: map['status'] as String? ?? 'IN_WAREHOUSE',
      shipmentId: map['shipment_id'] as String?,
      cancellationReason: map['cancellation_reason'] as String?,
    );
  }

  LotModel copyWith({
    String? lotNumber,
    String? workOrderId,
    String? orderId,
    String? recipeId,
    String? recipeName,
    String? packageType,
    double? netWeightKg,
    DateTime? createdAt,
    String? operatorId,
    String? operatorName,
    String? status,
    String? shipmentId,
    String? cancellationReason,
  }) {
    return LotModel(
      lotNumber: lotNumber ?? this.lotNumber,
      workOrderId: workOrderId ?? this.workOrderId,
      orderId: orderId ?? this.orderId,
      recipeId: recipeId ?? this.recipeId,
      recipeName: recipeName ?? this.recipeName,
      packageType: packageType ?? this.packageType,
      netWeightKg: netWeightKg ?? this.netWeightKg,
      createdAt: createdAt ?? this.createdAt,
      operatorId: operatorId ?? this.operatorId,
      operatorName: operatorName ?? this.operatorName,
      status: status ?? this.status,
      shipmentId: shipmentId ?? this.shipmentId,
      cancellationReason: cancellationReason ?? this.cancellationReason,
    );
  }
}
