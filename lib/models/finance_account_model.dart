class FinanceAccountModel {
  final String id; // örn: "KASA-TL-01", "BNK-GARANTI-01"
  final String name; // "Merkez TL Kasası", "İş Bankası USD", vb.
  final String type; // "CASH" (Kasa/Nakit), "BANK" (Banka Hesabı), "POS"
  final String currency; // "TRY", "USD", "EUR"
  final double balance; // Güncel bakiye (kendi para biriminde)
  final String? iban;
  final String? bankName;
  final String? branchName;
  final String? accountNumber;
  final String? description;
  final DateTime createdAt;

  const FinanceAccountModel({
    required this.id,
    required this.name,
    this.type = 'CASH',
    this.currency = 'TRY',
    this.balance = 0.0,
    this.iban,
    this.bankName,
    this.branchName,
    this.accountNumber,
    this.description,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'type': type,
    'currency': currency,
    'balance': balance,
    'iban': iban,
    'bank_name': bankName,
    'branch_name': branchName,
    'account_number': accountNumber,
    'description': description,
    'created_at': createdAt.toIso8601String(),
  };

  factory FinanceAccountModel.fromMap(Map<String, dynamic> map) {
    return FinanceAccountModel(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      type: map['type'] as String? ?? 'CASH',
      currency: map['currency'] as String? ?? 'TRY',
      balance: (map['balance'] as num?)?.toDouble() ?? 0.0,
      iban: map['iban'] as String?,
      bankName: (map['bank_name'] ?? map['bankName']) as String?,
      branchName: (map['branch_name'] ?? map['branchName']) as String?,
      accountNumber: (map['account_number'] ?? map['accountNumber']) as String?,
      description: map['description'] as String?,
      createdAt: map['created_at'] != null
          ? (DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  FinanceAccountModel copyWith({
    String? id,
    String? name,
    String? type,
    String? currency,
    double? balance,
    String? iban,
    String? bankName,
    String? branchName,
    String? accountNumber,
    String? description,
    DateTime? createdAt,
  }) {
    return FinanceAccountModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      currency: currency ?? this.currency,
      balance: balance ?? this.balance,
      iban: iban ?? this.iban,
      bankName: bankName ?? this.bankName,
      branchName: branchName ?? this.branchName,
      accountNumber: accountNumber ?? this.accountNumber,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
