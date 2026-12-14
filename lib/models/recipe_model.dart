class RecipeItem {
  final String materialId;
  final String name;
  final double amountKg;

  const RecipeItem({
    required this.materialId,
    required this.name,
    required this.amountKg,
  });

  Map<String, dynamic> toMap() => {
    'material_id': materialId,
    'name': name,
    'amount_kg': amountKg,
  };

  factory RecipeItem.fromMap(Map<String, dynamic> map) {
    return RecipeItem(
      materialId: map['material_id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      amountKg: (map['amount_kg'] as num?)?.toDouble() ?? 0.0,
    );
  }

  RecipeItem copyWith({
    String? materialId,
    String? name,
    double? amountKg,
  }) {
    return RecipeItem(
      materialId: materialId ?? this.materialId,
      name: name ?? this.name,
      amountKg: amountKg ?? this.amountKg,
    );
  }
}

class TdsPropertyItem {
  final String property; // e.g. "Density" or "Yoğunluk"
  final String unit; // e.g. "g/cm³"
  final String value; // e.g. "1.40 ± 0.02"
  final String testMethod; // e.g. "ASTM D792-08"

  const TdsPropertyItem({
    required this.property,
    required this.unit,
    required this.value,
    required this.testMethod,
  });

  Map<String, dynamic> toMap() => {
    'property': property,
    'unit': unit,
    'value': value,
    'test_method': testMethod,
  };

  factory TdsPropertyItem.fromMap(Map<String, dynamic> map) => TdsPropertyItem(
    property: map['property'] as String? ?? '',
    unit: map['unit'] as String? ?? '',
    value: map['value'] as String? ?? '',
    testMethod: map['test_method'] as String? ?? '',
  );

  TdsPropertyItem copyWith({
    String? property,
    String? unit,
    String? value,
    String? testMethod,
  }) => TdsPropertyItem(
    property: property ?? this.property,
    unit: unit ?? this.unit,
    value: value ?? this.value,
    testMethod: testMethod ?? this.testMethod,
  );
}

class TdsSpecs {
  final String productGrade; // e.g. "MEDICAL GRADE PVC", "CABLE GRADE PVC"
  final String overview; // Ürün açıklaması
  final String physicalForm; // "Granule"
  final String color; // "Blue", "Doğal", vb.
  final List<TdsPropertyItem> characteristics;
  final String complianceNotes; // RoHS and REACH compliant, etc.
  final String revision; // "01"
  final String language; // "TR_EN", "EN", "TR"

  // Legacy fields
  final double tensileStrengthMpa; // Çekme Dayanımı
  final double elongationAtBreakPct; // Kopma Uzaması %
  final String shoreHardness; // Shore A veya D
  final double density; // Fiili Özgül Ağırlık g/cm³
  final String notes;

  const TdsSpecs({
    this.productGrade = 'PVC COMPOUND',
    this.overview = '',
    this.physicalForm = 'Granule',
    this.color = '',
    this.characteristics = const [],
    this.complianceNotes = '',
    this.revision = '01',
    this.language = 'TR_EN',
    this.tensileStrengthMpa = 15.0,
    this.elongationAtBreakPct = 300.0,
    this.shoreHardness = '70A',
    this.density = 1.34,
    this.notes = '',
  });

  static List<TdsPropertyItem> createDefaultCharacteristics({
    double density = 1.40,
    String shore = '80A',
    double tensileStrength = 13.0,
    double elongation = 300.0,
    String lang = 'TR_EN',
  }) {
    final densityName = lang == 'TR' ? 'Yoğunluk' : (lang == 'EN' ? 'Density' : 'Density / Yoğunluk');
    final hardnessName = lang == 'TR' ? 'Sertlik' : (lang == 'EN' ? 'Durometer Hardness' : 'Durometer Hardness / Sertlik');
    final tensileName = lang == 'TR' ? 'Kopma Mukavemeti' : (lang == 'EN' ? 'Tensile Strength' : 'Tensile Strength / Çekme Mukavemeti');
    final elongationName = lang == 'TR' ? 'Kopma Uzaması' : (lang == 'EN' ? 'Elongation at Break' : 'Elongation at Break / Kopma Uzaması');
    final waterName = lang == 'TR' ? 'Su Emme (24s)' : (lang == 'EN' ? 'Water Absorption (24h)' : 'Water Absorption (24h) / Su Emme');

    final cleanShore = shore.replaceAll(RegExp(r'[^0-9]'), '');
    final shoreVal = cleanShore.isNotEmpty ? cleanShore : '80';
    final shoreType = shore.toUpperCase().contains('D') ? 'Shore D' : 'Shore A';

    return [
      TdsPropertyItem(
        property: densityName,
        unit: 'g/cm3',
        value: '${density.toStringAsFixed(2)} +/- 0.02',
        testMethod: 'ASTM D792-08',
      ),
      TdsPropertyItem(
        property: hardnessName,
        unit: shoreType,
        value: '$shoreVal +/- 2',
        testMethod: 'ASTM D2240-15',
      ),
      TdsPropertyItem(
        property: tensileName,
        unit: 'N/mm2',
        value: '>= ${tensileStrength.toInt()}',
        testMethod: 'ASTM D638-M',
      ),
      TdsPropertyItem(
        property: elongationName,
        unit: '%',
        value: '>= ${elongation.toInt()}',
        testMethod: 'ASTM D638-M',
      ),
      TdsPropertyItem(
        property: waterName,
        unit: '-',
        value: '0.01',
        testMethod: 'ASTM D570-10',
      ),
    ];
  }

  Map<String, dynamic> toMap() => {
    'product_grade': productGrade,
    'overview': overview,
    'physical_form': physicalForm,
    'color': color,
    'characteristics': characteristics.map((c) => c.toMap()).toList(),
    'compliance_notes': complianceNotes,
    'revision': revision,
    'language': language,
    'tensile_strength_mpa': tensileStrengthMpa,
    'elongation_at_break_pct': elongationAtBreakPct,
    'shore_hardness': shoreHardness,
    'density': density,
    'notes': notes,
  };

  factory TdsSpecs.fromMap(Map<String, dynamic> map) {
    final density = (map['density'] as num?)?.toDouble() ?? 1.34;
    final shore = map['shore_hardness'] as String? ?? '70A';
    final tensile = (map['tensile_strength_mpa'] as num?)?.toDouble() ?? 15.0;
    final elongation = (map['elongation_at_break_pct'] as num?)?.toDouble() ?? 300.0;
    final lang = map['language'] as String? ?? 'TR_EN';

    List<TdsPropertyItem> chars = [];
    if (map['characteristics'] != null && (map['characteristics'] as List).isNotEmpty) {
      chars = (map['characteristics'] as List)
          .map((i) => TdsPropertyItem.fromMap(Map<String, dynamic>.from(i as Map)))
          .toList();
    } else {
      chars = createDefaultCharacteristics(
        density: density,
        shore: shore,
        tensileStrength: tensile,
        elongation: elongation,
        lang: lang,
      );
    }

    return TdsSpecs(
      productGrade: map['product_grade'] as String? ?? 'PVC COMPOUND',
      overview: map['overview'] as String? ?? '',
      physicalForm: map['physical_form'] as String? ?? 'Granule',
      color: map['color'] as String? ?? '',
      characteristics: chars,
      complianceNotes: map['compliance_notes'] as String? ?? '',
      revision: map['revision'] as String? ?? '01',
      language: lang,
      tensileStrengthMpa: tensile,
      elongationAtBreakPct: elongation,
      shoreHardness: shore,
      density: density,
      notes: map['notes'] as String? ?? '',
    );
  }

  TdsSpecs copyWith({
    String? productGrade,
    String? overview,
    String? physicalForm,
    String? color,
    List<TdsPropertyItem>? characteristics,
    String? complianceNotes,
    String? revision,
    String? language,
    double? tensileStrengthMpa,
    double? elongationAtBreakPct,
    String? shoreHardness,
    double? density,
    String? notes,
  }) {
    return TdsSpecs(
      productGrade: productGrade ?? this.productGrade,
      overview: overview ?? this.overview,
      physicalForm: physicalForm ?? this.physicalForm,
      color: color ?? this.color,
      characteristics: characteristics ?? this.characteristics,
      complianceNotes: complianceNotes ?? this.complianceNotes,
      revision: revision ?? this.revision,
      language: language ?? this.language,
      tensileStrengthMpa: tensileStrengthMpa ?? this.tensileStrengthMpa,
      elongationAtBreakPct: elongationAtBreakPct ?? this.elongationAtBreakPct,
      shoreHardness: shoreHardness ?? this.shoreHardness,
      density: density ?? this.density,
      notes: notes ?? this.notes,
    );
  }
}

class RecipeModel {
  final String recipeId;
  final String name;
  final String customerName; // Özel müşteri adı veya 'Genel / Standart'
  final String properties; // Örn: 'Yağ Dayanımı, Soğuk Dayanımı (-25°C), UV Dayanımlı, Alev Geciktirici'
  final String color;
  final String measuredShore; // örn: "70A", "75A", "55D"
  final double measuredDensity; // g/cm³ (EL İLE)
  final double calculatedTheoreticalDensity; // g/cm³
  final double totalBatchKg;
  final List<RecipeItem> items;
  final TdsSpecs tdsSpecs;
  final String notes;

  const RecipeModel({
    required this.recipeId,
    required this.name,
    this.customerName = 'Genel / Standart',
    this.properties = '',
    this.color = 'Doğal',
    this.measuredShore = '70A',
    this.measuredDensity = 1.34,
    this.calculatedTheoreticalDensity = 1.338,
    this.totalBatchKg = 100.0,
    this.items = const [],
    this.tdsSpecs = const TdsSpecs(),
    this.notes = '',
  });

  String get specialProperties => properties;

  Map<String, dynamic> toMap() => {
    'recipe_id': recipeId,
    'name': name,
    'customer_name': customerName,
    'properties': properties,
    'color': color,
    'measured_shore': measuredShore,
    'measured_density': measuredDensity,
    'calculated_theoretical_density': calculatedTheoreticalDensity,
    'total_batch_kg': totalBatchKg,
    'items': items.map((i) => i.toMap()).toList(),
    'tds_specs': tdsSpecs.toMap(),
    'notes': notes,
  };

  factory RecipeModel.fromMap(Map<String, dynamic> map) {
    return RecipeModel(
      recipeId: map['recipe_id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      customerName: map['customer_name'] as String? ?? 'Genel / Standart',
      properties: map['properties'] as String? ?? '',
      color: map['color'] as String? ?? 'Doğal',
      measuredShore: map['measured_shore'] as String? ?? '70A',
      measuredDensity: (map['measured_density'] as num?)?.toDouble() ?? 1.34,
      calculatedTheoreticalDensity: (map['calculated_theoretical_density'] as num?)?.toDouble() ?? 1.338,
      totalBatchKg: (map['total_batch_kg'] as num?)?.toDouble() ?? 100.0,
      items: (map['items'] as List<dynamic>?)
              ?.map((i) => RecipeItem.fromMap(Map<String, dynamic>.from(i as Map)))
              .toList() ??
          [],
      tdsSpecs: map['tds_specs'] != null
          ? TdsSpecs.fromMap(Map<String, dynamic>.from(map['tds_specs'] as Map))
          : const TdsSpecs(),
      notes: map['notes'] as String? ?? '',
    );
  }

  RecipeModel copyWith({
    String? recipeId,
    String? name,
    String? customerName,
    String? properties,
    String? color,
    String? measuredShore,
    double? measuredDensity,
    double? calculatedTheoreticalDensity,
    double? totalBatchKg,
    List<RecipeItem>? items,
    TdsSpecs? tdsSpecs,
    String? notes,
  }) {
    return RecipeModel(
      recipeId: recipeId ?? this.recipeId,
      name: name ?? this.name,
      customerName: customerName ?? this.customerName,
      properties: properties ?? this.properties,
      color: color ?? this.color,
      measuredShore: measuredShore ?? this.measuredShore,
      measuredDensity: measuredDensity ?? this.measuredDensity,
      calculatedTheoreticalDensity: calculatedTheoreticalDensity ?? this.calculatedTheoreticalDensity,
      totalBatchKg: totalBatchKg ?? this.totalBatchKg,
      items: items ?? this.items,
      tdsSpecs: tdsSpecs ?? this.tdsSpecs,
      notes: notes ?? this.notes,
    );
  }
}
