class WorkOrderModel {
  final String workOrderId; // örn: "IE-1044"
  final String orderId; // örn: "SIP-2026-1044"
  final String recipeId;
  final String recipeName;
  final String customerName;
  final String lineId; // "HAT-01", "HAT-02"
  final double assignedTargetKg;
  final double currentProducedKg;
  final double currentWasteKg; // Kafa temizleme takoz firesi (kg)
  final String status; // WAITING, RUNNING, PAUSED, COMPLETED
  final DateTime? startTime;
  final DateTime? endTime;
  final double totalActiveHours; // Duruşlar hariç net çalışma saati
  final String? pauseReason; // Filtre Değişimi, Elek Tıkanması, Renk Geçişi, Hammadde Bekleme vb.
  final DateTime? pausedAt;
  final double calculatedCapacityKgPerHour;
  final String assignedOperator;

  const WorkOrderModel({
    required this.workOrderId,
    required this.orderId,
    required this.recipeId,
    this.recipeName = '',
    this.customerName = '',
    required this.lineId,
    required this.assignedTargetKg,
    this.currentProducedKg = 0.0,
    this.currentWasteKg = 0.0,
    this.status = 'WAITING',
    this.startTime,
    this.endTime,
    this.totalActiveHours = 0.0,
    this.pauseReason,
    this.pausedAt,
    this.calculatedCapacityKgPerHour = 0.0,
    this.assignedOperator = 'Operatör',
  });

  double get remainingTargetKg => (assignedTargetKg - currentProducedKg).clamp(0.0, double.infinity);

  Map<String, dynamic> toMap() => {
    'work_order_id': workOrderId,
    'order_id': orderId,
    'recipe_id': recipeId,
    'recipe_name': recipeName,
    'customer_name': customerName,
    'line_id': lineId,
    'assigned_target_kg': assignedTargetKg,
    'current_produced_kg': currentProducedKg,
    'current_waste_kg': currentWasteKg,
    'status': status,
    'start_time': startTime?.toIso8601String(),
    'end_time': endTime?.toIso8601String(),
    'total_active_hours': totalActiveHours,
    'pause_reason': pauseReason,
    'paused_at': pausedAt?.toIso8601String(),
    'calculated_capacity_kg_per_hour': calculatedCapacityKgPerHour,
    'assigned_operator': assignedOperator,
  };

  factory WorkOrderModel.fromMap(Map<String, dynamic> map) {
    return WorkOrderModel(
      workOrderId: map['work_order_id'] as String? ?? '',
      orderId: map['order_id'] as String? ?? '',
      recipeId: map['recipe_id'] as String? ?? '',
      recipeName: map['recipe_name'] as String? ?? '',
      customerName: map['customer_name'] as String? ?? '',
      lineId: map['line_id'] as String? ?? 'HAT-01',
      assignedTargetKg: (map['assigned_target_kg'] as num?)?.toDouble() ?? 0.0,
      currentProducedKg: (map['current_produced_kg'] as num?)?.toDouble() ?? 0.0,
      currentWasteKg: (map['current_waste_kg'] as num?)?.toDouble() ?? 0.0,
      status: map['status'] as String? ?? 'WAITING',
      startTime: map['start_time'] != null ? DateTime.tryParse(map['start_time']) : null,
      endTime: map['end_time'] != null ? DateTime.tryParse(map['end_time']) : null,
      totalActiveHours: (map['total_active_hours'] as num?)?.toDouble() ?? 0.0,
      pauseReason: map['pause_reason'] as String?,
      pausedAt: map['paused_at'] != null ? DateTime.tryParse(map['paused_at']) : null,
      calculatedCapacityKgPerHour: (map['calculated_capacity_kg_per_hour'] as num?)?.toDouble() ?? 0.0,
      assignedOperator: map['assigned_operator'] as String? ?? 'Operatör',
    );
  }

  WorkOrderModel copyWith({
    String? workOrderId,
    String? orderId,
    String? recipeId,
    String? recipeName,
    String? customerName,
    String? lineId,
    double? assignedTargetKg,
    double? currentProducedKg,
    double? currentWasteKg,
    String? status,
    DateTime? startTime,
    DateTime? endTime,
    double? totalActiveHours,
    String? pauseReason,
    DateTime? pausedAt,
    double? calculatedCapacityKgPerHour,
    String? assignedOperator,
  }) {
    return WorkOrderModel(
      workOrderId: workOrderId ?? this.workOrderId,
      orderId: orderId ?? this.orderId,
      recipeId: recipeId ?? this.recipeId,
      recipeName: recipeName ?? this.recipeName,
      customerName: customerName ?? this.customerName,
      lineId: lineId ?? this.lineId,
      assignedTargetKg: assignedTargetKg ?? this.assignedTargetKg,
      currentProducedKg: currentProducedKg ?? this.currentProducedKg,
      currentWasteKg: currentWasteKg ?? this.currentWasteKg,
      status: status ?? this.status,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      totalActiveHours: totalActiveHours ?? this.totalActiveHours,
      pauseReason: pauseReason ?? this.pauseReason,
      pausedAt: pausedAt ?? this.pausedAt,
      calculatedCapacityKgPerHour: calculatedCapacityKgPerHour ?? this.calculatedCapacityKgPerHour,
      assignedOperator: assignedOperator ?? this.assignedOperator,
    );
  }
}
