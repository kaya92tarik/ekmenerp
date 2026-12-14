import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/customer_model.dart';
import '../models/raw_material_model.dart';
import '../models/recipe_model.dart';
import 'database_service.dart';

class ExcelDataImportService {
  static const String assetPath = 'assets/data/company_import_data.json';

  /// JSON dosyasındaki özet istatistikleri okur
  static Future<Map<String, dynamic>?> getSummaryStats() async {
    try {
      final jsonString = await rootBundle.loadString(assetPath);
      final dynamic decoded = jsonDecode(jsonString);
      if (decoded is Map<String, dynamic>) {
        return {
          'version': decoded['version'] ?? '1.0',
          'stats': decoded['stats'] ?? {},
          'customers_count': (decoded['customers'] as List?)?.length ?? 0,
          'materials_count': (decoded['raw_materials'] as List?)?.length ?? 0,
          'recipes_count': (decoded['recipes'] as List?)?.length ?? 0,
        };
      }
    } catch (e) {
      debugPrint('Error reading import stats: $e');
    }
    return null;
  }

  /// Aktarımı çalıştırır
  static Future<Map<String, int>> executeImport({bool overwrite = false}) async {
    final jsonString = await rootBundle.loadString(assetPath);
    final dynamic decoded = jsonDecode(jsonString);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Geçersiz veri dosyası formatı!');
    }

    final rawCustList = decoded['customers'] as List? ?? [];
    final rawMatList = decoded['raw_materials'] as List? ?? [];
    final rawRecList = decoded['recipes'] as List? ?? [];

    final customers = rawCustList.map((c) => CustomerModel.fromMap(Map<String, dynamic>.from(c as Map))).toList();
    final materials = rawMatList.map((m) => RawMaterialModel.fromMap(Map<String, dynamic>.from(m as Map))).toList();
    final recipes = rawRecList.map((r) => RecipeModel.fromMap(Map<String, dynamic>.from(r as Map))).toList();

    await DatabaseService.instance.bulkImportData(
      newCustomers: customers,
      newMaterials: materials,
      newRecipes: recipes,
      overwrite: overwrite,
    );

    return {
      'customers': customers.length,
      'materials': materials.length,
      'recipes': recipes.length,
    };
  }

  /// Kullanıcıya aktarım onay modalı gösterir
  static void showImportConfirmationDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        bool isLoading = false;
        String? statusMsg;

        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              title: const Row(
                children: [
                  Icon(Icons.file_download_done, color: Color(0xFF38BDF8), size: 24),
                  SizedBox(width: 8),
                  Text('Excel Verilerini İçeri Aktar (v1)', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: isLoading
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(color: Color(0xFF38BDF8)),
                          const SizedBox(height: 16),
                          Text(statusMsg ?? 'Veriler sisteme ve veritabanına aktarılıyor...', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Hazırlanan Excel verileri temizlenip standardize edilmiş formatta sisteme yüklenecektir:',
                            style: TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFF334155)),
                            ),
                            child: const Column(
                              children: [
                                _StatRow(label: 'Standardize Cari / Müşteri:', value: '134 Firma & Şablon', icon: Icons.business),
                                Divider(color: Color(0xFF1E293B), height: 12),
                                _StatRow(label: 'Kataloglanmış Hammadde:', value: '162 Malzeme Kartı', icon: Icons.category),
                                Divider(color: Color(0xFF1E293B), height: 12),
                                _StatRow(label: 'Formülasyon ve Reçete:', value: '662 Reçete (4.666 Kalem)', icon: Icons.science),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            '✓ Firma olmayan normlar "Standart / Genel Şablon" altına alındı.\n'
                            '✓ Mükerrer cari ve hammaddeler birleştirildi.\n'
                            '✓ Tedarikçi isimleri Marka alanına taşındı ve kimyasal kategoriler düzenlendi.',
                            style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, height: 1.4),
                          ),
                        ],
                      ),
              ),
              actions: isLoading
                  ? []
                  : [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('İptal', style: TextStyle(color: Colors.white60)),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.cloud_upload, size: 18),
                        label: const Text('Aktarımı Başlat'),
                        onPressed: () async {
                          setDialogState(() {
                            isLoading = true;
                            statusMsg = '134 Cari, 162 Hammadde ve 662 Reçete aktarılıyor...';
                          });
                          try {
                            final res = await executeImport(overwrite: true);
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: const Color(0xFF10B981),
                                  content: Text('✓ Aktarım başarıyla tamamlandı: ${res['recipes']} Reçete, ${res['materials']} Hammadde, ${res['customers']} Cari yüklendi.'),
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() {
                              isLoading = false;
                              statusMsg = null;
                            });
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: Colors.redAccent,
                                  content: Text('Aktarım sırasında hata: $e'),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ],
            );
          },
        );
      },
    );
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatRow({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF38BDF8)),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
      ],
    );
  }
}
