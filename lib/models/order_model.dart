import 'maturity_calculation_model.dart';

class OrderItemModel {
  final String recipeId;
  final String recipeName;
  final String? productDescription; // Kullanıcı tarafından manuel düzenlenebilir ürün açıklaması
  final double targetAmountKg;
  final double rawCostPerKg;
  final double grossProfitPerKg;
  final double cashUnitPrice;
  final int paymentTermDays;
  final double monthlyTermRatePct;
  final double termInterestPerKg;
  final double unitPrice; // Nihai Vadeli Birim Fiyat (Peşin ise cashUnitPrice)
  final double subtotal; // targetAmountKg * unitPrice
  final Map<String, double>? customMaterialPrices;

  const OrderItemModel({
    required this.recipeId,
    required this.recipeName,
    this.productDescription,
    required this.targetAmountKg,
    this.rawCostPerKg = 0.0,
    this.grossProfitPerKg = 0.0,
    this.cashUnitPrice = 0.0,
    this.paymentTermDays = 0,
    this.monthlyTermRatePct = 0.0,
    this.termInterestPerKg = 0.0,
    this.unitPrice = 0.0,
    this.subtotal = 0.0,
    this.customMaterialPrices,
  });

  String get displayDescription =>
      (productDescription != null && productDescription!.trim().isNotEmpty)
          ? productDescription!.trim()
          : recipeName;

  Map<String, dynamic> toMap() => {
    'recipe_id': recipeId,
    'recipe_name': recipeName,
    'product_description': productDescription,
    'target_amount_kg': targetAmountKg,
    'raw_cost_per_kg': rawCostPerKg,
    'gross_profit_per_kg': grossProfitPerKg,
    'cash_unit_price': cashUnitPrice,
    'payment_term_days': paymentTermDays,
    'monthly_term_rate_pct': monthlyTermRatePct,
    'payment_term_interest_per_kg': termInterestPerKg,
    'unit_price': unitPrice,
    'subtotal': subtotal,
  };

  factory OrderItemModel.fromMap(Map<String, dynamic> map) {
    final targetKg = (map['target_amount_kg'] as num?)?.toDouble() ?? 0.0;
    final uPrice = (map['unit_price'] as num?)?.toDouble() ?? 0.0;
    final sub = (map['subtotal'] as num?)?.toDouble() ?? (targetKg * uPrice);

    return OrderItemModel(
      recipeId: map['recipe_id'] as String? ?? '',
      recipeName: map['recipe_name'] as String? ?? '',
      productDescription: map['product_description'] as String?,
      targetAmountKg: targetKg,
      rawCostPerKg: (map['raw_cost_per_kg'] as num?)?.toDouble() ?? 0.0,
      grossProfitPerKg: (map['gross_profit_per_kg'] as num?)?.toDouble() ?? 0.0,
      cashUnitPrice: (map['cash_unit_price'] as num?)?.toDouble() ?? 0.0,
      paymentTermDays: (map['payment_term_days'] as num?)?.toInt() ?? 0,
      monthlyTermRatePct: (map['monthly_term_rate_pct'] as num?)?.toDouble() ?? 0.0,
      termInterestPerKg: (map['payment_term_interest_per_kg'] as num?)?.toDouble() ?? 0.0,
      unitPrice: uPrice,
      subtotal: sub,
    );
  }

  OrderItemModel copyWith({
    String? recipeId,
    String? recipeName,
    String? productDescription,
    double? targetAmountKg,
    double? rawCostPerKg,
    double? grossProfitPerKg,
    double? cashUnitPrice,
    int? paymentTermDays,
    double? monthlyTermRatePct,
    double? termInterestPerKg,
    double? unitPrice,
    double? subtotal,
    Map<String, double>? customMaterialPrices,
  }) {
    return OrderItemModel(
      recipeId: recipeId ?? this.recipeId,
      recipeName: recipeName ?? this.recipeName,
      productDescription: productDescription ?? this.productDescription,
      targetAmountKg: targetAmountKg ?? this.targetAmountKg,
      rawCostPerKg: rawCostPerKg ?? this.rawCostPerKg,
      grossProfitPerKg: grossProfitPerKg ?? this.grossProfitPerKg,
      cashUnitPrice: cashUnitPrice ?? this.cashUnitPrice,
      paymentTermDays: paymentTermDays ?? this.paymentTermDays,
      monthlyTermRatePct: monthlyTermRatePct ?? this.monthlyTermRatePct,
      termInterestPerKg: termInterestPerKg ?? this.termInterestPerKg,
      unitPrice: unitPrice ?? this.unitPrice,
      subtotal: subtotal ?? this.subtotal,
      customMaterialPrices: customMaterialPrices ?? this.customMaterialPrices,
    );
  }
}

