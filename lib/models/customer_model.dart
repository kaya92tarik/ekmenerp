class CustomerTransaction {
  final String id;
  final DateTime date;
  final String type; // 'INVOICE' (Fatura/Satış/Borç), 'PAYMENT' (Tahsilat/Alacak), 'SUPPLIER_PURCHASE' (Mal Alımı/Alacak), 'SUPPLIER_PAYMENT' (Ödeme/Borç)
  final String documentNo;
  final String description;
  final double debit; // Borç (Cari borçlanır)
  final double credit; // Alacak (Cari alacaklanır)
  final String currency; // Cari Ana Para Birimi (USD, EUR, TRY)
  final double originalAmount; // İşlem anındaki orijinal tutar
  final String originalCurrency; // İşlem anındaki para birimi (TL, USD, EUR)
  final double exchangeRate; // İşlem anındaki parite / kur (TL/USD veya EUR/USD)

  const CustomerTransaction({
    required this.id,
    required this.date,
    required this.type,
    required this.documentNo,
    required this.description,
    this.debit = 0.0,
    this.credit = 0.0,
    this.currency = 'USD',
    this.originalAmount = 0.0,
    this.originalCurrency = 'USD',
    this.exchangeRate = 1.0,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'date': date.toIso8601String(),
    'type': type,
    'document_no': documentNo,
    'description': description,
    'debit': debit,
    'credit': credit,
    'currency': currency,
    'original_amount': originalAmount,
    'original_currency': originalCurrency,
    'exchange_rate': exchangeRate,
  };

  factory CustomerTransaction.fromMap(Map<String, dynamic> map) {
    return CustomerTransaction(
      id: map['id'] as String? ?? '',
      date: map['date'] != null ? (DateTime.tryParse(map['date'].toString()) ?? DateTime.now()) : DateTime.now(),
      type: map['type'] as String? ?? 'INVOICE',
      documentNo: (map['document_no'] ?? map['documentNo']) as String? ?? '',
      description: map['description'] as String? ?? '',
      debit: (map['debit'] as num?)?.toDouble() ?? 0.0,
      credit: (map['credit'] as num?)?.toDouble() ?? 0.0,
      currency: map['currency'] as String? ?? 'USD',
      originalAmount: ((map['original_amount'] ?? map['originalAmount']) as num?)?.toDouble() ?? 0.0,
      originalCurrency: (map['original_currency'] ?? map['originalCurrency'] ?? map['currency']) as String? ?? 'USD',
      exchangeRate: ((map['exchange_rate'] ?? map['exchangeRate']) as num?)?.toDouble() ?? 1.0,
    );
  }

  CustomerTransaction copyWith({
    String? id,
    DateTime? date,
    String? type,
    String? documentNo,
    String? description,
    double? debit,
    double? credit,
    String? currency,
    double? originalAmount,
    String? originalCurrency,
    double? exchangeRate,
  }) {
    return CustomerTransaction(
      id: id ?? this.id,
      date: date ?? this.date,
      type: type ?? this.type,
      documentNo: documentNo ?? this.documentNo,
      description: description ?? this.description,
      debit: debit ?? this.debit,
      credit: credit ?? this.credit,
      currency: currency ?? this.currency,
      originalAmount: originalAmount ?? this.originalAmount,
      originalCurrency: originalCurrency ?? this.originalCurrency,
      exchangeRate: exchangeRate ?? this.exchangeRate,
    );
  }
}

class CustomerModel {
  final String customerId; // örn: "CARI-001"
  final String name; // Firma Ünvanı
  final String type; // "CUSTOMER", "SUPPLIER", "BOTH"
  final String countryType; // "YURT_ICI", "YURT_DISI" (KDV %20 vs %0)
  final String taxNo;
  final String taxOffice;
  final String phone;
  final String email;
  final String address;
  final String city;
  final String defaultCurrency;
  final int defaultPaymentTermDays;
  final double balanceUsd;
  final List<CustomerTransaction> transactions;

  const CustomerModel({
    required this.customerId,
    required this.name,
    this.type = 'CUSTOMER',
    this.countryType = 'YURT_ICI',
    this.taxNo = '',
    this.taxOffice = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.city = 'İstanbul',
    this.defaultCurrency = 'USD',
    this.defaultPaymentTermDays = 30,
    this.balanceUsd = 0.0,
    this.transactions = const [],
  });

  bool get isExport => countryType == 'YURT_DISI';

  /// Orijinal TRY cinsinden net bakiye (Borç - Alacak)
  double get balanceTry {
    double bal = defaultCurrency == 'TRY' ? balanceUsd : 0.0;
    for (final tx in transactions) {
      if (tx.originalCurrency == 'TRY' || (tx.originalCurrency.isEmpty && tx.currency == 'TRY')) {
        bal += (tx.debit - tx.credit);
      }
    }
    return bal;
  }

  /// Orijinal USD cinsinden net bakiye (Borç - Alacak)
  double get balanceOnlyUsd {
    double bal = defaultCurrency == 'USD' ? balanceUsd : 0.0;
    for (final tx in transactions) {
      if (tx.originalCurrency == 'USD' || (tx.originalCurrency.isEmpty && tx.currency == 'USD')) {
        bal += (tx.debit - tx.credit);
      }
    }
    return bal;
  }

  /// Orijinal EUR cinsinden net bakiye (Borç - Alacak)
  double get balanceEur {
    double bal = defaultCurrency == 'EUR' ? balanceUsd : 0.0;
    for (final tx in transactions) {
      if (tx.originalCurrency == 'EUR' || (tx.originalCurrency.isEmpty && tx.currency == 'EUR')) {
        bal += (tx.debit - tx.credit);
      }
    }
    return bal;
  }

  /// Tüm hareketlerin işlem anındaki kurlarla USD'ye çevrilmiş toplam bakiyesi
  double get calculatedBalance {
    double bal = balanceUsd;
    for (final tx in transactions) {
      bal += (tx.debit - tx.credit);
    }
    return bal;
  }

  /// Güncel piyasa kurlarıyla tüm para birimlerinin (TRY, USD, EUR) konsolide USD karşılığı
  double consolidatedBalanceUsd({double usdTryRate = 49.36, double eurUsdRate = 1.08}) {
    final tryInUsd = usdTryRate > 0 ? balanceTry / usdTryRate : 0.0;
    final eurInUsd = balanceEur * eurUsdRate;
    return balanceOnlyUsd + tryInUsd + eurInUsd;
  }

  /// Güncel piyasa kurlarıyla tüm para birimlerinin konsolide TRY karşılığı
  double consolidatedBalanceTry({double usdTryRate = 49.36, double eurUsdRate = 1.08}) {
    return consolidatedBalanceUsd(usdTryRate: usdTryRate, eurUsdRate: eurUsdRate) * usdTryRate;
  }

  Map<String, dynamic> toMap() => {
    'customer_id': customerId,
    'name': name,
    'type': type,
    'country_type': countryType,
    'tax_no': taxNo,
    'tax_office': taxOffice,
    'phone': phone,
    'email': email,
    'address': address,
    'city': city,
    'default_currency': defaultCurrency,
    'default_payment_term_days': defaultPaymentTermDays,
    'balance_usd': balanceUsd,
    'transactions': transactions.map((t) => t.toMap()).toList(),
  };

  factory CustomerModel.fromMap(Map<String, dynamic> map) {
    return CustomerModel(
      customerId: (map['customer_id'] ?? map['customerId'] ?? map['id']) as String? ?? '',
      name: map['name'] as String? ?? '',
      type: map['type'] as String? ?? 'CUSTOMER',
      countryType: (map['country_type'] ?? map['countryType']) as String? ?? 'YURT_ICI',
      taxNo: (map['tax_no'] ?? map['taxNo']) as String? ?? '',
      taxOffice: (map['tax_office'] ?? map['taxOffice']) as String? ?? '',
      phone: map['phone'] as String? ?? '',
      email: map['email'] as String? ?? '',
      address: map['address'] as String? ?? '',
      city: map['city'] as String? ?? 'İstanbul',
      defaultCurrency: (map['default_currency'] ?? map['defaultCurrency']) as String? ?? 'USD',
      defaultPaymentTermDays: ((map['default_payment_term_days'] ?? map['defaultPaymentTermDays']) as num?)?.toInt() ?? 30,
      balanceUsd: ((map['balance_usd'] ?? map['balanceUsd']) as num?)?.toDouble() ?? 0.0,
      transactions: (map['transactions'] as List<dynamic>?)
              ?.map((t) => CustomerTransaction.fromMap(Map<String, dynamic>.from(t as Map)))
              .toList() ??
          const [],
    );
  }

  CustomerModel copyWith({
    String? customerId,
    String? name,
    String? type,
    String? countryType,
    String? taxNo,
    String? taxOffice,
    String? phone,
    String? email,
    String? address,
    String? city,
    String? defaultCurrency,
    int? defaultPaymentTermDays,
    double? balanceUsd,
    List<CustomerTransaction>? transactions,
  }) {
    return CustomerModel(
      customerId: customerId ?? this.customerId,
      name: name ?? this.name,
      type: type ?? this.type,
      countryType: countryType ?? this.countryType,
      taxNo: taxNo ?? this.taxNo,
      taxOffice: taxOffice ?? this.taxOffice,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      city: city ?? this.city,
      defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      defaultPaymentTermDays: defaultPaymentTermDays ?? this.defaultPaymentTermDays,
      balanceUsd: balanceUsd ?? this.balanceUsd,
      transactions: transactions ?? this.transactions,
    );
  }
}
