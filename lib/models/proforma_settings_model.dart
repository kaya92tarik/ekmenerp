
class ProformaBankTemplate {
  final String id;
  final String accountTitle;
  final String bankName;
  final String branch;
  final String accountNumber;
  final String currency;
  final String iban;
  final bool isSelected;

  const ProformaBankTemplate({
    required this.id,
    required this.accountTitle,
    required this.bankName,
    required this.branch,
    required this.accountNumber,
    required this.currency,
    required this.iban,
    this.isSelected = true,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'account_title': accountTitle,
    'bank_name': bankName,
    'branch': branch,
    'account_number': accountNumber,
    'currency': currency,
    'iban': iban,
    'is_selected': isSelected,
  };

  factory ProformaBankTemplate.fromMap(Map<String, dynamic> map) {
    return ProformaBankTemplate(
      id: map['id'] as String? ?? '',
      accountTitle: map['account_title'] as String? ?? 'EKMEN PLASTİK SAN.VE TİC.LTD.ŞTİ.',
      bankName: map['bank_name'] as String? ?? '',
      branch: map['branch'] as String? ?? '',
      accountNumber: map['account_number'] as String? ?? '',
      currency: map['currency'] as String? ?? 'TL',
      iban: map['iban'] as String? ?? '',
      isSelected: map['is_selected'] as bool? ?? true,
    );
  }

  ProformaBankTemplate copyWith({
    String? id,
    String? accountTitle,
    String? bankName,
    String? branch,
    String? accountNumber,
    String? currency,
    String? iban,
    bool? isSelected,
  }) {
    return ProformaBankTemplate(
      id: id ?? this.id,
      accountTitle: accountTitle ?? this.accountTitle,
      bankName: bankName ?? this.bankName,
      branch: branch ?? this.branch,
      accountNumber: accountNumber ?? this.accountNumber,
      currency: currency ?? this.currency,
      iban: iban ?? this.iban,
      isSelected: isSelected ?? this.isSelected,
    );
  }

  static List<ProformaBankTemplate> defaultTemplates() {
    return [
      const ProformaBankTemplate(
        id: 'bank-kuveyt-tl',
        accountTitle: 'EKMEN PLASTİK SAN.VE TİC.LTD.ŞTİ.',
        bankName: 'KUVEYT TÜRK KATILIM BANKASI A.Ş',
        branch: '0082 / TUZLA SAN.',
        accountNumber: '461295',
        currency: 'TL',
        iban: 'TR47 0020 5000 0004 6129 5000 02',
        isSelected: true,
      ),
      const ProformaBankTemplate(
        id: 'bank-kuveyt-usd',
        accountTitle: 'EKMEN PLASTİK SAN.VE TİC.LTD.ŞTİ.',
        bankName: 'KUVEYT TÜRK KATILIM BANKASI A.Ş',
        branch: '0082 / TUZLA SAN.',
        accountNumber: '461295',
        currency: 'USD',
        iban: 'TR20 0020 5000 0004 6129 5000 03',
        isSelected: false,
      ),
      const ProformaBankTemplate(
        id: 'bank-kuveyt-eur',
        accountTitle: 'EKMEN PLASTİK SAN.VE TİC.LTD.ŞTİ.',
        bankName: 'KUVEYT TÜRK KATILIM BANKASI A.Ş',
        branch: '0082 / TUZLA SAN.',
        accountNumber: '461295',
        currency: 'EUR',
        iban: 'TR93 0020 5000 0004 6129 5000 04',
        isSelected: false,
      ),
    ];
  }
}

class ProformaPaymentConditionTemplate {
  final String id;
  final String title;
  final String conditionsNote;

  const ProformaPaymentConditionTemplate({
    required this.id,
    required this.title,
    required this.conditionsNote,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'conditions_note': conditionsNote,
  };

  factory ProformaPaymentConditionTemplate.fromMap(Map<String, dynamic> map) {
    return ProformaPaymentConditionTemplate(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      conditionsNote: map['conditions_note'] as String? ?? '',
    );
  }

  ProformaPaymentConditionTemplate copyWith({
    String? id,
    String? title,
    String? conditionsNote,
  }) {
    return ProformaPaymentConditionTemplate(
      id: id ?? this.id,
      title: title ?? this.title,
      conditionsNote: conditionsNote ?? this.conditionsNote,
    );
  }

  static List<ProformaPaymentConditionTemplate> defaultTemplates() {
    const standardClause =
        'TAHSİLAT GÜNÜNDEKİ T.C. MERKEZ BANKASI SAAT 12:00 DÖVİZ SATIŞ KURU BAZ ALINACAKTIR.\nPEŞİNAT ÖDEMESİNDEN SONRA SİPARİŞİNİZİN ÜRETİMİNE BAŞLANACAKTIR.';
    return const [
      ProformaPaymentConditionTemplate(
        id: 'pay-nakit',
        title: 'NAKİT',
        conditionsNote: standardClause,
      ),
      ProformaPaymentConditionTemplate(
        id: 'pay-30gun',
        title: '30 GÜN VADELİ ÇEK',
        conditionsNote: standardClause,
      ),
      ProformaPaymentConditionTemplate(
        id: 'pay-60gun',
        title: '60 GÜN VADELİ ÇEK',
        conditionsNote: standardClause,
      ),
      ProformaPaymentConditionTemplate(
        id: 'pay-90gun',
        title: '90 GÜN VADELİ ÇEK',
        conditionsNote: standardClause,
      ),
      ProformaPaymentConditionTemplate(
        id: 'pay-pesin-bakiye',
        title: '%50 PEŞİN / %50 SEVKİYATTA NAKİT',
        conditionsNote: standardClause,
      ),
    ];
  }
}

class ProformaDeliveryTypeTemplate {
  final String id;
  final String title;

  const ProformaDeliveryTypeTemplate({
    required this.id,
    required this.title,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
  };

  factory ProformaDeliveryTypeTemplate.fromMap(Map<String, dynamic> map) {
    return ProformaDeliveryTypeTemplate(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
    );
  }

  ProformaDeliveryTypeTemplate copyWith({
    String? id,
    String? title,
  }) {
    return ProformaDeliveryTypeTemplate(
      id: id ?? this.id,
      title: title ?? this.title,
    );
  }

  static List<ProformaDeliveryTypeTemplate> defaultTemplates() {
    return const [
      ProformaDeliveryTypeTemplate(id: 'del-exw', title: 'Fabrika Teslim (EXW)'),
      ProformaDeliveryTypeTemplate(id: 'del-depo', title: 'Müşteri Depo Teslim'),
      ProformaDeliveryTypeTemplate(id: 'del-fob', title: 'FOB İstanbul'),
      ProformaDeliveryTypeTemplate(id: 'del-cif', title: 'CIF / CFR'),
    ];
  }
}