class OrderModel {
  final String orderId; // örn: "SIP-2026-1044" veya "TEK-1044"
  final String? quoteId; // Tekliften türemişse referans
  final String customerId;
  final String customerName;
  final String recipeId;
  final String recipeName;
  final double targetAmountKg;
  final double producedAmountKg;
  final double shippedAmountKg;
  final double rawCostPerKg; // Hammadde Maliyeti ($/kg veya €/kg)
  final double grossProfitPerKg; // Brüt Kâr ($/kg veya €/kg - EL İLE)
  final double paymentTermInterestPerKg; // Vade Farkı ($/kg)
  final double unitPrice; // Nihai Birim Fiyat (Hammadde + Kâr + Vade Farkı)
  final String currency; // 'USD', 'EUR', 'TRY'
  final int paymentTermDays; // Vade günü (örn: 30, 45, 60)
  final double taxRatePct; // KDV % (0 veya 20)
  final bool isExport;
  final String status; // QUOTE, PENDING, IN_PRODUCTION, PARTIAL_PRODUCED, PARTIAL_SHIPPED, COMPLETED, CANCELLED
  final String revision; // Revizyon no (örn: "Rev0", "Rev1")
  final DateTime? dueDate; // Termin tarihi
  final DateTime? createdAt;
  final String notes;
  final List<OrderItemModel> items; // Çoklu ürün listesi
  final String? paymentTermsNote; // Proforma ödeme şartları açıklaması
  final List<String>? selectedBankIds; // Proformada seçilen banka şablon kimlikleri
  final int validityDays; // Geçerlilik gün süresi (varsayılan: 15)
  final String deliveryType; // Teslimat şekli (örn: "Fabrika Teslim (EXW)")
  final String deliveryLeadTime; // Teslimat süresi (örn: "3 - 5 İş Günü")
  final List<MaturityItem>? quoteCheques; // Teklife/Siparişe bağlı müşteri çekleri

  const OrderModel({
    required this.orderId,
    this.quoteId,
    required this.customerId,
    required this.customerName,
    this.recipeId = '',
    this.recipeName = '',
    this.targetAmountKg = 0.0,
    this.producedAmountKg = 0.0,
    this.shippedAmountKg = 0.0,
    this.rawCostPerKg = 0.0,
    this.grossProfitPerKg = 0.15,
    this.paymentTermInterestPerKg = 0.0,
    this.unitPrice = 0.0,
    this.currency = 'USD',
    this.paymentTermDays = 0,
    this.taxRatePct = 20.0,
    this.isExport = false,
    this.status = 'PENDING',
    this.revision = 'Rev0',
    this.dueDate,
    this.createdAt,
    this.notes = '',
    this.items = const [],
    this.paymentTermsNote,
    this.selectedBankIds,
    this.validityDays = 15,
    this.deliveryType = 'Fabrika Teslim (EXW)',
    this.deliveryLeadTime = '3 - 5 İş Günü',
    this.quoteCheques,
  });

  /// Tekli veya çoklu tüm kalemleri liste olarak döner
  List<OrderItemModel> get allItems {
    if (items.isNotEmpty) return items;
    if (recipeId.isNotEmpty || recipeName.isNotEmpty) {
      return [
        OrderItemModel(
          recipeId: recipeId,
          recipeName: recipeName,
          targetAmountKg: targetAmountKg,
          rawCostPerKg: rawCostPerKg,
          grossProfitPerKg: grossProfitPerKg,
          cashUnitPrice: rawCostPerKg + grossProfitPerKg,
          paymentTermDays: paymentTermDays,
          monthlyTermRatePct: 0.0,
          termInterestPerKg: paymentTermInterestPerKg,
          unitPrice: unitPrice,
          subtotal: targetAmountKg * unitPrice,
        ),
      ];
    }
    return const [];
  }

