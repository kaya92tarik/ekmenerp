class TdsSnippetTemplate {
  final String id;
  final String category; // 'grade', 'overview', 'compliance'
  final String title;
  final String contentTr;
  final String contentEn;

  const TdsSnippetTemplate({
    required this.id,
    required this.category,
    required this.title,
    required this.contentTr,
    required this.contentEn,
  });

  String getContent(String lang) {
    if (lang == 'TR') return contentTr.isNotEmpty ? contentTr : contentEn;
    if (lang == 'EN') return contentEn.isNotEmpty ? contentEn : contentTr;
    // TR_EN
    if (contentEn.isNotEmpty && contentTr.isNotEmpty && contentEn != contentTr) {
      return '$contentEn\n$contentTr';
    }
    return contentTr.isNotEmpty ? contentTr : contentEn;
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'category': category,
    'title': title,
    'content_tr': contentTr,
    'content_en': contentEn,
  };

  factory TdsSnippetTemplate.fromMap(Map<String, dynamic> map) {
    return TdsSnippetTemplate(
      id: map['id'] as String? ?? '',
      category: map['category'] as String? ?? 'overview',
      title: map['title'] as String? ?? '',
      contentTr: map['content_tr'] as String? ?? '',
      contentEn: map['content_en'] as String? ?? '',
    );
  }

  TdsSnippetTemplate copyWith({
    String? id,
    String? category,
    String? title,
    String? contentTr,
    String? contentEn,
  }) {
    return TdsSnippetTemplate(
      id: id ?? this.id,
      category: category ?? this.category,
      title: title ?? this.title,
      contentTr: contentTr ?? this.contentTr,
      contentEn: contentEn ?? this.contentEn,
    );
  }

  static List<TdsSnippetTemplate> defaultTemplates() {
    return const [
      // 1. ÜRÜN SINIFI (GRADE) ŞABLONLARI
      TdsSnippetTemplate(
        id: 'grade-med',
        category: 'grade',
        title: 'MEDICAL GRADE PVC',
        contentTr: 'MEDICAL GRADE PVC',
        contentEn: 'MEDICAL GRADE PVC',
      ),
      TdsSnippetTemplate(
        id: 'grade-cable',
        category: 'grade',
        title: 'CABLE GRADE PVC',
        contentTr: 'CABLE GRADE PVC',
        contentEn: 'CABLE GRADE PVC',
      ),
      TdsSnippetTemplate(
        id: 'grade-extrusion',
        category: 'grade',
        title: 'EXTRUSION GRADE PVC',
        contentTr: 'EXTRUSION GRADE PVC',
        contentEn: 'EXTRUSION GRADE PVC',
      ),
      TdsSnippetTemplate(
        id: 'grade-injection',
        category: 'grade',
        title: 'INJECTION GRADE PVC',
        contentTr: 'INJECTION GRADE PVC',
        contentEn: 'INJECTION GRADE PVC',
      ),
      TdsSnippetTemplate(
        id: 'grade-footwear',
        category: 'grade',
        title: 'FOOTWEAR GRADE PVC',
        contentTr: 'FOOTWEAR GRADE PVC',
        contentEn: 'FOOTWEAR GRADE PVC',
      ),
      TdsSnippetTemplate(
        id: 'grade-soft',
        category: 'grade',
        title: 'SOFT PVC COMPOUND',
        contentTr: 'SOFT PVC COMPOUND',
        contentEn: 'SOFT PVC COMPOUND',
      ),
      TdsSnippetTemplate(
        id: 'grade-rigid',
        category: 'grade',
        title: 'RIGID PVC COMPOUND',
        contentTr: 'RIGID PVC COMPOUND',
        contentEn: 'RIGID PVC COMPOUND',
      ),
      TdsSnippetTemplate(
        id: 'grade-gasket',
        category: 'grade',
        title: 'PROFILE & GASKET PVC',
        contentTr: 'PROFILE & GASKET PVC',
        contentEn: 'PROFILE & GASKET PVC',
      ),

      // 2. ÜRÜN TANIMI (OVERVIEW) ŞABLONLARI
      TdsSnippetTemplate(
        id: 'ov-med',
        category: 'overview',
        title: 'Medikal Uygulama Şablonu',
        contentTr: 'Granül formda, ekstrüzyon ve enjeksiyon uygulamaları için özel olarak geliştirilmiş medikal seviye PVC compound ürünüdür. RoHS ve REACH direktiflerine tam uyumludur.',
        contentEn: 'High quality medical grade PVC compound in granule form, designed for extrusion and injection applications. RoHS and REACH compliant.',
      ),
      TdsSnippetTemplate(
        id: 'ov-cable',
        category: 'overview',
        title: 'Kablo İzolasyon & Kılıf Şablonu',
        contentTr: 'Kablo izolasyon ve kılıf uygulamaları için geliştirilmiş yüksek esneklik, elektriksel yalıtım ve üstün yüzey kalitesi sağlayan kablo tipi PVC compound ürünüdür.',
        contentEn: 'High performance cable grade PVC compound engineered for insulation and jacketing applications, offering outstanding flexibility, electrical resistance, and surface smoothness.',
      ),
      TdsSnippetTemplate(
        id: 'ov-profile',
        category: 'overview',
        title: 'Profil, Fitil & Conta Şablonu',
        contentTr: 'Ekstrüzyon profil, conta, manyetik fitil ve sızdırmazlık elemanları için geliştirilmiş, mükemmel işlenebilirlik ve boyutsal kararlılık sunan esnek PVC compound ürünüdür.',
        contentEn: 'Extrusion grade flexible PVC compound developed for weatherstripping, gaskets, and profile applications with excellent processability and dimensional stability.',
      ),
      TdsSnippetTemplate(
        id: 'ov-injection',
        category: 'overview',
        title: 'Enjeksiyon & Ayakkabı Tabanı',
        contentTr: 'Ayakkabı tabanı, terlik ve teknik enjeksiyon parçaları için yüksek aşınma dayanımı ve elastikiyete sahip enjeksiyonluk PVC compound ürünüdür.',
        contentEn: 'Injection moulding grade PVC compound suitable for footwear soles, technical parts, and general purpose mouldings with high abrasion resistance.',
      ),
      TdsSnippetTemplate(
        id: 'ov-standard',
        category: 'overview',
        title: 'Genel Amaçlı PVC Granül',
        contentTr: 'Genel amaçlı ekstrüzyon ve enjeksiyon prosesleri için geliştirilmiş homojen, kolay işlenebilir standart PVC granül compound ürünüdür.',
        contentEn: 'General purpose PVC granule compound designed for extrusion and moulding with excellent processability and uniform dispersion.',
      ),

      // 3. UYGUNLUK VE NOTLAR (COMPLIANCE & NOTES)
      TdsSnippetTemplate(
        id: 'comp-rohs',
        category: 'compliance',
        title: 'RoHS & REACH Uyumluluğu',
        contentTr: 'Orijinal TDS belgesinde belirtildiği üzere RoHS ve REACH direktiflerine tam uyumludur.',
        contentEn: 'RoHS and REACH compliant, as declared in the technical specifications.',
      ),
      TdsSnippetTemplate(
        id: 'comp-hffr',
        category: 'compliance',
        title: 'Halogen-Free (HFFR / Halojensiz)',
        contentTr: 'Halojensiz (HFFR) alev iletmez formülasyona sahiptir.',
        contentEn: 'Halogen-Free flame retardant (HFFR) formulation.',
      ),
      TdsSnippetTemplate(
        id: 'comp-fda',
        category: 'compliance',
        title: 'FDA Gıda Temasına Uygunluk',
        contentTr: 'FDA gıda temas regülasyonlarına uygun hammaddeler ile formüle edilmiştir.',
        contentEn: 'Formulated in compliance with FDA food contact regulations.',
      ),
      TdsSnippetTemplate(
        id: 'comp-phthalate',
        category: 'compliance',
        title: 'Ftalatsız (Phthalate-Free / Non-Toxic)',
        contentTr: 'AB direktiflerine uygun ftalatsız (Phthalate-Free) ve toksik olmayan bileşenler içerir.',
        contentEn: 'Phthalate-Free non-toxic formulation compliant with EU directives.',
      ),
      TdsSnippetTemplate(
        id: 'comp-uv',
        category: 'compliance',
        title: 'UV & Dış Ortam Dayanımı',
        contentTr: 'Yüksek dış ortam hava şartları ve güneş ışığı dayanımı için UV stabilizatörleri ile güçlendirilmiştir.',
        contentEn: 'Enhanced with UV stabilizers for high outdoor weather and sunlight resistance.',
      ),
      TdsSnippetTemplate(
        id: 'comp-process',
        category: 'compliance',
        title: 'Proses & Test Tavsiyesi Notu',
        contentTr: 'İşleme sıcaklıkları ve ek test değerleri müşteri proses şartlarına göre optimize edilebilir. Belirtilen değerler ürünün tipik veri değerleridir; nihai uygulama için uygunluk teyit edilmelidir.',
        contentEn: 'Processing temperatures and additional test values can be optimized according to customer equipment. Values shown are typical product data; suitability for the final application should be verified.',
      ),
    ];
  }
}
