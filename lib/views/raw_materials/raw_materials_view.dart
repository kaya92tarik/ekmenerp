import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/numpad_modal.dart';
import '../../models/raw_material_model.dart';
import '../../models/customer_model.dart';
import '../../models/audit_log_model.dart';
import '../../services/database_service.dart';
import '../../services/pdf_service.dart';

class RawMaterialsView extends StatefulWidget {
  const RawMaterialsView({super.key});

  @override
  State<RawMaterialsView> createState() => _RawMaterialsViewState();
}

class _RawMaterialsViewState extends State<RawMaterialsView> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _receiptSupplierFilter = 'Tümü';
  DateTimeRange? _receiptDateRange;

  // Stok Arama & Filtreleme
  String _searchQuery = '';
  String _selectedCategory = 'Tümü';
  bool _onlyCriticalStock = false;
  bool _onlyShortageStock = false;

  // Fiyat Masası Arama & Filtreleme
  String _priceDeskSearchQuery = '';
  String _priceDeskSelectedCategory = 'Tümü';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        final isMobile = MediaQuery.of(context).size.width < 900;

        return Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header & Top Action Bar (Responsive)
              if (isMobile)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HAMMADDE VE STOK YÖNETİMİ',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            text: '+ Hammadde',
                            icon: Icons.add_circle_outline,
                            variant: ButtonVariant.primary,
                            onPressed: () => _showAddMaterialDialog(context, db),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: AppButton(
                            text: 'Mal Kabul',
                            icon: Icons.local_shipping,
                            variant: ButtonVariant.warning,
                            onPressed: () => _showGoodsReceiptDialog(context, db),
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'HAMMADDE VE STOK YÖNETİMİ',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Fiyat Masası, Mal Kabul (Kantar / İrsaliye), Sayım ve MRP Takibi',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        AppButton(
                          text: '+ Yeni Hammadde Kartı Ekle',
                          icon: Icons.add_circle_outline,
                          variant: ButtonVariant.primary,
                          onPressed: () => _showAddMaterialDialog(context, db),
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          text: '+ Mal Kabul (Kantar / İrsaliye)',
                          icon: Icons.local_shipping,
                          variant: ButtonVariant.warning,
                          onPressed: () => _showGoodsReceiptDialog(context, db),
                        ),
                      ],
                    ),
                  ],
                ),
              const SizedBox(height: 16),

              // Tab Controller Bar
              SizedBox(
                width: isMobile ? double.infinity : 440,
                child: TabBar(
                  controller: _tabController,
                  indicatorColor: AppColors.primaryBlue,
                  labelColor: AppColors.primaryBlue,
                  unselectedLabelColor: AppColors.textSecondary,
                  tabs: const [
                    Tab(text: 'Stok Listesi & MRP'),
                    Tab(text: 'Fiyat Masası'),
                    Tab(text: 'Mal Kabul Geçmişi'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Tab Views
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildStockListTab(db),
                    _buildPriceDeskTab(db),
                    _buildGoodsReceiptTab(db),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // 1. Stok Listesi ve Dinamik MRP
  Widget _buildStockListTab(DatabaseService db) {
    final query = _searchQuery.trim().toLowerCase();
    final filteredMaterials = db.rawMaterials.where((mat) {
      final matchesSearch = query.isEmpty ||
          mat.name.toLowerCase().contains(query) ||
          mat.materialId.toLowerCase().contains(query) ||
          mat.brand.toLowerCase().contains(query) ||
          mat.category.toLowerCase().contains(query);

      final matchesCat = _selectedCategory == 'Tümü' ||
          mat.category.toLowerCase() == _selectedCategory.toLowerCase();

      final matchesCrit = !_onlyCriticalStock || mat.isCritical;
      final matchesShortage = !_onlyShortageStock || db.getMaterialShortageKg(mat) > 0;

      return matchesSearch && matchesCat && matchesCrit && matchesShortage;
    }).toList();

    final criticalCount = db.rawMaterials.where((m) => m.isCritical).length;
    final shortageCount = db.getMaterialsWithShortage().length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDynamicMrpBanner(db),
        const SizedBox(height: 12),

        // Arama, Filtreleme ve Kategori Yönetimi Çubuğu
        _buildStockFilterBar(db, criticalCount, shortageCount),
        const SizedBox(height: 12),

        Expanded(
          child: DarkCard(
            padding: EdgeInsets.zero,
            child: db.rawMaterials.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.inventory_2_outlined, size: 48, color: AppColors.textMuted),
                        const SizedBox(height: 12),
                        const Text(
                          'Henüz tanımlı hammadde kartı bulunmuyor.',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 12),
                        AppButton(
                          text: '+ Yeni Hammadde Kartı Ekle',
                          icon: Icons.add,
                          onPressed: () => _showAddMaterialDialog(context, db),
                        ),
                      ],
                    ),
                  )
                : filteredMaterials.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.search_off, size: 48, color: AppColors.textMuted),
                            const SizedBox(height: 12),
                            const Text(
                              'Arama kriterlerine uygun hammadde bulunamadı.',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.clear, size: 16),
                              label: const Text('Filtreleri Temizle'),
                              onPressed: () {
                                setState(() {
                                  _searchQuery = '';
                                  _selectedCategory = 'Tümü';
                                  _onlyCriticalStock = false;
                                });
                              },
                            ),
                          ],
                        ),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.vertical,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: const [
                              DataColumn(label: Text('KOD / AD')),
                              DataColumn(label: Text('KATEGORİ')),
                              DataColumn(label: Text('FİZİKİ STOK')),
                              DataColumn(label: Text('REZERVE')),
                              DataColumn(label: Text('NET KULLANILABİLİR')),
                              DataColumn(label: Text('GÜNCEL FİYAT')),
                              DataColumn(label: Text('DURUM')),
                              DataColumn(label: Text('İŞLEM')),
                            ],
                            rows: filteredMaterials.map((mat) {
                              final isCrit = mat.isCritical;
                              return DataRow(
                                cells: [
                                  DataCell(Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(mat.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                      Text('${mat.materialId} • ${mat.brand.isNotEmpty ? mat.brand : "Standart"}',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                    ],
                                  )),
                                  DataCell(Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(mat.category, style: const TextStyle(fontSize: 12)),
                                  )),
                                  DataCell(Text(Formatters.formatKg(mat.stock.physicalKg),
                                      style: const TextStyle(fontWeight: FontWeight.bold))),
                                  DataCell(Text(Formatters.formatKg(mat.stock.reservedKg),
                                      style: const TextStyle(color: AppColors.warningOrange))),
                                  DataCell(Text(
                                    Formatters.formatKg(mat.stock.netAvailableKg),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: mat.stock.netAvailableKg < 0 ? AppColors.dangerRed : AppColors.successGreen,
                                    ),
                                  )),
                                  DataCell(Text(
                                    '${Formatters.formatNumber3(mat.currentMarketPrice)} ${mat.currency}/kg',
                                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.accentCyan),
                                  )),
                                  DataCell(
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: isCrit
                                                ? AppColors.dangerRed.withOpacity(0.15)
                                                : AppColors.successGreen.withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: isCrit ? AppColors.dangerRed : AppColors.successGreen),
                                          ),
                                          child: Text(
                                            isCrit ? 'KRİTİK STOK' : 'YETERLİ',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: isCrit ? AppColors.dangerRed : AppColors.successGreen,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Eşik: ${Formatters.formatKg(mat.criticalStockThresholdKg)}',
                                          style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                        ),
                                        Builder(
                                          builder: (_) {
                                            final shortageKg = db.getMaterialShortageKg(mat);
                                            if (shortageKg <= 0) return const SizedBox.shrink();
                                            return InkWell(
                                              onTap: () => _showMaterialShortageDetailsDialog(context, mat, db),
                                              borderRadius: BorderRadius.circular(4),
                                              child: Container(
                                                margin: const EdgeInsets.only(top: 4),
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: AppColors.warningOrange.withOpacity(0.18),
                                                  borderRadius: BorderRadius.circular(4),
                                                  border: Border.all(color: AppColors.warningOrange),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.assignment_late_outlined, size: 11, color: AppColors.warningOrange),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      'Açık: ${Formatters.formatKg(shortageKg)}',
                                                      style: const TextStyle(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                        color: AppColors.warningOrange,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.edit, size: 18, color: AppColors.primaryBlue),
                                          tooltip: 'Hammadde Kartını Düzenle',
                                          onPressed: () => _showEditMaterialDialog(context, mat, db),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.tune, size: 18, color: AppColors.accentCyan),
                                          tooltip: 'Hızlı Stok Düzeltme',
                                          onPressed: () => _showCorrectionDialog(mat, db),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                          tooltip: 'Hammaddeyi Sil',
                                          onPressed: () => _showDeleteMaterialConfirmDialog(context, mat, db),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
          ),
        ),
      ],
    );
  }

  // Stok Listesi Arama, Filtreleme ve Kategori Yönetimi Çubuğu
  Widget _buildStockFilterBar(DatabaseService db, int criticalCount, int shortageCount) {
    final isMobile = MediaQuery.of(context).size.width < 900;
    final allCategories = {'Tümü', ...db.rawMaterialCategories, ...db.rawMaterials.map((m) => m.category).where((c) => c.isNotEmpty)};

    return DarkCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          // Arama Kutusu
          SizedBox(
            width: isMobile ? double.infinity : 280,
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Hammadde adı, kod, menşei ara...',
                prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.accentCyan),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () => setState(() => _searchQuery = ''),
                      )
                    : null,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),

          // Kategori Dropdown Seçimi
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: allCategories.contains(_selectedCategory) ? _selectedCategory : 'Tümü',
                dropdownColor: AppColors.surfaceElevated,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                items: allCategories.map((cat) {
                  return DropdownMenuItem(
                    value: cat,
                    child: Text(cat == 'Tümü' ? 'Kategori: Tümü' : cat),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCategory = val);
                },
              ),
            ),
          ),

          // Sipariş Açığı (MRP) Filtresi
          FilterChip(
            selected: _onlyShortageStock,
            selectedColor: AppColors.warningOrange.withOpacity(0.2),
            checkmarkColor: AppColors.warningOrange,
            backgroundColor: AppColors.surfaceElevated,
            side: BorderSide(
              color: _onlyShortageStock ? AppColors.warningOrange : AppColors.border,
            ),
            label: Text(
              '📋 Sipariş Açığı Olanlar ($shortageCount)',
              style: TextStyle(
                fontSize: 12,
                color: _onlyShortageStock ? AppColors.warningOrange : AppColors.textSecondary,
                fontWeight: _onlyShortageStock ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            onSelected: (val) => setState(() => _onlyShortageStock = val),
          ),

          // Statik Kritik Stok Filtresi
          FilterChip(
            selected: _onlyCriticalStock,
            selectedColor: AppColors.dangerRed.withOpacity(0.2),
            checkmarkColor: AppColors.dangerRed,
            backgroundColor: AppColors.surfaceElevated,
            side: BorderSide(
              color: _onlyCriticalStock ? AppColors.dangerRed : AppColors.border,
            ),
            label: Text(
              '⚠️ Eşik Altı ($criticalCount)',
              style: TextStyle(
                fontSize: 12,
                color: _onlyCriticalStock ? AppColors.dangerRed : AppColors.textSecondary,
                fontWeight: _onlyCriticalStock ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            onSelected: (val) => setState(() => _onlyCriticalStock = val),
          ),

          // Kategori Yönetimi Butonu
          AppButton(
            text: 'Kategorileri Yönet',
            icon: Icons.category,
            variant: ButtonVariant.secondary,
            height: 38,
            fontSize: 12,
            onPressed: () => _showManageCategoriesDialog(context, db),
          ),
        ],
      ),
    );
  }

  // Hammadde Kategorileri Yönetimi Dialogu
  void _showManageCategoriesDialog(BuildContext context, DatabaseService db) {
    final addCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final cats = db.rawMaterialCategories;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Row(
              children: [
                Icon(Icons.category, color: AppColors.accentCyan),
                SizedBox(width: 8),
                Text('Hammadde Kategorileri Yönetimi'),
              ],
            ),
            content: SizedBox(
              width: 480,
              height: 440,
              child: Column(
                children: [
                  // Yeni Kategori Ekleme Satırı
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: addCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Yeni Kategori Adı Yazınız...',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppButton(
                        text: 'Ekle',
                        icon: Icons.add,
                        height: 38,
                        onPressed: () {
                          final text = addCtrl.text.trim();
                          if (text.isNotEmpty) {
                            db.addRawMaterialCategory(text);
                            addCtrl.clear();
                            setDialogState(() {});
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Mevcut Kategoriler (${cats.length})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: ListView.separated(
                      itemCount: cats.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, idx) {
                        final cat = cats[idx];
                        final usageCount = db.rawMaterials.where((m) => m.category == cat).length;

                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          leading: const Icon(Icons.label_outline, size: 18, color: AppColors.accentCyan),
                          title: Text(cat, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          subtitle: Text('$usageCount hammadde kartında tanımlı', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit, size: 16, color: AppColors.primaryBlue),
                                tooltip: 'Kategoriyi Yeniden Adlandır',
                                onPressed: () {
                                  final editCtrl = TextEditingController(text: cat);
                                  showDialog(
                                    context: context,
                                    builder: (editCtx) => AlertDialog(
                                      backgroundColor: AppColors.surface,
                                      title: const Text('Kategoriyi Düzenle'),
                                      content: TextField(
                                        controller: editCtrl,
                                        decoration: const InputDecoration(labelText: 'Kategori Adı'),
                                      ),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(editCtx), child: const Text('İptal')),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
                                          onPressed: () {
                                            final updated = editCtrl.text.trim();
                                            if (updated.isNotEmpty && updated != cat) {
                                              db.updateRawMaterialCategory(cat, updated);
                                              Navigator.pop(editCtx);
                                              setDialogState(() {});
                                            }
                                          },
                                          child: const Text('Güncelle', style: TextStyle(color: Colors.white)),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.dangerRed),
                                tooltip: 'Kategoriyi Sil',
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (delCtx) => AlertDialog(
                                      backgroundColor: AppColors.surface,
                                      title: const Text('Kategoriyi Sil'),
                                      content: Text('"$cat" kategorisini silmek istediğinize emin misiniz?\n(Bu kategorideki hammaddeler silinmez)'),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(delCtx), child: const Text('İptal')),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
                                          onPressed: () {
                                            db.deleteRawMaterialCategory(cat);
                                            Navigator.pop(delCtx);
                                            setDialogState(() {});
                                          },
                                          child: const Text('Sil', style: TextStyle(color: Colors.white)),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat')),
            ],
          );
        },
      ),
    );
  }

  // Dinamik MRP Açık Bildirimi (Hiçbir sabit/mock metin içermez)
  Widget _buildDynamicMrpBanner(DatabaseService db) {
    if (db.rawMaterials.isEmpty) return const SizedBox.shrink();

    // Siparişlerdeki reçeteler üzerinden ihtiyaç duyulan hammadde hesaplanır
    final Map<String, double> requiredAmounts = {};
    for (final order in db.orders) {
      if (order.status != 'COMPLETED' && order.status != 'CANCELLED') {
        final remainingKg = order.remainingProductionKg;
        final recipe = db.recipes.where((r) => r.recipeId == order.recipeId).firstOrNull;
        if (recipe != null && recipe.totalBatchKg > 0) {
          final factor = remainingKg / recipe.totalBatchKg;
          for (final item in recipe.items) {
            requiredAmounts[item.materialId] = (requiredAmounts[item.materialId] ?? 0.0) + (item.amountKg * factor);
          }
        }
      }
    }

    final deficits = <String>[];
    requiredAmounts.forEach((matId, req) {
      final mat = db.rawMaterials.where((m) => m.materialId == matId).firstOrNull;
      if (mat != null && mat.stock.physicalKg < req) {
        final defKg = req - mat.stock.physicalKg;
        deficits.add('${mat.name}: ${Formatters.formatKg(defKg)} eksik');
      }
    });

    if (deficits.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF2E1A1A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.dangerRed, width: 1.2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: AppColors.dangerRed, size: 28),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'MRP ALARMI: Üretim emirleri için hammadde açığı tespit edildi!',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.dangerRed),
                  ),
                  Text(
                    deficits.join(' • '),
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ],
          ),
          AppButton(
            text: 'Mal Kabul Aç',
            icon: Icons.add_shopping_cart,
            variant: ButtonVariant.warning,
            height: 36,
            onPressed: () => _showGoodsReceiptDialog(context, db),
          ),
        ],
      ),
    );
  }

  // 2. Fiyat Masası (Arama ve Kategori Filtreli)
  Widget _buildPriceDeskTab(DatabaseService db) {
    final isMobile = MediaQuery.of(context).size.width < 900;
    final allCategories = {'Tümü', ...db.rawMaterialCategories, ...db.rawMaterials.map((m) => m.category).where((c) => c.isNotEmpty)};

    final filteredPriceMaterials = db.rawMaterials.where((mat) {
      final q = _priceDeskSearchQuery.toLowerCase().trim();
      final matchesSearch = q.isEmpty ||
          mat.name.toLowerCase().contains(q) ||
          mat.materialId.toLowerCase().contains(q) ||
          mat.brand.toLowerCase().contains(q) ||
          mat.category.toLowerCase().contains(q);
      final matchesCat = _priceDeskSelectedCategory == 'Tümü' || mat.category == _priceDeskSelectedCategory;
      return matchesSearch && matchesCat;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Üst Başlık & Parite Bilgisi
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'GÜNCEL PİYASA ALIŞ FİYATLARI (Tüm reçete maliyetlerini anında etkiler)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primaryBlue.withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'USD/TL: ${db.usdTrySell.toStringAsFixed(2)} ₺ • Otomatik Parite Aktif',
                style: const TextStyle(fontSize: 11, color: AppColors.accentCyan, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Arama ve Kategorizasyon Filtre Çubuğu
        DarkCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              // Arama Alanı
              SizedBox(
                width: isMobile ? double.infinity : 300,
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Fiyat masasında ara (Ad, kod, menşei)...',
                    prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.accentCyan),
                    suffixIcon: _priceDeskSearchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () => setState(() => _priceDeskSearchQuery = ''),
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  onChanged: (val) => setState(() => _priceDeskSearchQuery = val),
                ),
              ),

              // Kategori Dropdown Seçimi
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: allCategories.contains(_priceDeskSelectedCategory) ? _priceDeskSelectedCategory : 'Tümü',
                    dropdownColor: AppColors.surfaceElevated,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    items: allCategories.map((cat) {
                      return DropdownMenuItem(
                        value: cat,
                        child: Text(cat == 'Tümü' ? 'Kategori: Tümü' : cat),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _priceDeskSelectedCategory = val);
                    },
                  ),
                ),
              ),

              // Sonuç Sayacı
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${filteredPriceMaterials.length} / ${db.rawMaterials.length} Hammadde',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        Expanded(
          child: DarkCard(
            padding: EdgeInsets.zero,
            child: db.rawMaterials.isEmpty
                ? const Center(child: Text('Kayıtlı hammadde bulunamadı.', style: TextStyle(color: AppColors.textMuted)))
                : filteredPriceMaterials.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.search_off, size: 44, color: AppColors.textMuted),
                            const SizedBox(height: 8),
                            const Text('Filtre kriterlerine uygun hammadde bulunamadı.', style: TextStyle(color: AppColors.textMuted)),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.clear, size: 14),
                              label: const Text('Filtreleri Temizle'),
                              onPressed: () => setState(() {
                                _priceDeskSearchQuery = '';
                                _priceDeskSelectedCategory = 'Tümü';
                              }),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: filteredPriceMaterials.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final mat = filteredPriceMaterials[i];
                          final tryPrice = mat.currency == 'USD'
                              ? mat.currentMarketPrice * db.usdTrySell
                              : (mat.currency == 'EUR' ? mat.currentMarketPrice * db.eurTrySell : mat.currentMarketPrice);

                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              mat.name,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (mat.category.isNotEmpty) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppColors.surfaceElevated,
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: AppColors.border),
                                              ),
                                              child: Text(
                                                mat.category,
                                                style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${mat.materialId} • ${mat.brand.isNotEmpty ? mat.brand : "Standart Menşei"}',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!isMobile)
                                  Expanded(
                                    flex: 2,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('Son Alış Faturası', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                        Text(
                                          '${Formatters.formatNumber3(mat.lastPurchasePrice)} ${mat.currency}/kg',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                        ),
                                      ],
                                    ),
                                  ),
                                Expanded(
                                  flex: 3,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF0F172A),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: AppColors.primaryBlue),
                                            ),
                                            child: Text(
                                              '${Formatters.formatNumber3(mat.currentMarketPrice)} ${mat.currency}/kg',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.accentCyan,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                          if (mat.currency != 'TRY')
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2, right: 2),
                                              child: Text(
                                                '≈ ₺${tryPrice.toStringAsFixed(2)}/kg',
                                                style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(Icons.edit, size: 18, color: AppColors.accentCyan),
                                        tooltip: 'Piyasa Fiyatını Güncelle',
                                        onPressed: () => _showPriceEditModal(mat, db),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ),
      ],
    );
  }

  // 3. Mal Kabul & Kantar Geçmişi
  Widget _buildGoodsReceiptTab(DatabaseService db) {
    final allReceiptLogs = db.auditLogs.where((l) => l.actionType == 'GOODS_RECEIPT').toList();

    // Tedarikçi Listesi Çıkar
    final suppliers = <String>{'Tümü'};
    for (final l in allReceiptLogs) {
      final s = l.payload['supplier_name'] as String?;
      if (s != null && s.trim().isNotEmpty) {
        suppliers.add(s.trim());
      }
    }

    // Filtreleme
    final receiptLogs = allReceiptLogs.where((l) {
      final p = l.payload;
      final sup = (p['supplier_name'] as String?)?.trim() ?? '';
      final matchesSupplier = _receiptSupplierFilter == 'Tümü' || sup == _receiptSupplierFilter;
      final matchesDate = _receiptDateRange == null ||
          (!l.timestamp.isBefore(_receiptDateRange!.start) &&
              !l.timestamp.isAfter(_receiptDateRange!.end.add(const Duration(days: 1))));
      return matchesSupplier && matchesDate;
    }).toList();

    return DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('KANTAR VE MAL KABUL HAREKETLERİ',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  Text('İrsaliyeli ve kantar onaylı fabrika hammadde girişleri',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
              Row(
                children: [
                  AppButton(
                    text: 'PDF Rapor Al',
                    icon: Icons.picture_as_pdf,
                    variant: ButtonVariant.secondary,
                    onPressed: () {
                      PdfService.showPdfPreview(
                        'Mal_Kabul_Raporu',
                        () => PdfService.generateGoodsReceiptHistoryPdf(
                          logs: receiptLogs,
                          materials: db.rawMaterials,
                          supplierFilter: _receiptSupplierFilter,
                          dateRange: _receiptDateRange,
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    text: '+ Yeni Mal Kabul Ekle',
                    icon: Icons.add_circle,
                    variant: ButtonVariant.warning,
                    onPressed: () => _showGoodsReceiptDialog(context, db),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Filtreler Çubuğu
          Row(
            children: [
              // Tedarikçi Filtresi
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: suppliers.contains(_receiptSupplierFilter) ? _receiptSupplierFilter : 'Tümü',
                      isExpanded: true,
                      dropdownColor: AppColors.surface,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      items: suppliers
                          .map((s) => DropdownMenuItem(value: s, child: Text('Tedarikçi: $s')))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _receiptSupplierFilter = val);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Tarih Filtresi
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.background,
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.border),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                icon: const Icon(Icons.date_range, size: 16, color: AppColors.accentCyan),
                label: Text(
                  _receiptDateRange == null
                      ? 'Tarih Aralığı Seç'
                      : '${Formatters.formatDate(_receiptDateRange!.start)} - ${Formatters.formatDate(_receiptDateRange!.end)}',
                  style: const TextStyle(fontSize: 12),
                ),
                onPressed: () async {
                  final picked = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2023),
                    lastDate: DateTime(2030),
                    initialDateRange: _receiptDateRange,
                  );
                  if (picked != null) {
                    setState(() => _receiptDateRange = picked);
                  }
                },
              ),
              if (_receiptDateRange != null || _receiptSupplierFilter != 'Tümü') ...[
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.clear, size: 18, color: AppColors.textMuted),
                  tooltip: 'Filtreleri Temizle',
                  onPressed: () {
                    setState(() {
                      _receiptDateRange = null;
                      _receiptSupplierFilter = 'Tümü';
                    });
                  },
                ),
              ],
            ],
          ),
          const Divider(height: 24),
          Expanded(
            child: receiptLogs.isEmpty
                ? const Center(
                    child: Text('Filtre kriterlerine uygun mal kabul / kantar kaydı bulunmuyor.',
                        style: TextStyle(color: AppColors.textMuted)),
                  )
                : ListView.separated(
                    itemCount: receiptLogs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (ctx, i) {
                      final log = receiptLogs[i];
                      final p = log.payload;
                      final matId = p['material_id'] as String? ?? '';
                      final mat = db.rawMaterials.where((m) => m.materialId == matId).firstOrNull;
                      final matName = p['material_name'] as String? ?? mat?.name ?? 'Bilinmeyen Hammadde';
                      final supplier = p['supplier_name'] as String? ?? '-';
                      final invoiceNo = p['invoice_no'] as String? ?? '';
                      final plate = p['plate_number'] as String? ?? '';
                      final netKg = (p['net_kg'] as num?)?.toDouble() ?? 0.0;
                      final unitPrice = (p['unit_price'] as num?)?.toDouble() ?? 0.0;
                      final currency = p['currency'] as String? ?? 'USD';

                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131D2E),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: AppColors.successGreen,
                              radius: 14,
                              child: Icon(Icons.check, color: Colors.white, size: 14),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        matName,
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                      ),
                                      if (matId.isNotEmpty) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.background,
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: AppColors.border),
                                          ),
                                          child: Text(matId, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                        ),
                                      ],
                                      const Spacer(),
                                      Text(
                                        Formatters.formatKg(netKg),
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.successGreen),
                                      ),
                                      if (unitPrice > 0) ...[
                                        const SizedBox(width: 8),
                                        Text(
                                          '(${Formatters.formatCurrency(unitPrice, symbol: currency)} / kg)',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Tedarikçi: $supplier • Fiş/İrsaliye: ${invoiceNo.isEmpty ? "-" : invoiceNo} • Plaka: ${plate.isEmpty ? "-" : plate}',
                                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Kayıt: ${Formatters.formatDateTime(log.timestamp)} • İşlem Yapan: ${log.userName}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit, size: 18, color: AppColors.accentCyan),
                              tooltip: 'Mal Kabulü Düzenle',
                              onPressed: () => _showEditGoodsReceiptDialog(context, db, log),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                              tooltip: 'Mal Kabulü Sil (Stok ve Cariyi Geri Al)',
                              onPressed: () => _showDeleteGoodsReceiptConfirmDialog(context, db, log),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // Mal Kabul Silme Onay Dialogu
  void _showDeleteGoodsReceiptConfirmDialog(BuildContext context, DatabaseService db, AuditLogModel log) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.dangerRed),
            SizedBox(width: 8),
            Text('Mal Kabulü Sil & Geri Al'),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${log.reason} kaydını silmek istediğinize emin misiniz?'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.dangerRed.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.dangerRed),
                ),
                child: const Text(
                  '⚠️ Dikkat: Bu işlem yapıldığında depoya giren hammadde miktarı stoktan eksiltilecek ve tedarikçinin cari hesabına işlenen alacak kaydı iptal edilecektir.',
                  style: TextStyle(fontSize: 12, color: AppColors.dangerRed),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () {
              Navigator.pop(ctx);
              db.deleteGoodsReceipt(log.logId);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(backgroundColor: AppColors.dangerRed, content: Text('Mal kabul silindi, stok ve cari hareket geri alındı.')),
              );
            },
            child: const Text('Evet, Sil ve Geri Al', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Mal Kabul Düzenleme Dialogu
  void _showEditGoodsReceiptDialog(BuildContext context, DatabaseService db, AuditLogModel log) {
    final p = log.payload;
    final netKgCtrl = TextEditingController(text: (p['net_kg'] ?? 0.0).toString());
    final priceCtrl = TextEditingController(text: (p['unit_price'] ?? 0.0).toString());
    final invoiceCtrl = TextEditingController(text: p['invoice_no'] ?? '');
    final plateCtrl = TextEditingController(text: p['plate_number'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.edit, color: AppColors.accentCyan),
            SizedBox(width: 8),
            Text('Mal Kabul Kaydını Düzenle'),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: netKgCtrl,
                decoration: const InputDecoration(labelText: 'Yeni Net Tartım (KG) *'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceCtrl,
                decoration: const InputDecoration(labelText: 'Yeni Birim Fiyat *'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: invoiceCtrl,
                decoration: const InputDecoration(labelText: 'İrsaliye / Fatura No *'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: plateCtrl,
                decoration: const InputDecoration(labelText: 'Araç Plakası *'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              final newKg = Formatters.parseDouble(netKgCtrl.text.trim());
              final newPrice = Formatters.parseDouble(priceCtrl.text.trim());
              if (newKg > 0 && newPrice > 0) {
                db.updateGoodsReceipt(
                  logId: log.logId,
                  newNetKg: newKg,
                  newUnitPrice: newPrice,
                  newInvoiceNo: invoiceCtrl.text.trim(),
                  newPlateNumber: plateCtrl.text.trim(),
                );
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Mal kabul kaydı güncellendi, stok ve cari bakiye eşitlendi.')),
                );
              }
            },
            child: const Text('Kaydet ve Eşitle', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showPriceEditModal(RawMaterialModel mat, DatabaseService db) async {
    final val = await NumpadModal.show(
      context,
      title: '${mat.name} Fiyat Güncelle',
      subtitle: 'Yeni birim piyasa fiyatını giriniz (${mat.currency}/kg)',
      unit: mat.currency,
      initialValue: mat.currentMarketPrice,
    );
    if (val != null) {
      db.updateRawMaterialPrice(mat.materialId, val);
    }
  }

  void _showCorrectionDialog(RawMaterialModel mat, DatabaseService db) async {
    final val = await NumpadModal.show(
      context,
      title: '${mat.name} Stok Düzeltme',
      subtitle: 'Mevcut: ${mat.stock.physicalKg} kg. Yeni fiziki stok:',
      initialValue: mat.stock.physicalKg,
    );
    if (val != null) {
      db.updateRawMaterialStock(
        materialId: mat.materialId,
        newPhysicalKg: val,
        reason: 'Manuel stok sayım düzeltmesi',
        userName: 'Yönetici',
      );
    }
  }

  // Yeni Hammadde Kartı Ekleme Dialogu
  // Yeni Hammadde Kartı Ekleme Dialogu
  void _showAddMaterialDialog(BuildContext context, DatabaseService db) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final idCtrl = TextEditingController(text: 'RAW-${(db.rawMaterials.length + 1).toString().padLeft(3, "0")}');
    final priceCtrl = TextEditingController(text: '1.20');
    final stockCtrl = TextEditingController(text: '5000');
    final criticalStockCtrl = TextEditingController(text: '1000');
    final densityCtrl = TextEditingController(text: '1.40');
    final brandCtrl = TextEditingController(text: 'Standart Tedarik');
    final availableCategories = db.rawMaterialCategories.isNotEmpty
        ? db.rawMaterialCategories
        : ['PVC Reçine', 'Plastifiyan (DOTP/DOP)', 'Isı Stabilizatörü', 'Mineral Dolgu / Kalsit', 'Boya & Masterbatch', 'Kaydırıcı / Lubrikant', 'Katkı / Yardımcı Malzemeler'];
    String selectedCategory = availableCategories.first;
    String selectedCurrency = 'USD';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Row(
            children: [
              Icon(Icons.inventory_2, color: AppColors.primaryBlue),
              SizedBox(width: 8),
              Text('Yeni Hammadde Kartı Tanımla'),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: idCtrl,
                            decoration: const InputDecoration(labelText: 'Hammadde Kodu *'),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: nameCtrl,
                            decoration: const InputDecoration(labelText: 'Hammadde Adı *'),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: availableCategories.contains(selectedCategory) ? selectedCategory : availableCategories.first,
                            decoration: const InputDecoration(labelText: 'Kategori'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: availableCategories.map((cat) {
                              return DropdownMenuItem(value: cat, child: Text(cat));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setDialogState(() => selectedCategory = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: brandCtrl,
                            decoration: const InputDecoration(labelText: 'Marka / Menşei'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: priceCtrl,
                            decoration: const InputDecoration(labelText: 'Birim Piyasa Fiyatı *'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: selectedCurrency,
                            decoration: const InputDecoration(labelText: 'Para Birimi'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: const [
                              DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                              DropdownMenuItem(value: 'EUR', child: Text('EUR (€)')),
                              DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)')),
                            ],
                            onChanged: (val) {
                              if (val != null) setDialogState(() => selectedCurrency = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: densityCtrl,
                            decoration: const InputDecoration(labelText: 'Yoğunluk (g/cm³)'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: criticalStockCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Kritik Stok Eşiği (kg) *',
                              helperText: 'Altına inince sistem uyarı verir',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: stockCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Başlangıç Stoğu (kg)',
                              helperText: 'Mevcut fiziki depo miktarı',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
              onPressed: () {
                if (formKey.currentState?.validate() == true) {
                  final parsedPrice = double.tryParse(priceCtrl.text.replaceAll(',', '.')) ?? 1.0;
                  final parsedCrit = double.tryParse(criticalStockCtrl.text.replaceAll(',', '.')) ?? 1000.0;
                  final parsedStock = double.tryParse(stockCtrl.text.replaceAll(',', '.')) ?? 0.0;
                  final parsedDensity = double.tryParse(densityCtrl.text.replaceAll(',', '.')) ?? 1.40;

                  final newMat = RawMaterialModel(
                    materialId: idCtrl.text.trim(),
                    name: nameCtrl.text.trim(),
                    category: selectedCategory,
                    brand: brandCtrl.text.trim(),
                    density: parsedDensity,
                    currency: selectedCurrency,
                    currentMarketPrice: parsedPrice,
                    lastPurchasePrice: parsedPrice,
                    criticalStockThresholdKg: parsedCrit,
                    stock: RawMaterialStock(
                      physicalKg: parsedStock,
                    ),
                    lastUpdated: DateTime.now(),
                  );
                  db.addRawMaterial(newMat);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.successGreen,
                      content: Text('${newMat.name} hammadde kartı oluşturuldu.'),
                    ),
                  );
                }
              },
              child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // Hammadde Kartını Düzenleme Dialogu
  void _showEditMaterialDialog(BuildContext context, RawMaterialModel mat, DatabaseService db) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: mat.name);
    final idCtrl = TextEditingController(text: mat.materialId);
    final priceCtrl = TextEditingController(text: mat.currentMarketPrice.toString());
    final criticalStockCtrl = TextEditingController(text: mat.criticalStockThresholdKg.toString());
    final stockCtrl = TextEditingController(text: mat.stock.physicalKg.toString());
    final densityCtrl = TextEditingController(text: mat.density.toString());
    final brandCtrl = TextEditingController(text: mat.brand);
    final availableCategories = {
      ...db.rawMaterialCategories,
      if (mat.category.isNotEmpty) mat.category,
    }.toList();
    String selectedCategory = availableCategories.contains(mat.category) ? mat.category : (availableCategories.isNotEmpty ? availableCategories.first : 'Katkı / Yardımcı Malzemeler');
    String selectedCurrency = mat.currency;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Row(
            children: [
              const Icon(Icons.edit, color: AppColors.primaryBlue),
              const SizedBox(width: 8),
              Expanded(child: Text('Hammadde Kartını Düzenle (${mat.materialId})')),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: idCtrl,
                            enabled: false,
                            decoration: const InputDecoration(labelText: 'Hammadde Kodu (Sabit)'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: nameCtrl,
                            decoration: const InputDecoration(labelText: 'Hammadde Adı *'),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: availableCategories.contains(selectedCategory) ? selectedCategory : availableCategories.first,
                            decoration: const InputDecoration(labelText: 'Kategori'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: availableCategories.map((cat) {
                              return DropdownMenuItem(value: cat, child: Text(cat));
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setDialogState(() => selectedCategory = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: brandCtrl,
                            decoration: const InputDecoration(labelText: 'Marka / Menşei'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: priceCtrl,
                            decoration: const InputDecoration(labelText: 'Birim Piyasa Fiyatı *'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: selectedCurrency,
                            decoration: const InputDecoration(labelText: 'Para Birimi'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: const [
                              DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                              DropdownMenuItem(value: 'EUR', child: Text('EUR (€)')),
                              DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)')),
                            ],
                            onChanged: (val) {
                              if (val != null) setDialogState(() => selectedCurrency = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: densityCtrl,
                            decoration: const InputDecoration(labelText: 'Yoğunluk (g/cm³)'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: criticalStockCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Kritik Stok Eşiği (kg) *',
                              helperText: 'Stok bu değerin altına inince uyarı verir',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: stockCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Fiziki Stok (kg)',
                              helperText: 'Mevcut depo miktarı',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('İptal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
              onPressed: () {
                if (formKey.currentState?.validate() == true) {
                  final parsedPrice = double.tryParse(priceCtrl.text.replaceAll(',', '.')) ?? mat.currentMarketPrice;
                  final parsedCrit = double.tryParse(criticalStockCtrl.text.replaceAll(',', '.')) ?? mat.criticalStockThresholdKg;
                  final parsedStock = double.tryParse(stockCtrl.text.replaceAll(',', '.')) ?? mat.stock.physicalKg;
                  final parsedDensity = double.tryParse(densityCtrl.text.replaceAll(',', '.')) ?? mat.density;

                  final updated = mat.copyWith(
                    name: nameCtrl.text.trim(),
                    category: selectedCategory,
                    brand: brandCtrl.text.trim(),
                    density: parsedDensity,
                    currency: selectedCurrency,
                    currentMarketPrice: parsedPrice,
                    criticalStockThresholdKg: parsedCrit,
                    stock: mat.stock.copyWith(physicalKg: parsedStock),
                    lastUpdated: DateTime.now(),
                  );

                  db.updateRawMaterial(updated);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.successGreen,
                      content: Text('${updated.name} hammadde kartı başarıyla güncellendi.'),
                    ),
                  );
                }
              },
              child: const Text('Değişiklikleri Kaydet', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // Hammadde Kartını Silme veya Başka Hammaddeyle Birleştirme Dialogu
  void _showDeleteMaterialConfirmDialog(BuildContext context, RawMaterialModel mat, DatabaseService db) {
    final usedInRecipes = db.recipes.where((r) => r.items.any((i) => i.materialId == mat.materialId || i.name.toLowerCase() == mat.name.toLowerCase())).toList();
    final hasStock = mat.stock.physicalKg > 0;
    final otherMaterials = db.rawMaterials.where((m) => m.materialId != mat.materialId).toList();
    String? selectedTargetMaterialId = otherMaterials.isNotEmpty ? otherMaterials.first.materialId : null;
    bool isProcessing = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isMobile = MediaQuery.of(context).size.width < 700;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: Row(
              children: [
                Icon(
                  usedInRecipes.isNotEmpty ? Icons.merge_type : Icons.warning_amber_rounded,
                  color: usedInRecipes.isNotEmpty ? AppColors.warningOrange : AppColors.dangerRed,
                ),
                const SizedBox(width: 8),
                Text(usedInRecipes.isNotEmpty ? 'Hammaddeyi Sil veya Birleştir' : 'Hammadde Kartını Sil'),
              ],
            ),
            content: SizedBox(
              width: isMobile ? double.infinity : 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${mat.name} (${mat.materialId})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    if (hasStock)
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: AppColors.warningOrange.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.warningOrange),
                        ),
                        child: Text(
                          '⚠️ Dikkat: Bu hammaddenin sistemde ${Formatters.formatKg(mat.stock.physicalKg)} fiziki stoğu bulunmaktadır.',
                          style: const TextStyle(color: AppColors.warningOrange, fontSize: 12),
                        ),
                      ),

                    if (usedInRecipes.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.dangerRed.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.dangerRed),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '⚠️ Bu hammadde ${usedInRecipes.length} reçetede kullanılmaktadır!',
                              style: const TextStyle(color: AppColors.dangerRed, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'İlgili reçeteler: ${usedInRecipes.take(3).map((r) => r.name).join(", ")}${usedInRecipes.length > 3 ? " ve ${usedInRecipes.length - 3} reçete daha" : ""}',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Akıllı Değiştirme ve Birleştirme Seçeneği
                      if (otherMaterials.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.accentCyan.withOpacity(0.4)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(Icons.auto_fix_high, size: 16, color: AppColors.accentCyan),
                                  SizedBox(width: 6),
                                  Text(
                                    'Önerilen: Başka Bir Hammadde ile Birleştir & Reçeteleri Güncelle',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.accentCyan),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Excel aktarımında mükerrer veya farklı yazılmış bir hammadde oluşturulduysa, bu kartı silerken tüm reçetelerdeki yerini doğru hammaddeyle otomatik değiştirebilirsiniz.',
                                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                value: selectedTargetMaterialId,
                                decoration: const InputDecoration(
                                  labelText: 'Hedef (Doğru) Hammaddeyi Seçin',
                                  isDense: true,
                                ),
                                dropdownColor: AppColors.surfaceElevated,
                                items: otherMaterials.map((m) {
                                  return DropdownMenuItem(
                                    value: m.materialId,
                                    child: Text(
                                      '${m.name} (${m.materialId}) - ${m.category}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  setDialogState(() {
                                    selectedTargetMaterialId = val;
                                  });
                                },
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  icon: isProcessing
                                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                      : const Icon(Icons.merge_type, size: 16),
                                  label: Text(isProcessing ? 'Birleştiriliyor...' : 'Birleştir ve Reçeteleri Güncelle'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryBlue,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: isProcessing || selectedTargetMaterialId == null
                                      ? null
                                      : () async {
                                          setDialogState(() => isProcessing = true);
                                          final target = otherMaterials.firstWhere((m) => m.materialId == selectedTargetMaterialId);
                                          final updatedCount = await db.replaceAndCascadeRawMaterial(
                                            oldMaterialId: mat.materialId,
                                            newMaterialId: target.materialId,
                                            newMaterialName: target.name,
                                          );
                                          if (ctx.mounted) Navigator.pop(ctx);
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                backgroundColor: AppColors.successGreen,
                                                content: Text(
                                                  '${mat.name} başarıyla ${target.name} ile birleştirildi. $updatedCount reçetedeki bileşenler güncellendi ve eski kart silindi.',
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                    ],

                    const Text(
                      'Bu kart silindiğinde sistemden ve Firestore bulut veritabanından kalıcı olarak kaldırılacaktır.',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isProcessing ? null : () => Navigator.pop(ctx),
                child: const Text('İptal'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
                onPressed: isProcessing
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        db.deleteRawMaterial(mat.materialId);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.dangerRed,
                            content: Text('${mat.name} (${mat.materialId}) hammadde kartı silindi.'),
                          ),
                        );
                      },
                child: Text(
                  usedInRecipes.isNotEmpty ? 'Reçeteleri Güncellemeden Doğrudan Sil' : 'Evet, Sil',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Sipariş İhtiyacından Doğan Kritik Stok (MRP) Detay Dialogu
  void _showMaterialShortageDetailsDialog(BuildContext context, RawMaterialModel mat, DatabaseService db) {
    final details = db.getMaterialShortageDetails(mat.materialId);
    final shortageKg = db.getMaterialShortageKg(mat);
    final totalReqKg = details.fold<double>(0.0, (sum, d) => sum + (d['required_mat_kg'] as double? ?? 0.0));
    final isMobile = MediaQuery.of(context).size.width < 750;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Row(
          children: [
            const Icon(Icons.assignment_late_outlined, color: AppColors.warningOrange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Sipariş Karşılama Analizi (MRP): ${mat.name}',
                style: const TextStyle(fontSize: 16),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: isMobile ? double.infinity : 680,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Özet Bilgi Kartları
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Net Kullanılabilir Stok', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          Text(Formatters.formatKg(mat.stock.netAvailableKg),
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: mat.stock.netAvailableKg < 0 ? AppColors.dangerRed : AppColors.successGreen)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Aktif Sipariş Toplam İhtiyacı', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          Text(Formatters.formatKg(totalReqKg),
                              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.warningOrange.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.warningOrange),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Net Karşılama Açığı', style: TextStyle(fontSize: 10, color: AppColors.warningOrange)),
                          Text(
                            Formatters.formatKg(shortageKg),
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.warningOrange),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Bu hammaddeyi bekleyen aktif siparişler ve reçeteler:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),

                if (details.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: Text('Şu an bu hammadde için bekleyen aktif sipariş bulunmamaktadır.',
                          style: TextStyle(color: AppColors.textMuted)),
                    ),
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: details.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, idx) {
                        final d = details[idx];
                        return ListTile(
                          dense: true,
                          title: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${d['order_id']} • ${d['customer_name']}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              Text(
                                'Gereken: ${Formatters.formatKg(d['required_mat_kg'] ?? 0.0)}',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.warningOrange, fontSize: 12),
                              ),
                            ],
                          ),
                          subtitle: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Reçete: ${d['recipe_name']} (Kalan: ${Formatters.formatKg(d['remaining_order_kg'] ?? 0.0)})',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              Text('Termin: ${d['due_date'] != null ? Formatters.formatDate(d['due_date']) : "-"}',
                                  style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Kapat'),
          ),
          AppButton(
            text: 'Mal Kabul / Sipariş Girişi Yap',
            icon: Icons.add_shopping_cart,
            variant: ButtonVariant.warning,
            height: 36,
            onPressed: () {
              Navigator.pop(ctx);
              _showGoodsReceiptDialog(context, db);
            },
          ),
        ],
      ),
    );
  }

  // Mal Kabul & Kantar Giriş Dialogu (Hammadde ve Tedarikçi Cari Bağlantılı)
  void _showGoodsReceiptDialog(BuildContext context, DatabaseService db) {
    if (db.rawMaterials.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen önce en az bir Hammadde Kartı oluşturun!')),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    String selectedMatId = db.rawMaterials.first.materialId;
    String? selectedSupplierId = db.customers.where((c) => c.type == 'SUPPLIER' || c.type == 'BOTH').firstOrNull?.customerId;
    final supplierNameCtrl = TextEditingController(text: selectedSupplierId != null ? '' : 'Genel Tedarikçi A.Ş.');
    final invoiceNoCtrl = TextEditingController(text: 'IRS-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final plateCtrl = TextEditingController(text: '34 EK 990');
    final netKgCtrl = TextEditingController(text: '2000');
    final priceCtrl = TextEditingController(text: db.rawMaterials.first.currentMarketPrice.toStringAsFixed(2));
    String currency = db.rawMaterials.first.currency;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Row(
            children: [
              Icon(Icons.local_shipping, color: AppColors.warningOrange),
              SizedBox(width: 8),
              Text('Kantar Mal Kabul & İrsaliye Girişi'),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 1. Hammadde Seçimi
                    DropdownButtonFormField<String>(
                      value: selectedMatId,
                      decoration: const InputDecoration(labelText: 'Gelen Hammadde *'),
                      dropdownColor: AppColors.surfaceElevated,
                      items: db.rawMaterials.map((m) {
                        return DropdownMenuItem(
                          value: m.materialId,
                          child: Text('${m.name} (${m.materialId}) - Mevcut: ${m.stock.physicalKg} kg'),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            selectedMatId = val;
                            final m = db.rawMaterials.firstWhere((x) => x.materialId == val);
                            priceCtrl.text = m.currentMarketPrice.toStringAsFixed(2);
                            currency = m.currency;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),

                    // 2. Tedarikçi Cari Seçimi
                    if (db.customers.any((c) => c.type == 'SUPPLIER' || c.type == 'BOTH')) ...[
                      DropdownButtonFormField<String>(
                        value: selectedSupplierId,
                        decoration: const InputDecoration(labelText: 'Tedarikçi Firma (Cari) *'),
                        dropdownColor: AppColors.surfaceElevated,
                        items: db.customers.where((c) => c.type == 'SUPPLIER' || c.type == 'BOTH').map((c) {
                          return DropdownMenuItem(value: c.customerId, child: Text('${c.name} (${c.customerId})'));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedSupplierId = val);
                        },
                      ),
                    ] else ...[
                      TextFormField(
                        controller: supplierNameCtrl,
                        decoration: const InputDecoration(labelText: 'Tedarikçi Ünvanı *'),
                        validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                      ),
                    ],
                    const SizedBox(height: 12),

                    // 3. Fiş No & Plaka
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: invoiceNoCtrl,
                            decoration: const InputDecoration(labelText: 'İrsaliye / Fatura No *'),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: plateCtrl,
                            decoration: const InputDecoration(labelText: 'Araç Plakası *'),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 4. Miktar & Fiyat
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: netKgCtrl,
                            decoration: const InputDecoration(labelText: 'Net Tartım (KG) *'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: priceCtrl,
                            decoration: InputDecoration(labelText: 'Birim Alış Fiyatı ($currency) *'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.warningOrange),
              onPressed: () {
                if (formKey.currentState?.validate() == true) {
                  final netKg = double.parse(netKgCtrl.text.trim());
                  final price = double.parse(priceCtrl.text.trim());

                  String supplierId = selectedSupplierId ?? '';
                  String supplierName = '';

                  if (supplierId.isNotEmpty) {
                    final sup = db.customers.where((c) => c.customerId == supplierId).firstOrNull;
                    supplierName = sup?.name ?? 'Tedarikçi';
                  } else {
                    supplierName = supplierNameCtrl.text.trim();
                    supplierId = 'CARI-SUP-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';
                    // Yeni tedarikçi cari kartı oluştur
                    db.addCustomer(CustomerModel(
                      customerId: supplierId,
                      name: supplierName,
                      type: 'SUPPLIER',
                      defaultCurrency: currency,
                    ));
                  }

                  db.executeGoodsReceipt(
                    materialId: selectedMatId,
                    supplierId: supplierId,
                    supplierName: supplierName,
                    netKg: netKg,
                    unitPrice: price,
                    currency: currency,
                    invoiceNo: invoiceNoCtrl.text.trim(),
                    plateNumber: plateCtrl.text.trim(),
                  );

                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$netKg kg mal kabul başarıyla yapıldı. Tedarikçi cari hareketine işlendi.')),
                  );
                }
              },
              child: const Text('Mal Kabulü Onayla', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
