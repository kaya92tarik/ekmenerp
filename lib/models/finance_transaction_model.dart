class FinanceTransactionModel {
  final String id; // örn: "FTX-2026-001"
  final DateTime date;
  final String type; // "INCOME" (Tahsilat/Giriş), "EXPENSE" (Ödeme/Gider/Çıkış), "TRANSFER" (Kasalar Arası Virman)
  final String subType; // "CUSTOMER_COLLECTION", "SUPPLIER_PAYMENT", "EXPENSE_PAYMENT", "ACCOUNT_TRANSFER", "CHEQUE_COLLECTION"
  final String accountId; // Hareket gören kasa veya banka
  final String accountName;
  final String? targetAccountId; // Transfer ise hedef hesap

  final double amount; // Hesap para biriminde tutar
  final String currency; // "TRY", "USD", "EUR"
  final double exchangeRate; // İşlem anındaki kur

  // Bağlantılı Kayıtlar
  final String? customerId;
  final String? customerName;
  final String? chequeId;
  final String? expenseId;
  final String documentNo;
  final String description;

  const FinanceTransactionModel({
    required this.id,
    required this.date,
    required this.type,
    required this.subType,
    required this.accountId,
    required this.accountName,
    this.targetAccountId,
    required this.amount,
    this.currency = 'TRY',
    this.exchangeRate = 1.0,
    this.customerId,
    this.customerName,
    this.chequeId,
    this.expenseId,
    this.documentNo = '',
    this.description = '',
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'date': date.toIso8601String(),
    'type': type,
    'sub_type': subType,
    'account_id': accountId,
    'account_name': accountName,
    'target_account_id': targetAccountId,
    'amount': amount,
    'currency': currency,
    'exchange_rate': exchangeRate,
    'customer_id': customerId,
    'customer_name': customerName,
    'cheque_id': chequeId,
    'expense_id': expenseId,
    'document_no': documentNo,
    'description': description,
  };

  factory FinanceTransactionModel.fromMap(Map<String, dynamic> map) {
    return FinanceTransactionModel(
      id: map['id'] as String? ?? '',
      date: map['date'] != null
          ? (DateTime.tryParse(map['date'].toString()) ?? DateTime.now())
          : DateTime.now(),
      type: map['type'] as String? ?? 'INCOME',
      subType: (map['sub_type'] ?? map['subType']) as String? ?? 'CUSTOMER_COLLECTION',
      accountId: (map['account_id'] ?? map['accountId']) as String? ?? '',
      accountName: (map['account_name'] ?? map['accountName']) as String? ?? '',
      targetAccountId: (map['target_account_id'] ?? map['targetAccountId']) as String?,
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      currency: map['currency'] as String? ?? 'TRY',
      exchangeRate: ((map['exchange_rate'] ?? map['exchangeRate']) as num?)?.toDouble() ?? 1.0,
      customerId: (map['customer_id'] ?? map['customerId']) as String?,
      customerName: (map['customer_name'] ?? map['customerName']) as String?,
      chequeId: (map['cheque_id'] ?? map['chequeId']) as String?,
      expenseId: (map['expense_id'] ?? map['expenseId']) as String?,
      documentNo: (map['document_no'] ?? map['documentNo']) as String? ?? '',
      description: map['description'] as String? ?? '',
    );
  }
}