  double get inWarehouseKg => (producedAmountKg - shippedAmountKg).clamp(0.0, double.infinity);
  double get remainingProductionKg => (totalTargetKg - producedAmountKg).clamp(0.0, double.infinity);

  double get totalTargetKg {
    if (items.isNotEmpty) {
      return items.fold(0.0, (sum, it) => sum + it.targetAmountKg);
    }
    return targetAmountKg;
  }

  double get subtotal {
    if (items.isNotEmpty) {
      return items.fold(0.0, (sum, it) => sum + (it.targetAmountKg * it.unitPrice));
    }
    return targetAmountKg * unitPrice;
  }

  double get taxAmount => subtotal * (taxRatePct / 100.0);
  double get totalWithTax => subtotal + taxAmount;
  double get totalOrderValue => totalWithTax;

  Map<String, dynamic> toMap() => {
    'order_id': orderId,
    'quote_id': quoteId,
    'customer_id': customerId,
    'customer_name': customerName,
    'recipe_id': recipeId.isNotEmpty ? recipeId : (items.isNotEmpty ? items.first.recipeId : ''),
    'recipe_name': recipeName.isNotEmpty ? recipeName : (items.isNotEmpty ? items.map((i) => i.recipeName).join(', ') : ''),
    'target_amount_kg': totalTargetKg,
    'produced_amount_kg': producedAmountKg,
    'shipped_amount_kg': shippedAmountKg,
    'raw_cost_per_kg': rawCostPerKg,
    'gross_profit_per_kg': grossProfitPerKg,
    'payment_term_interest_per_kg': paymentTermInterestPerKg,
    'unit_price': unitPrice,
    'currency': currency,
    'payment_term_days': paymentTermDays,
    'tax_rate_pct': taxRatePct,
    'is_export': isExport,
    'status': status,
    'revision': revision,
    'due_date': dueDate?.toIso8601String(),
    'created_at': createdAt?.toIso8601String(),
    'notes': notes,
    'items': items.map((i) => i.toMap()).toList(),
    'payment_terms_note': paymentTermsNote,
    'selected_bank_ids': selectedBankIds,
    'validity_days': validityDays,
    'delivery_type': deliveryType,
    'delivery_lead_time': deliveryLeadTime,
    'quote_cheques': quoteCheques?.map((c) => c.toMap()).toList(),
  };

  DateTime get validUntilDate => (createdAt ?? DateTime.now()).add(Duration(days: validityDays));

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    final parsedItems = (map['items'] as List<dynamic>?)
            ?.map((x) => OrderItemModel.fromMap(x as Map<String, dynamic>))
            .toList() ??
        const <OrderItemModel>[];

    final parsedCheques = (map['quote_cheques'] as List<dynamic>?)
            ?.map((x) => MaturityItem.fromMap(x as Map<String, dynamic>))
            .toList();

