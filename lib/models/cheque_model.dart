class ChequeModel {
  final String id; // örn: "CHK-2026-001"
  final String chequeNumber; // Çek seri/numarası
  final String type; // "CUSTOMER" (Müşteri Alınan Çek), "OWN" (Kendi Verilen Şirket Çekimiz)
  final String status; // "PORTFOLIO" (Portföyde Bekliyor), "ENDORSED" (Cirolandı/Verildi), "COLLECTED" (Tahsil Edildi), "PAID" (Ödendi/Banka Çıkışı), "BOUNCED" (Karşılıksız/İade)
  final double amount; // Çek tutarı
  final String currency; // "TRY", "USD", "EUR"
  final double exchangeRate; // Alındığı/verildiği andaki USD kuru
  final DateTime dueDate; // Vade tarihi
  final DateTime issueDate; // Keşide / Sisteme giriş tarihi
  final String bankName; // Banka adı
  final String? branchName; // Şube
  final String? drawerName; // Keşideci (Çeki düzenleyen kişi/firma)

  // Kaynak Cari (Çekin ilk alındığı müşteri veya kendi çekimizse boş)
  final String fromCustomerId;
  final String fromCustomerName;

  // Ciro Edilen Cari / Gider (Kime verildi)
  final String? endorsedToCustomerId;
  final String? endorsedToCustomerName;
  final DateTime? endorsedDate;
  final String? endorsedDescription; // örn: "Hammadde alımı faturasına karşılık cirolandı"

  // Tahsil / Ödeme Detayı
  final String? collectedAccountId; // Hangi kasa/bankaya tahsil edildi
  final DateTime? collectedDate;

  final String? notes;

  const ChequeModel({
    required this.id,
    required this.chequeNumber,
    this.type = 'CUSTOMER',
    this.status = 'PORTFOLIO',
    required this.amount,
    this.currency = 'TRY',
    this.exchangeRate = 1.0,
    required this.dueDate,
    required this.issueDate,
    required this.bankName,
    this.branchName,
    this.drawerName,
    this.fromCustomerId = '',
    this.fromCustomerName = '',
    this.endorsedToCustomerId,
    this.endorsedToCustomerName,
    this.endorsedDate,
    this.endorsedDescription,
    this.collectedAccountId,
    this.collectedDate,
    this.notes,
  });

  bool get isCustomer => type == 'CUSTOMER';
  bool get isOwn => type == 'OWN';
  bool get isPortfolio => status == 'PORTFOLIO';
  bool get isEndorsed => status == 'ENDORSED';
  bool get isCollected => status == 'COLLECTED';
  bool get isPaid => status == 'PAID';
  bool get isMissingInfo =>
      chequeNumber.trim().isEmpty ||
      chequeNumber == 'BELİRTİLMEDİ' ||
      bankName.trim().isEmpty ||
      bankName == 'Banka Belirtilmedi' ||
      (notes != null && notes!.contains('[Eksik Bilgili'));

  double get amountUsd => currency == 'USD' ? amount : (exchangeRate > 0 ? (amount / exchangeRate) : amount);

  Map<String, dynamic> toMap() => {
    'id': id,
    'cheque_number': chequeNumber,
    'type': type,
    'status': status,
    'amount': amount,
    'currency': currency,
    'exchange_rate': exchangeRate,
    'due_date': dueDate.toIso8601String(),
    'issue_date': issueDate.toIso8601String(),
    'bank_name': bankName,
    'branch_name': branchName,
    'drawer_name': drawerName,
    'from_customer_id': fromCustomerId,
    'from_customer_name': fromCustomerName,
    'endorsed_to_customer_id': endorsedToCustomerId,
    'endorsed_to_customer_name': endorsedToCustomerName,
    'endorsed_date': endorsedDate?.toIso8601String(),
    'endorsed_description': endorsedDescription,
    'collected_account_id': collectedAccountId,
    'collected_date': collectedDate?.toIso8601String(),
    'notes': notes,
  };

  factory ChequeModel.fromMap(Map<String, dynamic> map) {
    return ChequeModel(
      id: map['id'] as String? ?? '',
      chequeNumber: (map['cheque_number'] ?? map['chequeNumber']) as String? ?? '',
      type: map['type'] as String? ?? 'CUSTOMER',
      status: map['status'] as String? ?? 'PORTFOLIO',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      currency: map['currency'] as String? ?? 'TRY',
      exchangeRate: ((map['exchange_rate'] ?? map['exchangeRate']) as num?)?.toDouble() ?? 1.0,
      dueDate: map['due_date'] != null
          ? (DateTime.tryParse(map['due_date'].toString()) ?? DateTime.now())
          : DateTime.now(),
      issueDate: map['issue_date'] != null
          ? (DateTime.tryParse(map['issue_date'].toString()) ?? DateTime.now())
          : DateTime.now(),
      bankName: (map['bank_name'] ?? map['bankName']) as String? ?? '',
      branchName: (map['branch_name'] ?? map['branchName']) as String?,
      drawerName: (map['drawer_name'] ?? map['drawerName']) as String?,
      fromCustomerId: (map['from_customer_id'] ?? map['fromCustomerId']) as String? ?? '',
      fromCustomerName: (map['from_customer_name'] ?? map['fromCustomerName']) as String? ?? '',
      endorsedToCustomerId: (map['endorsed_to_customer_id'] ?? map['endorsedToCustomerId']) as String?,
      endorsedToCustomerName: (map['endorsed_to_customer_name'] ?? map['endorsedToCustomerName']) as String?,
      endorsedDate: map['endorsed_date'] != null ? DateTime.tryParse(map['endorsed_date'].toString()) : null,
      endorsedDescription: (map['endorsed_description'] ?? map['endorsedDescription']) as String?,
      collectedAccountId: (map['collected_account_id'] ?? map['collectedAccountId']) as String?,
      collectedDate: map['collected_date'] != null ? DateTime.tryParse(map['collected_date'].toString()) : null,
      notes: map['notes'] as String?,
    );
  }

  ChequeModel copyWith({
    String? id,
    String? chequeNumber,
    String? type,
    String? status,
    double? amount,
    String? currency,
    double? exchangeRate,
    DateTime? dueDate,
    DateTime? issueDate,
    String? bankName,
    String? branchName,
    String? drawerName,
    String? fromCustomerId,
    String? fromCustomerName,
    String? endorsedToCustomerId,
    String? endorsedToCustomerName,
    DateTime? endorsedDate,
    String? endorsedDescription,
    String? collectedAccountId,
    DateTime? collectedDate,
    String? notes,
  }) {
    return ChequeModel(
      id: id ?? this.id,
      chequeNumber: chequeNumber ?? this.chequeNumber,
      type: type ?? this.type,
      status: status ?? this.status,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      dueDate: dueDate ?? this.dueDate,
      issueDate: issueDate ?? this.issueDate,
      bankName: bankName ?? this.bankName,
      branchName: branchName ?? this.branchName,
      drawerName: drawerName ?? this.drawerName,
      fromCustomerId: fromCustomerId ?? this.fromCustomerId,
      fromCustomerName: fromCustomerName ?? this.fromCustomerName,
      endorsedToCustomerId: endorsedToCustomerId ?? this.endorsedToCustomerId,
      endorsedToCustomerName: endorsedToCustomerName ?? this.endorsedToCustomerName,
      endorsedDate: endorsedDate ?? this.endorsedDate,
      endorsedDescription: endorsedDescription ?? this.endorsedDescription,
      collectedAccountId: collectedAccountId ?? this.collectedAccountId,
      collectedDate: collectedDate ?? this.collectedDate,
      notes: notes ?? this.notes,
    );
  }
}
