class AuditLogModel {
  final String logId;
  final String userName;
  final String actionType; // CREATE, UPDATE, DELETE, CANCEL_LOT, CANCEL_SHIPMENT, STOCK_CORRECTION
  final String entityType; // RAW_MATERIAL, RECIPE, ORDER, WORK_ORDER, LOT, SHIPMENT
  final String entityId;
  final DateTime timestamp;
  final String reason;
  final Map<String, dynamic> payload;

  const AuditLogModel({
    required this.logId,
    required this.userName,
    required this.actionType,
    required this.entityType,
    required this.entityId,
    required this.timestamp,
    this.reason = '',
    this.payload = const {},
  });

  Map<String, dynamic> toMap() => {
    'log_id': logId,
    'user_name': userName,
    'action_type': actionType,
    'entity_type': entityType,
    'entity_id': entityId,
    'timestamp': timestamp.toIso8601String(),
    'reason': reason,
    'payload': payload,
  };

  factory AuditLogModel.fromMap(Map<String, dynamic> map) {
    return AuditLogModel(
      logId: map['log_id'] as String? ?? '',
      userName: map['user_name'] as String? ?? 'Kullanıcı',
      actionType: map['action_type'] as String? ?? 'UPDATE',
      entityType: map['entity_type'] as String? ?? '',
      entityId: map['entity_id'] as String? ?? '',
      timestamp: map['timestamp'] != null ? DateTime.parse(map['timestamp']) : DateTime.now(),
      reason: map['reason'] as String? ?? '',
      payload: (map['payload'] as Map<String, dynamic>?) ?? {},
    );
  }
}