    return OrderModel(
      orderId: map['order_id'] as String? ?? '',
      quoteId: map['quote_id'] as String?,
      customerId: map['customer_id'] as String? ?? '',
      customerName: map['customer_name'] as String? ?? '',
      recipeId: map['recipe_id'] as String? ?? (parsedItems.isNotEmpty ? parsedItems.first.recipeId : ''),
      recipeName: map['recipe_name'] as String? ?? (parsedItems.isNotEmpty ? parsedItems.map((i) => i.recipeName).join(', ') : ''),
      targetAmountKg: (map['target_amount_kg'] as num?)?.toDouble() ??
          (parsedItems.isNotEmpty ? parsedItems.fold(0.0, (s, i) => s + i.targetAmountKg) : 0.0),
      producedAmountKg: (map['produced_amount_kg'] as num?)?.toDouble() ?? 0.0,
      shippedAmountKg: (map['shipped_amount_kg'] as num?)?.toDouble() ?? 0.0,
      rawCostPerKg: (map['raw_cost_per_kg'] as num?)?.toDouble() ?? 0.0,
      grossProfitPerKg: (map['gross_profit_per_kg'] as num?)?.toDouble() ?? 0.15,
      paymentTermInterestPerKg: (map['payment_term_interest_per_kg'] as num?)?.toDouble() ?? 0.0,
      unitPrice: (map['unit_price'] as num?)?.toDouble() ?? 0.0,
      currency: map['currency'] as String? ?? 'USD',
      paymentTermDays: (map['payment_term_days'] as num?)?.toInt() ?? 0,
      taxRatePct: (map['tax_rate_pct'] as num?)?.toDouble() ?? 20.0,
      isExport: map['is_export'] as bool? ?? false,
      status: map['status'] as String? ?? 'PENDING',
      revision: map['revision'] as String? ?? 'Rev0',
      dueDate: map['due_date'] != null ? DateTime.parse(map['due_date']) : null,
      createdAt: map['created_at'] != null ? DateTime.parse(map['created_at']) : null,
      notes: map['notes'] as String? ?? '',
      items: parsedItems,
      paymentTermsNote: map['payment_terms_note'] as String?,
      selectedBankIds: (map['selected_bank_ids'] as List<dynamic>?)?.map((e) => e.toString()).toList(),
      validityDays: (map['validity_days'] as num?)?.toInt() ?? 15,
      deliveryType: map['delivery_type'] as String? ?? 'Fabrika Teslim (EXW)',
      deliveryLeadTime: map['delivery_lead_time'] as String? ?? '3 - 5 İş Günü',
      quoteCheques: parsedCheques,
    );
  }

  OrderModel copyWith({
    String? orderId,
    String? quoteId,
    String? customerId,
    String? customerName,
    String? recipeId,
    String? recipeName,
    double? targetAmountKg,
    double? producedAmountKg,
    double? shippedAmountKg,
    double? rawCostPerKg,
    double? grossProfitPerKg,
    double? paymentTermInterestPerKg,
    double? unitPrice,
    String? currency,
    int? paymentTermDays,
    double? taxRatePct,
    bool? isExport,
    String? status,
    String? revision,
    DateTime? dueDate,
    DateTime? createdAt,
    String? notes,
    List<OrderItemModel>? items,
    String? paymentTermsNote,
    List<String>? selectedBankIds,
    int? validityDays,
    String? deliveryType,
    String? deliveryLeadTime,
    List<MaturityItem>? quoteCheques,
  }) {
    return OrderModel(
      orderId: orderId ?? this.orderId,
      quoteId: quoteId ?? this.quoteId,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      recipeId: recipeId ?? this.recipeId,
      recipeName: recipeName ?? this.recipeName,
      targetAmountKg: targetAmountKg ?? this.targetAmountKg,
      producedAmountKg: producedAmountKg ?? this.producedAmountKg,
      shippedAmountKg: shippedAmountKg ?? this.shippedAmountKg,
      rawCostPerKg: rawCostPerKg ?? this.rawCostPerKg,
      grossProfitPerKg: grossProfitPerKg ?? this.grossProfitPerKg,
      paymentTermInterestPerKg: paymentTermInterestPerKg ?? this.paymentTermInterestPerKg,
      unitPrice: unitPrice ?? this.unitPrice,
      currency: currency ?? this.currency,
      paymentTermDays: paymentTermDays ?? this.paymentTermDays,
      taxRatePct: taxRatePct ?? this.taxRatePct,
      isExport: isExport ?? this.isExport,
      status: status ?? this.status,
      revision: revision ?? this.revision,
      dueDate: dueDate ?? this.dueDate,
      createdAt: createdAt ?? this.createdAt,
      notes: notes ?? this.notes,
      items: items ?? this.items,
      paymentTermsNote: paymentTermsNote ?? this.paymentTermsNote,
      selectedBankIds: selectedBankIds ?? this.selectedBankIds,
      validityDays: validityDays ?? this.validityDays,
      deliveryType: deliveryType ?? this.deliveryType,
      deliveryLeadTime: deliveryLeadTime ?? this.deliveryLeadTime,
      quoteCheques: quoteCheques ?? this.quoteCheques,
    );
  }
}
