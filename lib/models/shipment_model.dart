class ShipmentModel {
  final String shipmentId; // örn: "IRS-2026-088"
  final String orderId; // örn: "SIP-2026-1044"
  final String customerId;
  final String customerName;
  final String plateNumber; // Kamyon Plakası
  final String driverName; // Şoför Adı
  final List<String> selectedLotNumbers;
  final double totalKg;
  final DateTime shipmentDate;
  final String status; // "ACTIVE", "CANCELLED"
  final String? cancellationReason;
  final String notes;

  const ShipmentModel({
    required this.shipmentId,
    required this.orderId,
    required this.customerId,
    required this.customerName,
    required this.plateNumber,
    this.driverName = '',
    required this.selectedLotNumbers,
    required this.totalKg,
    required this.shipmentDate,
    this.status = 'ACTIVE',
    this.cancellationReason,
    this.notes = '',
  });

  bool get isCancelled => status == 'CANCELLED';
  String get waybillNumber => shipmentId;

  Map<String, dynamic> toMap() => {
    'shipment_id': shipmentId,
    'order_id': orderId,
    'customer_id': customerId,
    'customer_name': customerName,
    'plate_number': plateNumber,
    'driver_name': driverName,
    'selected_lot_numbers': selectedLotNumbers,
    'total_kg': totalKg,
    'shipment_date': shipmentDate.toIso8601String(),
    'status': status,
    'cancellation_reason': cancellationReason,
    'notes': notes,
  };

  factory ShipmentModel.fromMap(Map<String, dynamic> map) {
    return ShipmentModel(
      shipmentId: map['shipment_id'] as String? ?? '',
      orderId: map['order_id'] as String? ?? '',
      customerId: map['customer_id'] as String? ?? '',
      customerName: map['customer_name'] as String? ?? '',
      plateNumber: map['plate_number'] as String? ?? '',
      driverName: map['driver_name'] as String? ?? '',
      selectedLotNumbers: List<String>.from(map['selected_lot_numbers'] ?? []),
      totalKg: (map['total_kg'] as num?)?.toDouble() ?? 0.0,
      shipmentDate: map['shipment_date'] != null
          ? DateTime.parse(map['shipment_date'])
          : DateTime.now(),
      status: map['status'] as String? ?? 'ACTIVE',
      cancellationReason: map['cancellation_reason'] as String?,
      notes: map['notes'] as String? ?? '',
    );
  }

  ShipmentModel copyWith({
    String? shipmentId,
    String? orderId,
    String? customerId,
    String? customerName,
    String? plateNumber,
    String? driverName,
    List<String>? selectedLotNumbers,
    double? totalKg,
    DateTime? shipmentDate,
    String? status,
    String? cancellationReason,
    String? notes,
  }) {
    return ShipmentModel(
      shipmentId: shipmentId ?? this.shipmentId,
      orderId: orderId ?? this.orderId,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      plateNumber: plateNumber ?? this.plateNumber,
      driverName: driverName ?? this.driverName,
      selectedLotNumbers: selectedLotNumbers ?? this.selectedLotNumbers,
      totalKg: totalKg ?? this.totalKg,
      shipmentDate: shipmentDate ?? this.shipmentDate,
      status: status ?? this.status,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      notes: notes ?? this.notes,
    );
  }
}
