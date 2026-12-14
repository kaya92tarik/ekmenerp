/// Vade & Çek Hesaplama Satırı (Çek veya Vadeli Ödeme Kalemi)
class MaturityItem {
  final String id;
  final DateTime dueDate;
  final double amount;
  final String currency; // 'TRY', 'USD', 'EUR'
  final double exchangeRate;
  final String chequeNumber;
  final String bankName;
  final String drawerName;
  final String notes;

  const MaturityItem({
    required this.id,
    required this.dueDate,
    required this.amount,
    this.currency = 'TRY',
    this.exchangeRate = 1.0,
    this.chequeNumber = '',
    this.bankName = '',
    this.drawerName = '',
    this.notes = '',
  });

  bool get isMissingInfo => chequeNumber.trim().isEmpty || bankName.trim().isEmpty;

  /// Hedef para birimindeki eşdeğer tutarı hesapla
  double getEffectiveAmountIn(String targetCurrency, {required double usdTry, required double eurUsd}) {
    if (amount <= 0) return 0.0;
    if (currency == targetCurrency) return amount;

    if (targetCurrency == 'USD') {
      if (currency == 'TRY') return usdTry > 0 ? (amount / usdTry) : 0.0;
      if (currency == 'EUR') return amount * eurUsd;
    } else if (targetCurrency == 'EUR') {
      if (currency == 'USD') return eurUsd > 0 ? (amount / eurUsd) : 0.0;
      if (currency == 'TRY') {
        final eurTry = usdTry * eurUsd;
        return eurTry > 0 ? (amount / eurTry) : 0.0;
      }
    } else if (targetCurrency == 'TRY') {
      if (currency == 'USD') return amount * usdTry;
      if (currency == 'EUR') return amount * (usdTry * eurUsd);
    }
    return amount;
  }

  MaturityItem copyWith({
    String? id,
    DateTime? dueDate,
    double? amount,
    String? currency,
    double? exchangeRate,
    String? chequeNumber,
    String? bankName,
    String? drawerName,
    String? notes,
  }) {
    return MaturityItem(
      id: id ?? this.id,
      dueDate: dueDate ?? this.dueDate,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      chequeNumber: chequeNumber ?? this.chequeNumber,
      bankName: bankName ?? this.bankName,
      drawerName: drawerName ?? this.drawerName,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'due_date': dueDate.toIso8601String(),
    'amount': amount,
    'currency': currency,
    'exchange_rate': exchangeRate,
    'cheque_number': chequeNumber,
    'bank_name': bankName,
    'drawer_name': drawerName,
    'notes': notes,
  };

  factory MaturityItem.fromMap(Map<String, dynamic> map) {
    return MaturityItem(
      id: map['id'] as String? ?? '',
      dueDate: map['due_date'] != null
          ? (DateTime.tryParse(map['due_date'].toString()) ?? DateTime.now())
          : DateTime.now(),
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      currency: map['currency'] as String? ?? 'TRY',
      exchangeRate: (map['exchange_rate'] as num?)?.toDouble() ?? 1.0,
      chequeNumber: map['cheque_number'] as String? ?? '',
      bankName: map['bank_name'] as String? ?? '',
      drawerName: map['drawer_name'] as String? ?? '',
      notes: map['notes'] as String? ?? '',
    );
  }
}

/// Karşılaştırmalı Vade Planı (Plan 1, Plan 2, Plan 3 vb.)
class MaturityPlan {
  final String id;
  final String name;
  final DateTime baseDate;
  final double monthlyRatePct;
  final List<MaturityItem> items;
  final String targetCurrency;
  final double usdTry;
  final double eurUsd;

  const MaturityPlan({
    required this.id,
    required this.name,
    required this.baseDate,
    this.monthlyRatePct = 0.0,
    required this.items,
    this.targetCurrency = 'TRY',
    this.usdTry = 1.0,
    this.eurUsd = 1.0,
  });

  /// Hedef Para Birimi Cinsinden Toplam Tutar
  double get totalAmount {
    return items.fold(0.0, (sum, it) => sum + it.getEffectiveAmountIn(targetCurrency, usdTry: usdTry, eurUsd: eurUsd));
  }

  /// Toplam Geçerli Satır Sayısı
  int get validItemCount => items.where((it) => it.amount > 0).length;

  /// Ağırlıklı Ortalama Vade Gün Sayısı (İşlem / Referans tarihinden itibaren)
  double get weightedAverageDays {
    final total = totalAmount;
    if (total <= 0 || items.isEmpty) return 0.0;

    double weightedDaySum = 0.0;
    for (final it in items) {
      final effAmt = it.getEffectiveAmountIn(targetCurrency, usdTry: usdTry, eurUsd: eurUsd);
      if (effAmt <= 0) continue;
      // Gün farkı
      final diffDays = it.dueDate.difference(baseDate).inDays;
      weightedDaySum += effAmt * diffDays;
    }
    return weightedDaySum / total;
  }

  /// Ağırlıklı Ortalama Vade Tarihi
  DateTime get weightedAverageDate {
    final days = weightedAverageDays.round();
    return baseDate.add(Duration(days: days));
  }

  /// Aylık Vade Farkı Oranına Göre Toplam Vade Farkı Tutarı
  /// Formül: Toplam Tutar * (Aylık Oran / 100) * (Ortalama Gün / 30)
  double get totalTermInterest {
    if (totalAmount <= 0 || monthlyRatePct <= 0 || weightedAverageDays <= 0) return 0.0;
    return totalAmount * (monthlyRatePct / 100.0) * (weightedAverageDays / 30.0);
  }

  /// Vade Farkı Dahil Toplam Tutar
  double get totalWithTermInterest => totalAmount + totalTermInterest;

  MaturityPlan copyWith({
    String? id,
    String? name,
    DateTime? baseDate,
    double? monthlyRatePct,
    List<MaturityItem>? items,
    String? targetCurrency,
    double? usdTry,
    double? eurUsd,
  }) {
    return MaturityPlan(
      id: id ?? this.id,
      name: name ?? this.name,
      baseDate: baseDate ?? this.baseDate,
      monthlyRatePct: monthlyRatePct ?? this.monthlyRatePct,
      items: items ?? this.items,
      targetCurrency: targetCurrency ?? this.targetCurrency,
      usdTry: usdTry ?? this.usdTry,
      eurUsd: eurUsd ?? this.eurUsd,
    );
  }
}
