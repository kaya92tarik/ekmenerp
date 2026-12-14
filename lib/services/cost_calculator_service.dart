import '../models/raw_material_model.dart';
import '../models/recipe_model.dart';

class CostCalculatorService {
  /// 1 kg reçete hammadde maliyetini hesaplar (seçilen hedef para biriminde)
  static double calculateRecipeUnitCost({
    required RecipeModel recipe,
    required List<RawMaterialModel> materials,
    String targetCurrency = 'USD',
    double usdTry = 38.50,
    double eurUsd = 1.085,
  }) {
    if (recipe.items.isEmpty || recipe.totalBatchKg <= 0) return 0.0;

    double totalCostInTarget = 0.0;
    for (final item in recipe.items) {
      final mat = materials.firstWhere(
        (m) => m.materialId == item.materialId,
        orElse: () => RawMaterialModel(
          materialId: item.materialId,
          name: item.name,
          category: 'ADDITIVE',
          currentMarketPrice: 1.0,
        ),
      );

      // Önce fiyatı USD'ye çevir
      double priceInUsd = mat.currentMarketPrice;
      if (mat.currency == 'EUR') {
        priceInUsd = mat.currentMarketPrice * eurUsd;
      } else if (mat.currency == 'TRY') {
        priceInUsd = mat.currentMarketPrice / (usdTry > 0 ? usdTry : 38.50);
      }

      // USD'den hedef para birimine çevir
      double priceInTarget = priceInUsd;
      if (targetCurrency == 'EUR') {
        priceInTarget = priceInUsd / (eurUsd > 0 ? eurUsd : 1.085);
      } else if (targetCurrency == 'TRY') {
        priceInTarget = priceInUsd * usdTry;
      }

      totalCostInTarget += item.amountKg * priceInTarget;
    }

    return totalCostInTarget / recipe.totalBatchKg;
  }

  /// Teorik PVC bileşik yoğunluğunu hesaplar (g/cm³)
  /// Formül: Toplam Kütle / Toplam Hacim (Hacim = Kütle / Yoğunluk)
  static double calculateTheoreticalDensity({
    required List<RecipeItem> items,
    required List<RawMaterialModel> materials,
  }) {
    double totalMass = 0.0;
    double totalVolume = 0.0;

    for (final item in items) {
      final mat = materials.firstWhere(
        (m) => m.materialId == item.materialId,
        orElse: () => RawMaterialModel(
          materialId: item.materialId,
          name: item.name,
          category: 'ADDITIVE',
          density: 1.40,
        ),
      );

      final density = mat.density > 0 ? mat.density : 1.40;
      totalMass += item.amountKg;
      totalVolume += (item.amountKg / density);
    }

    if (totalVolume <= 0) return 1.40;
    return totalMass / totalVolume;
  }

  /// Teklif satış birim fiyatını hesaplar:
  /// Kullanıcı isteği:
  /// - Genel gider payı kaldırıldı
  /// - Brüt Kâr Marjı seçilen para birimi cinsinden EL İLE girilir (örn: 0.15 USD/kg)
  /// - Vade farkı el ile girilir veya gün sayısına göre otomatik hesaplanır
  /// - KDV oranı eklenir
  static double calculateUnitPrice({
    required double rawCostPerKg,
    required double grossProfitPerKg,
    required double paymentTermInterestPerKg,
  }) {
    return (rawCostPerKg + grossProfitPerKg + paymentTermInterestPerKg).clamp(0.0, double.infinity);
  }

  /// Vade gün sayısına ve 30 günlük aylık vade oranına göre peşin satış fiyatı üzerinden vade farkını hesaplar ($/kg veya hedef birim)
  /// Formül: Peşin Satış Fiyatı (Hammadde Maliyeti + Brüt Kâr) * (Vade Gün Sayısı / 30) * (30 Günlük Vade Oranı / 100)
  static double calculateSuggestedTermInterest({
    required double basePricePerKg,
    required int paymentTermDays,
    double monthlyInterestPct = 3.5, // 30 günlük aylık vade oranı (%)
  }) {
    if (paymentTermDays <= 0 || monthlyInterestPct <= 0 || basePricePerKg <= 0) return 0.0;
    final termFactor = (paymentTermDays / 30.0) * (monthlyInterestPct / 100.0);
    return basePricePerKg * termFactor;
  }
}
