class MachineModel {
  final String id;
  final String name; // örn: "Hat-1 (75mm Paralel Çift Vida)"
  final double capacityKgPerHour; // örn: 650.0
  final String status; // 'ACTIVE', 'PAUSED', 'STOPPED', 'MAINTENANCE'
  final String? currentWorkOrderId;
  final String? currentOperator;
  final String notes;

  final DateTime? startedAt;
  final DateTime? stoppedAt;
  final double sessionProducedKg;
  final double? currentEfficiencyKgPerHour;

  const MachineModel({
    required this.id,
    required this.name,
    this.capacityKgPerHour = 600.0,
    this.status = 'STOPPED',
    this.currentWorkOrderId,
    this.currentOperator,
    this.notes = '',
    this.startedAt,
    this.stoppedAt,
    this.sessionProducedKg = 0.0,
    this.currentEfficiencyKgPerHour,
  });

  /// Anlık hesaplanan verim (kg/saat)
  double get liveCalculatedEfficiency {
    if (currentEfficiencyKgPerHour != null && currentEfficiencyKgPerHour! > 0) {
      return currentEfficiencyKgPerHour!;
    }
    if (startedAt == null || sessionProducedKg <= 0) return 0.0;
    final now = stoppedAt ?? DateTime.now();
    final elapsedMinutes = now.difference(startedAt!).inMinutes;
    if (elapsedMinutes < 2) return sessionProducedKg * 10; // İlk 2 dk tahmini
    final hours = elapsedMinutes / 60.0;
    return sessionProducedKg / hours;
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'capacity_kg_per_hour': capacityKgPerHour,
    'status': status,
    'current_work_order_id': currentWorkOrderId,
    'current_operator': currentOperator,
    'notes': notes,
    'started_at': startedAt?.toIso8601String(),
    'stopped_at': stoppedAt?.toIso8601String(),
    'session_produced_kg': sessionProducedKg,
    'current_efficiency_kg_per_hour': currentEfficiencyKgPerHour,
  };

  factory MachineModel.fromMap(Map<String, dynamic> map) {
    return MachineModel(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      capacityKgPerHour: (map['capacity_kg_per_hour'] as num?)?.toDouble() ?? 600.0,
      status: map['status'] as String? ?? 'STOPPED',
      currentWorkOrderId: map['current_work_order_id'] as String?,
      currentOperator: map['current_operator'] as String?,
      notes: map['notes'] as String? ?? '',
      startedAt: map['started_at'] != null ? DateTime.parse(map['started_at']) : null,
      stoppedAt: map['stopped_at'] != null ? DateTime.parse(map['stopped_at']) : null,
      sessionProducedKg: (map['session_produced_kg'] as num?)?.toDouble() ?? 0.0,
      currentEfficiencyKgPerHour: (map['current_efficiency_kg_per_hour'] as num?)?.toDouble(),
    );
  }

  MachineModel copyWith({
    String? id,
    String? name,
    double? capacityKgPerHour,
    String? status,
    String? currentWorkOrderId,
    bool clearWorkOrderId = false,
    String? currentOperator,
    bool clearOperator = false,
    String? notes,
    DateTime? startedAt,
    DateTime? stoppedAt,
    bool resetSession = false,
    double? sessionProducedKg,
    double? currentEfficiencyKgPerHour,
  }) {
    return MachineModel(
      id: id ?? this.id,
      name: name ?? this.name,
      capacityKgPerHour: capacityKgPerHour ?? this.capacityKgPerHour,
      status: status ?? this.status,
      currentWorkOrderId: clearWorkOrderId ? null : (currentWorkOrderId ?? this.currentWorkOrderId),
      currentOperator: clearOperator ? null : (currentOperator ?? this.currentOperator),
      notes: notes ?? this.notes,
      startedAt: resetSession ? null : (startedAt ?? this.startedAt),
      stoppedAt: resetSession ? null : (stoppedAt ?? this.stoppedAt),
      sessionProducedKg: resetSession ? 0.0 : (sessionProducedKg ?? this.sessionProducedKg),
      currentEfficiencyKgPerHour: resetSession ? null : (currentEfficiencyKgPerHour ?? this.currentEfficiencyKgPerHour),
    );
  }
}
