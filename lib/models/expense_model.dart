class ExpenseModel {
  final String id; // örn: "GDR-2026-001"
  final String title; // "Ekim 2026 Elektrik Faturası", "Usta Başı Maaşları" vb.
  final String category; // "ENERGY" (Elektrik/Gaz/Su), "SALARY" (Maaş/Personel), "MAINTENANCE" (Bakım/Yedek Parça), "LOGISTICS" (Nakliye/Yakıt), "GENERAL" (Kira/Ofis/İdare), "TAX" (Vergi/SGK)
  final String documentNo; // Fatura / Makbuz No
  final DateTime date; // Fatura / Tahakkuk tarihi
  final DateTime? dueDate; // Vade / Son Ödeme Tarihi

  final double amountOriginal; // Girilen tutar
  final String currency; // "TRY", "USD", "EUR"
  final double exchangeRate; // İşlem anındaki TRY/USD kuru
  final double amountUsd; // Otomatik hesaplanan USD karşılığı
  final double amountTry; // Otomatik hesaplanan TRY karşılığı

  // Ödeme Durumu
  final String status; // "UNPAID" (Ödenmedi/Borç), "PAID" (Ödendi), "PARTIAL" (Kısmi Ödendi)
  final double paidAmountOriginal; // Ödenen miktar
  final String? paidAccountId; // Ödendiği Kasa/Banka ID
  final String? paidAccountName;
  final String? paidChequeId; // Çekle ödendiyse çek ID
  final DateTime? paidDate;

  final String? supplierCustomerId; // Bağlı olduğu tedarikçi/kurum cari kartı varsa (örn: BEDAŞ, Enerjisa)
  final String? supplierName;
  final String? notes;

  const ExpenseModel({
    required this.id,
    required this.title,
    this.category = 'ENERGY',
    this.documentNo = '',
    required this.date,
    this.dueDate,
    required this.amountOriginal,
    this.currency = 'TRY',
    required this.exchangeRate,
    required this.amountUsd,
    required this.amountTry,
    this.status = 'UNPAID',
    this.paidAmountOriginal = 0.0,
    this.paidAccountId,
    this.paidAccountName,
    this.paidChequeId,
    this.paidDate,
    this.supplierCustomerId,
    this.supplierName,
    this.notes,
  });

  bool get isPaid => status == 'PAID';
  bool get isUnpaid => status == 'UNPAID';
  double get remainingOriginal => (amountOriginal - paidAmountOriginal).clamp(0.0, double.infinity);

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'category': category,
    'document_no': documentNo,
    'date': date.toIso8601String(),
    'due_date': dueDate?.toIso8601String(),
    'amount_original': amountOriginal,
    'currency': currency,
    'exchange_rate': exchangeRate,
    'amount_usd': amountUsd,
    'amount_try': amountTry,
    'status': status,
    'paid_amount_original': paidAmountOriginal,
    'paid_account_id': paidAccountId,
    'paid_account_name': paidAccountName,
    'paid_cheque_id': paidChequeId,
    'paid_date': paidDate?.toIso8601String(),
    'supplier_customer_id': supplierCustomerId,
    'supplier_name': supplierName,
    'notes': notes,
  };

  factory ExpenseModel.fromMap(Map<String, dynamic> map) {
    return ExpenseModel(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      category: map['category'] as String? ?? 'ENERGY',
      documentNo: (map['document_no'] ?? map['documentNo']) as String? ?? '',
      date: map['date'] != null
          ? (DateTime.tryParse(map['date'].toString()) ?? DateTime.now())
          : DateTime.now(),
      dueDate: map['due_date'] != null ? DateTime.tryParse(map['due_date'].toString()) : null,
      amountOriginal: (map['amount_original'] as num?)?.toDouble() ?? 0.0,
      currency: map['currency'] as String? ?? 'TRY',
      exchangeRate: ((map['exchange_rate'] ?? map['exchangeRate']) as num?)?.toDouble() ?? 1.0,
      amountUsd: (map['amount_usd'] as num?)?.toDouble() ?? 0.0,
      amountTry: (map['amount_try'] as num?)?.toDouble() ?? 0.0,
      status: map['status'] as String? ?? 'UNPAID',
      paidAmountOriginal: (map['paid_amount_original'] as num?)?.toDouble() ?? 0.0,
      paidAccountId: (map['paid_account_id'] ?? map['paidAccountId']) as String?,
      paidAccountName: (map['paid_account_name'] ?? map['paidAccountName']) as String?,
      paidChequeId: (map['paid_cheque_id'] ?? map['paidChequeId']) as String?,
      paidDate: map['paid_date'] != null ? DateTime.tryParse(map['paid_date'].toString()) : null,
      supplierCustomerId: (map['supplier_customer_id'] ?? map['supplierCustomerId']) as String?,
      supplierName: (map['supplier_name'] ?? map['supplierName']) as String?,
      notes: map['notes'] as String?,
    );
  }

  ExpenseModel copyWith({
    String? id,
    String? title,
    String? category,
    String? documentNo,
    DateTime? date,
    DateTime? dueDate,
    double? amountOriginal,
    String? currency,
    double? exchangeRate,
    double? amountUsd,
    double? amountTry,
    String? status,
    double? paidAmountOriginal,
    String? paidAccountId,
    String? paidAccountName,
    String? paidChequeId,
    DateTime? paidDate,
    String? supplierCustomerId,
    String? supplierName,
    String? notes,
  }) {
    return ExpenseModel(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      documentNo: documentNo ?? this.documentNo,
      date: date ?? this.date,
      dueDate: dueDate ?? this.dueDate,
      amountOriginal: amountOriginal ?? this.amountOriginal,
      currency: currency ?? this.currency,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      amountUsd: amountUsd ?? this.amountUsd,
      amountTry: amountTry ?? this.amountTry,
      status: status ?? this.status,
      paidAmountOriginal: paidAmountOriginal ?? this.paidAmountOriginal,
      paidAccountId: paidAccountId ?? this.paidAccountId,
      paidAccountName: paidAccountName ?? this.paidAccountName,
      paidChequeId: paidChequeId ?? this.paidChequeId,
      paidDate: paidDate ?? this.paidDate,
      supplierCustomerId: supplierCustomerId ?? this.supplierCustomerId,
      supplierName: supplierName ?? this.supplierName,
      notes: notes ?? this.notes,
    );
  }
}
