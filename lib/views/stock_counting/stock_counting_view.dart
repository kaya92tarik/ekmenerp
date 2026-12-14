import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../models/stock_count_model.dart';
import '../../services/database_service.dart';
import '../../services/auth_service.dart';
import '../../services/pdf_service.dart';

class StockCountingView extends StatefulWidget {
  const StockCountingView({super.key});

  @override
  State<StockCountingView> createState() => _StockCountingViewState();
}

class _StockCountingViewState extends State<StockCountingView> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;
    final isMobile = MediaQuery.of(context).size.width < 900;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        return Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header & Sayım Butonları
              if (isMobile) ...[
                const Text(
                  'DEPO VE STOK SAYIM MODÜLÜ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    AppButton(
                      text: '+ Mamul Sayımı',
                      icon: Icons.inventory_2,
                      variant: ButtonVariant.primary,
                      height: 36,
                      fontSize: 11,
                      onPressed: () => _showStartCountDialog(context, db, 'FINISHED_GOODS'),
                    ),
                    AppButton(
                      text: '+ Hammadde Sayımı',
                      icon: Icons.science,
                      variant: ButtonVariant.warning,
                      height: 36,
                      fontSize: 11,
                      onPressed: () => _showStartCountDialog(context, db, 'RAW_MATERIALS'),
                    ),
                    AppButton(
                      text: '+ Fabrika Sayımı',
                      icon: Icons.warehouse,
                      variant: ButtonVariant.secondary,
                      height: 36,
                      fontSize: 11,
                      onPressed: () => _showStartCountDialog(context, db, 'FULL_INVENTORY'),
                    ),
                  ],
                ),
              ] else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DEPO VE STOK SAYIM MODÜLÜ',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Mamul ve Hammadde Depo Sayımları, Sayım Yapan Personel, Fark Analizi ve Stok Eşitleme',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        AppButton(
                          text: '+ Mamul Depo Sayımı',
                          icon: Icons.inventory_2,
                          variant: ButtonVariant.primary,
                          onPressed: () => _showStartCountDialog(context, db, 'FINISHED_GOODS'),
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          text: '+ Hammadde Depo Sayımı',
                          icon: Icons.science,
                          variant: ButtonVariant.warning,
                          onPressed: () => _showStartCountDialog(context, db, 'RAW_MATERIALS'),
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          text: '+ Komple Fabrika Sayımı',
                          icon: Icons.warehouse,
                          variant: ButtonVariant.secondary,
                          onPressed: () => _showStartCountDialog(context, db, 'FULL_INVENTORY'),
                        ),
                      ],
                    ),
                  ],
                ),
              const SizedBox(height: 16),

              // TabBar
              SizedBox(
                width: isMobile ? double.infinity : 380,
                child: TabBar(
                  controller: _tabController,
                  isScrollable: isMobile,
                  tabAlignment: isMobile ? TabAlignment.start : null,
                  indicatorColor: AppColors.primaryBlue,
                  labelColor: AppColors.primaryBlue,
                  unselectedLabelColor: AppColors.textSecondary,
                  tabs: const [
                    Tab(text: 'Güncel Depo Durumu & Farklar'),
                    Tab(text: 'Geçmiş Sayım Raporları'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Tab İçerikleri
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildCurrentStockStatusTab(db),
                    _buildCountHistoryTab(db),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // 1. Güncel Depo Durumu
  Widget _buildCurrentStockStatusTab(DatabaseService db) {
    final rawMaterials = db.rawMaterials;
    final warehouseLots = db.lots.where((l) => l.isInWarehouse).toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mamul Deposu
          DarkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('DEPODAKİ HAZIR MAMULLER (LOT BAZLI)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                    Text(
                      'Toplam: ${Formatters.formatKg(warehouseLots.fold(0.0, (sum, l) => sum + l.netWeightKg))} (${warehouseLots.length} Palet)',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen),
                    ),
                  ],
                ),
                const Divider(height: 16),
                if (warehouseLots.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: Text('Depoda henüz hazır mamul bulunmuyor.', style: TextStyle(color: AppColors.textMuted))),
                  )
                else
                  DataTable(
                    columns: const [
                      DataColumn(label: Text('LOT NO')),
                      DataColumn(label: Text('SİPARİŞ NO')),
                      DataColumn(label: Text('AMBALAJ')),
                      DataColumn(label: Text('MİKTAR (KG)')),
                      DataColumn(label: Text('TARİH')),
                      DataColumn(label: Text('DURUM')),
                    ],
                    rows: warehouseLots.map((l) {
                      return DataRow(cells: [
                        DataCell(Text(l.lotNumber, style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(l.orderId)),
                        DataCell(Text(l.packageType)),
                        DataCell(Text(Formatters.formatKg(l.netWeightKg), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(Formatters.formatDateTime(l.createdAt), style: const TextStyle(fontSize: 11))),
                        const DataCell(Text('Depoda Hazır', style: TextStyle(color: AppColors.successGreen, fontWeight: FontWeight.bold, fontSize: 11))),
                      ]);
                    }).toList(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Hammadde Deposu
          DarkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('HAMMADDE VE SİLO STOKLARI',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                    Text(
                      'Toplam: ${Formatters.formatKg(rawMaterials.fold(0.0, (sum, m) => sum + m.stock.physicalKg))} (${rawMaterials.length} Kalem)',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                    ),
                  ],
                ),
                const Divider(height: 16),
                if (rawMaterials.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: Text('Kayıtlı hammadde bulunmuyor.', style: TextStyle(color: AppColors.textMuted))),
                  )
                else
                  DataTable(
                    columns: const [
                      DataColumn(label: Text('HAMMADDE KODU / ADI')),
                      DataColumn(label: Text('KATEGORİ')),
                      DataColumn(label: Text('FİZİKİ STOK')),
                      DataColumn(label: Text('REZERVE')),
                      DataColumn(label: Text('KULLANILABİLİR')),
                    ],
                    rows: rawMaterials.map((m) {
                      return DataRow(cells: [
                        DataCell(Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(m.category)),
                        DataCell(Text(Formatters.formatKg(m.stock.physicalKg), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(Formatters.formatKg(m.stock.reservedKg), style: const TextStyle(color: AppColors.warningOrange))),
                        DataCell(Text(
                          Formatters.formatKg(m.stock.netAvailableKg),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: m.stock.netAvailableKg < 0 ? AppColors.dangerRed : AppColors.successGreen,
                          ),
                        )),
                      ]);
                    }).toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 2. Geçmiş Sayım Raporları Masası (Kompakt Kartlar ve Detaylı Denetim Raporu)
  Widget _buildCountHistoryTab(DatabaseService db) {
    if (db.stockCounts.isEmpty) {
      return const DarkCard(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text('Henüz kaydedilmiş bir depo sayım raporu bulunmuyor. Yukarıdaki butonlardan yeni sayım başlatabilirsiniz.',
                style: TextStyle(color: AppColors.textMuted)),
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: db.stockCounts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) {
        final count = db.stockCounts[i];

        return LayoutBuilder(
          builder: (ctx, constraints) {
            final isMobile = constraints.maxWidth < 700;

            final statusBadge = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(_formatCountType(count.countType), style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: count.isApplied
                        ? AppColors.successGreen.withOpacity(0.2)
                        : AppColors.warningOrange.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    count.isApplied ? 'STOKLARA İŞLENDİ' : 'ONAY BEKLİYOR',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: count.isApplied ? AppColors.successGreen : AppColors.warningOrange,
                    ),
                  ),
                ),
              ],
            );

            final actionButtons = Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.analytics_outlined, size: 14, color: AppColors.accentCyan),
                  label: const Text('Detaylı Raporu Aç', style: TextStyle(fontSize: 11, color: AppColors.accentCyan)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.accentCyan),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  onPressed: () => _showDetailedAuditReportDialog(context, db, count),
                ),
                IconButton(
                  icon: const Icon(Icons.picture_as_pdf, size: 18, color: AppColors.textSecondary),
                  tooltip: 'PDF Raporu İndir',
                  onPressed: () {
                    PdfService.showPdfPreview('Sayim_Raporu_${count.countId}', () {
                      return PdfService.generateStockAuditReportPdf(count: count, workOrders: db.workOrders, lots: db.lots, orders: db.orders, shipments: db.shipments);
                    });
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                  tooltip: 'Sayımı Sil',
                  onPressed: () => _showDeleteCountConfirmDialog(context, db, count),
                ),
                if (!count.isApplied)
                  AppButton(
                    text: 'Stoklara Uygula',
                    variant: ButtonVariant.success,
                    height: 28,
                    fontSize: 10,
                    onPressed: () => db.applyStockCount(count.countId, count.countedBy),
                  ),
              ],
            );

            if (isMobile) {
              return DarkCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('SAYIM: ${count.countId}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        Text(
                          'Fark: ${count.totalDifferenceKg > 0 ? "+" : ""}${Formatters.formatKg(count.totalDifferenceKg)}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: count.totalDifferenceKg == 0
                                ? AppColors.successGreen
                                : count.totalDifferenceKg < 0
                                    ? AppColors.dangerRed
                                    : AppColors.warningOrange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    statusBadge,
                    const SizedBox(height: 8),
                    Text(
                      'Tarih: ${Formatters.formatDateTime(count.countDate)} • Yapan: ${count.countedBy} • ${count.items.length} Kalem',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    const Divider(height: 16),
                    actionButtons,
                  ],
                ),
              );
            }

            return DarkCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (count.totalDifferenceKg == 0
                              ? AppColors.successGreen
                              : count.totalDifferenceKg < 0
                                  ? AppColors.dangerRed
                                  : AppColors.warningOrange)
                          .withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.assessment,
                      color: count.totalDifferenceKg == 0
                          ? AppColors.successGreen
                          : count.totalDifferenceKg < 0
                              ? AppColors.dangerRed
                              : AppColors.warningOrange,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('SAYIM RAPORU: ${count.countId}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(width: 8),
                            statusBadge,
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sayım Tarihi: ${Formatters.formatDateTime(count.countDate)} • Personel: ${count.countedBy} • ${count.items.length} Kalem',
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Toplam Fark: ${count.totalDifferenceKg > 0 ? "+" : ""}${Formatters.formatKg(count.totalDifferenceKg)}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: count.totalDifferenceKg == 0
                              ? AppColors.successGreen
                              : count.totalDifferenceKg < 0
                                  ? AppColors.dangerRed
                                  : AppColors.warningOrange,
                        ),
                      ),
                      const SizedBox(height: 6),
                      actionButtons,
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // DETAYLI TEORİK-REEL DEPO DENETİM RAPORU MODALI (Kullanıcı Senaryosuna Tam Uyumlu)
  void _showDetailedAuditReportDialog(BuildContext context, DatabaseService db, StockCountModel count) {
    // Önceki Sayımı ve Dönem Aralıklarını Hesapla
    final allCountsSorted = [...db.stockCounts]..sort((a, b) => b.countDate.compareTo(a.countDate));
    final earlierCounts = allCountsSorted.where((c) => c.countDate.isBefore(count.countDate)).toList();
    final previousCount = earlierCounts.firstOrNull;
    final periodStart = previousCount?.countDate;
    final periodEnd = count.countDate;

    // Dönem İçi Üretilen Lotlar (Dönem Filtreli)
    final periodLots = db.lots.where((l) {
      if (periodStart != null && !l.createdAt.isAfter(periodStart)) return false;
      if (l.createdAt.isAfter(periodEnd)) return false;
      return true;
    }).toList();

    // Dönem İçi İş Emirleri
    final periodWorkOrderIds = periodLots.map((l) => l.workOrderId).toSet();
    final periodWorkOrders = db.workOrders.where((w) {
      if (periodWorkOrderIds.contains(w.workOrderId)) return true;
      if (w.startTime != null) {
        if (periodStart != null && !w.startTime!.isAfter(periodStart)) return false;
        if (w.startTime!.isAfter(periodEnd)) return false;
        return w.currentProducedKg > 0;
      }
      return false;
    }).toList();

    // Dönem İçi Mal Kabul Hareketleri
    final periodReceiptLogs = db.auditLogs.where((l) {
      if (l.actionType != 'GOODS_RECEIPT') return false;
      if (periodStart != null && !l.timestamp.isAfter(periodStart)) return false;
      if (l.timestamp.isAfter(periodEnd)) return false;
      return true;
    }).toList();

    // Hammadde Bazında Dönem Mutabakat Formülü Tablosu
    final List<Map<String, dynamic>> rawMaterialReconciliation = [];
    for (final rm in db.rawMaterials) {
      final prevItem = previousCount?.items.where((it) => it.itemId == rm.materialId || it.itemName == rm.name).firstOrNull;
      final prevStockKg = prevItem != null ? prevItem.countedKg : rm.stock.physicalKg;

      final receiptKg = periodReceiptLogs.where((g) {
        final rId = g.payload['material_id'] as String? ?? '';
        final rName = g.payload['material_name'] as String? ?? '';
        return rId == rm.materialId || rName.toLowerCase() == rm.name.toLowerCase();
      }).fold<double>(0.0, (s, g) => s + ((g.payload['net_kg'] as num?)?.toDouble() ?? 0.0));

      double consumedKg = 0.0;
      for (final lot in periodLots) {
        final wo = db.workOrders.where((w) => w.workOrderId == lot.workOrderId).firstOrNull;
        if (wo != null) {
          final recipe = db.recipes.where((r) => r.recipeId == wo.recipeId).firstOrNull;
          if (recipe != null && recipe.totalBatchKg > 0) {
            final ing = recipe.items.where((i) => i.materialId == rm.materialId || i.name.toLowerCase() == rm.name.toLowerCase()).firstOrNull;
            if (ing != null) {
              consumedKg += (lot.netWeightKg * (ing.amountKg / recipe.totalBatchKg));
            }
          }
        }
      }

      final theoreticalKg = (prevStockKg + receiptKg) - consumedKg;
      final countItem = count.items.where((it) => it.itemId == rm.materialId || it.itemName == rm.name).firstOrNull;
      final countedKg = countItem?.countedKg ?? rm.stock.physicalKg;
      final diffKg = countedKg - theoreticalKg;

      rawMaterialReconciliation.add({
        'name': rm.name,
        'code': rm.materialId,
        'prevStock': prevStockKg,
        'receipt': receiptKg,
        'consumed': consumedKg,
        'theoretical': theoreticalKg,
        'counted': countedKg,
        'diff': diffKg,
      });
    }

    final totalReceiptKg = periodReceiptLogs.fold<double>(0.0, (s, g) => s + ((g.payload['net_kg'] as num?)?.toDouble() ?? 0.0));
    final totalProducedKg = periodLots.fold<double>(0.0, (s, l) => s + l.netWeightKg);

    final isMobile = MediaQuery.of(context).size.width < 900;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 40, vertical: 24),
        title: isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.analytics, color: AppColors.accentCyan, size: 20),
                          const SizedBox(width: 8),
                          Text('DENETİM RAPORU (${count.countId})', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppButton(
                    text: 'PDF Raporu İndir',
                    icon: Icons.picture_as_pdf,
                    variant: ButtonVariant.ghost,
                    height: 32,
                    fontSize: 11,
                    onPressed: () {
                      PdfService.showPdfPreview('Sayim_Raporu_${count.countId}', () {
                        return PdfService.generateStockAuditReportPdf(
                          count: count,
                          workOrders: periodWorkOrders,
                          lots: periodLots,
                          orders: db.orders,
                          shipments: db.shipments,
                          previousCount: previousCount,
                          periodStart: periodStart,
                          periodEnd: periodEnd,
                          receiptLogs: periodReceiptLogs,
                          recipes: db.recipes,
                          rawMaterials: db.rawMaterials,
                        );
                      });
                    },
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.analytics, color: AppColors.accentCyan),
                      const SizedBox(width: 8),
                      Text('TEORİK VE REEL DEPO DENETİM RAPORU (${count.countId})'),
                    ],
                  ),
                  Row(
                    children: [
                      AppButton(
                        text: 'PDF Raporu İndir',
                        icon: Icons.picture_as_pdf,
                        variant: ButtonVariant.ghost,
                        height: 32,
                        fontSize: 11,
                        onPressed: () {
                          PdfService.showPdfPreview('Sayim_Raporu_${count.countId}', () {
                            return PdfService.generateStockAuditReportPdf(
                              count: count,
                              workOrders: periodWorkOrders,
                              lots: periodLots,
                              orders: db.orders,
                              shipments: db.shipments,
                              previousCount: previousCount,
                              periodStart: periodStart,
                              periodEnd: periodEnd,
                              receiptLogs: periodReceiptLogs,
                              recipes: db.recipes,
                              rawMaterials: db.rawMaterials,
                            );
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                      IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                ],
              ),
        content: SizedBox(
          width: isMobile ? double.infinity : 960,
          height: 650,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Dönem Bilgisi Kartı
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131D2E),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.accentCyan.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.date_range, size: 16, color: AppColors.accentCyan),
                      const SizedBox(width: 8),
                      Text(
                        'Denetim Dönemi: ${periodStart != null ? Formatters.formatDate(periodStart) : "Sistem Başlangıcı"}  →  ${Formatters.formatDate(periodEnd)}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                      ),
                      const Spacer(),
                      Text('Önceki Sayım: ${previousCount != null ? previousCount.countId : "Bulunmuyor (İlk Sayım)"}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    ],
                  ),
                ),

                // Toplam Özet Metrikleri Barı
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Wrap(
                    spacing: 20,
                    runSpacing: 12,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TOPLAM TEORİK STOK', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          const SizedBox(height: 2),
                          Text(Formatters.formatKg(count.items.fold<double>(0.0, (s, it) => s + it.systemKg)),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TOPLAM REEL SAYILAN', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          const SizedBox(height: 2),
                          Text(Formatters.formatKg(count.items.fold<double>(0.0, (s, it) => s + it.countedKg)),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.accentCyan)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('DÖNEM İÇİ MAL KABUL', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          const SizedBox(height: 2),
                          Text(Formatters.formatKg(totalReceiptKg),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.warningOrange)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('DÖNEM TOPLAM ÜRETİM', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          const SizedBox(height: 2),
                          Text(Formatters.formatKg(totalProducedKg),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.successGreen)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('NET MUTABAKAT FARKI', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          const SizedBox(height: 2),
                          Text(
                            '${count.totalDifferenceKg > 0 ? "+" : ""}${Formatters.formatKg(count.totalDifferenceKg)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: count.totalDifferenceKg == 0 ? AppColors.successGreen : AppColors.dangerRed,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 1. Senaryo ve Anlatımlı Mutabakat Kartı
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131D2E),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.primaryBlue.withOpacity(0.5)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HAMMADDE MUTABAKAT FORMÜLÜ',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan),
                      ),
                      SizedBox(height: 6),
                      Text(
                        '• Formül: [Önceki Sayım Stoğu + Dönem İçi Mal Kabul - Üretim Sarfiyatı] = TEORİK KALMASI GEREKEN STOK\n'
                        '• Net Fark = Fiziki Reel Sayım - Teorik Stok\n'
                        '• İki sayım arasında üretim veya mal kabul hareketi yoksa ilgili dönem hareketleri boş listelenir ve mükerrerlik oluşmaz.',
                        style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Hammadde Mutabakat Formülü Tablosu
                const Text('HAMMADDE BAZINDA DÖNEM MUTABAKAT FORMÜL TABLOSU',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('HAMMADDE')),
                      DataColumn(label: Text('ÖNCEKİ STOK')),
                      DataColumn(label: Text('+ MAL KABUL')),
                      DataColumn(label: Text('- ÜRETİM SARFİYATI')),
                      DataColumn(label: Text('= TEORİK STOK')),
                      DataColumn(label: Text('REEL SAYIM')),
                      DataColumn(label: Text('FARK (KG)')),
                    ],
                    rows: rawMaterialReconciliation.map((row) {
                      final diff = row['diff'] as double;
                      final isExact = diff.abs() < 0.1;
                      final isShort = diff < -0.1;

                      return DataRow(cells: [
                        DataCell(Text(row['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(Formatters.formatKg(row['prevStock'] as double))),
                        DataCell(Text(Formatters.formatKg(row['receipt'] as double), style: const TextStyle(color: AppColors.warningOrange))),
                        DataCell(Text(Formatters.formatKg(row['consumed'] as double), style: const TextStyle(color: AppColors.accentCyan))),
                        DataCell(Text(Formatters.formatKg(row['theoretical'] as double), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(Formatters.formatKg(row['counted'] as double), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                        DataCell(Text(
                          '${diff > 0 ? "+" : ""}${Formatters.formatKg(diff)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isExact ? AppColors.successGreen : isShort ? AppColors.dangerRed : AppColors.warningOrange,
                          ),
                        )),
                      ]);
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 20),

                // 3. Kalem Bazlı Karşılaştırma Tablosu (Genel)
                const Text('SAYIM KALEMLERİ GENEL TEORİK VS REEL KARŞILAŞTIRMA',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('KALEM ADI')),
                      DataColumn(label: Text('KATEGORİ')),
                      DataColumn(label: Text('TEORİK OLMASI GEREKEN')),
                      DataColumn(label: Text('FİZİKİ SAYILAN REEL')),
                      DataColumn(label: Text('NET FARK (KG)')),
                      DataColumn(label: Text('DEĞERLENDİRME')),
                    ],
                    rows: count.items.map((it) {
                      final diff = it.differenceKg;
                      final isExact = diff == 0;
                      final isShort = diff < 0;

                      return DataRow(cells: [
                        DataCell(Text(it.itemName, style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(it.category)),
                        DataCell(Text(Formatters.formatKg(it.systemKg))),
                        DataCell(Text(Formatters.formatKg(it.countedKg), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                        DataCell(Text(
                          '${diff > 0 ? "+" : ""}${Formatters.formatKg(diff)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isExact ? AppColors.successGreen : isShort ? AppColors.dangerRed : AppColors.warningOrange,
                          ),
                        )),
                        DataCell(Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: (isExact ? AppColors.successGreen : isShort ? AppColors.dangerRed : AppColors.warningOrange).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isExact ? 'Mutabık' : isShort ? 'Fire / Kayıp' : 'Fazla Stok',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isExact ? AppColors.successGreen : isShort ? AppColors.dangerRed : AppColors.warningOrange,
                            ),
                          ),
                        )),
                      ]);
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 20),

                // 4. Dönem İçi Mal Kabul Girişleri Tablosu
                Text('BU DÖNEMDE YAPILAN MAL KABUL GİRİŞLERİ (${periodReceiptLogs.length} Adet)',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                const SizedBox(height: 8),
                if (periodReceiptLogs.isEmpty)
                  const Text('İki sayım arasında mal kabul girişi yapılmamıştır.', style: TextStyle(fontSize: 11, color: AppColors.textMuted))
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 28,
                      dataRowMinHeight: 28,
                      dataRowMaxHeight: 32,
                      columns: const [
                        DataColumn(label: Text('KABUL ID', style: TextStyle(fontSize: 11))),
                        DataColumn(label: Text('TARİH', style: TextStyle(fontSize: 11))),
                        DataColumn(label: Text('HAMMADDE', style: TextStyle(fontSize: 11))),
                        DataColumn(label: Text('TEDARİKÇİ', style: TextStyle(fontSize: 11))),
                        DataColumn(label: Text('NET KG', style: TextStyle(fontSize: 11))),
                        DataColumn(label: Text('İRSALİYE / LOT', style: TextStyle(fontSize: 11))),
                      ],
                      rows: periodReceiptLogs.map((rc) {
                        final p = rc.payload;
                        final netKg = (p['net_kg'] as num?)?.toDouble() ?? 0.0;
                        final matName = p['material_name'] as String? ?? '-';
                        final supName = p['supplier_name'] as String? ?? '-';
                        final waybill = p['invoice_no'] as String? ?? '-';
                        final plate = p['plate_number'] as String? ?? '-';

                        return DataRow(cells: [
                          DataCell(Text(rc.logId, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                          DataCell(Text(Formatters.formatDateTime(rc.timestamp), style: const TextStyle(fontSize: 11))),
                          DataCell(Text(matName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                          DataCell(Text(supName, style: const TextStyle(fontSize: 11))),
                          DataCell(Text(Formatters.formatKg(netKg), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.warningOrange))),
                          DataCell(Text('İrs: $waybill • Plaka: $plate', style: const TextStyle(fontSize: 11))),
                        ]);
                      }).toList(),
                    ),
                  ),
                const SizedBox(height: 20),

                // 5. Dönem İçi İş Emirleri ve Üretilen Lotlar Detayı
                Text('BU DÖNEMDE ÜRETİLEN İŞ EMİRLERİ VE MAMUL LOTLARI (${periodLots.length} Lot / ${Formatters.formatKg(totalProducedKg)})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                const SizedBox(height: 8),
                if (periodWorkOrders.isEmpty && periodLots.isEmpty)
                  const Text('İki sayım arasında üretim hareketi bulunmuyor.', style: TextStyle(fontSize: 11, color: AppColors.textMuted))
                else
                  Column(
                    children: periodWorkOrders.map((wo) {
                      final matchingOrder = db.orders.where((o) => o.orderId == wo.orderId).firstOrNull;
                      final woLots = periodLots.where((l) => l.workOrderId == wo.workOrderId).toList();

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131D2E),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text('İş Emri: ${wo.workOrderId}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                                    const SizedBox(width: 8),
                                    Text('• Müşteri: ${wo.customerName}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                    const SizedBox(width: 8),
                                    Text('• Ürün: ${wo.recipeName}', style: const TextStyle(color: AppColors.textSecondary)),
                                  ],
                                ),
                                Text(
                                  'Sipariş: ${Formatters.formatKg(wo.assignedTargetKg)} | Üretilen: ${Formatters.formatKg(wo.currentProducedKg)}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen, fontSize: 12),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Sipariş No: ${wo.orderId} | '
                              'Teklif/Sipariş Tarihi: ${matchingOrder != null ? Formatters.formatDate(matchingOrder.createdAt) : "-"} | '
                              'Teslim Tarihi: ${matchingOrder != null ? Formatters.formatDate(matchingOrder.dueDate) : "-"} | '
                              'Hat: ${wo.lineId} | Sorumlu: ${wo.assignedOperator} | Durum: ${wo.status}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                            ),
                            const SizedBox(height: 8),

                            if (woLots.isEmpty)
                              const Text('Kayıtlı lot üretimi bulunmuyor.', style: TextStyle(fontSize: 11, color: AppColors.textMuted))
                            else
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: DataTable(
                                  headingRowHeight: 28,
                                  dataRowMinHeight: 28,
                                  dataRowMaxHeight: 32,
                                  columns: const [
                                    DataColumn(label: Text('LOT NO', style: TextStyle(fontSize: 11))),
                                    DataColumn(label: Text('NET KG', style: TextStyle(fontSize: 11))),
                                    DataColumn(label: Text('AMBALAJ', style: TextStyle(fontSize: 11))),
                                    DataColumn(label: Text('ÜRETİM TARİHİ', style: TextStyle(fontSize: 11))),
                                    DataColumn(label: Text('OPERATÖR', style: TextStyle(fontSize: 11))),
                                    DataColumn(label: Text('SEVK DURUMU', style: TextStyle(fontSize: 11))),
                                  ],
                                  rows: woLots.map((l) {
                                    final isShipped = l.status == 'SHIPPED';
                                    final matchingShipment = db.shipments.where((s) => s.shipmentId == l.shipmentId).firstOrNull;

                                    return DataRow(cells: [
                                      DataCell(Text(l.lotNumber, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan, fontSize: 11))),
                                      DataCell(Text(Formatters.formatKg(l.netWeightKg), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                      DataCell(Text(l.packageType, style: const TextStyle(fontSize: 11))),
                                      DataCell(Text(Formatters.formatDateTime(l.createdAt), style: const TextStyle(fontSize: 11))),
                                      DataCell(Text(l.operatorName, style: const TextStyle(fontSize: 11))),
                                      DataCell(Text(
                                        isShipped
                                            ? 'Sevk Edildi (İrs: ${l.shipmentId ?? "-"}${matchingShipment != null ? " - ${Formatters.formatDate(matchingShipment.shipmentDate)}" : ""})'
                                            : 'Mamul Depoda Hazır',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: isShipped ? AppColors.warningOrange : AppColors.successGreen,
                                        ),
                                      )),
                                    ]);
                                  }).toList(),
                                ),
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.dangerRed),
            label: const Text('Sayımı Sil', style: TextStyle(color: AppColors.dangerRed)),
            onPressed: () {
              _showDeleteCountConfirmDialog(context, db, count, () {
                Navigator.pop(ctx);
              });
            },
          ),
          const Spacer(),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat')),
          if (!count.isApplied)
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.successGreen),
              onPressed: () {
                db.applyStockCount(count.countId, count.countedBy);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Sayım onaylandı ve stoklara eşitlendi!')),
                );
              },
              child: const Text('Sayımı Onayla ve Stoklara İşle', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
    );
  }

  void _showDeleteCountConfirmDialog(BuildContext context, DatabaseService db, StockCountModel count, [VoidCallback? onDeleted]) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.dangerRed, size: 28),
            SizedBox(width: 10),
            Text('Sayım Kaydını Sil', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '"${count.countId}" numaralı sayım kaydını kalıcı olarak silmek istediğinize emin misiniz?',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.dangerRed.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.dangerRed.withOpacity(0.3)),
                ),
                child: const Text(
                  'DİKKAT: Bu işlem sayım kaydını sistemden ve Firebase veritabanından kalıcı olarak silecektir. Sayım sırasında tespit edilen fark geçmişi ve denetim raporu silinecektir.',
                  style: TextStyle(fontSize: 12, color: AppColors.dangerRed, height: 1.4),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Sayım Tarihi: ${Formatters.formatDateTime(count.countDate)}\nYapan Personel: ${count.countedBy}\nToplam Fark: ${count.totalDifferenceKg > 0 ? "+" : ""}${Formatters.formatKg(count.totalDifferenceKg)}',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () {
              final authUser = AuthService.instance.currentUser?.username ?? 'admin';
              db.deleteStockCount(count.countId, authUser);
              Navigator.pop(ctx);
              onDeleted?.call();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${count.countId} numaralı sayım kaydı başarıyla silindi.')),
              );
            },
            child: const Text('Evet, Sayımı Sil', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  String _formatCountType(String type) {
    switch (type) {
      case 'FINISHED_GOODS':
        return 'Mamul Depo Sayımı';
      case 'RAW_MATERIALS':
        return 'Hammadde Depo Sayımı';
      case 'FULL_INVENTORY':
        return 'Komple Fabrika Sayımı';
      default:
        return 'Depo Sayımı';
    }
  }

  // Yeni Sayım Giriş Formu Modalı
  void _showStartCountDialog(BuildContext context, DatabaseService db, String countType) {
    final countedByCtrl = TextEditingController(text: 'Depo Sorumlusu');
    final notesCtrl = TextEditingController();

    // Sayılacak kalemleri hazırla
    final List<Map<String, dynamic>> countingRows = [];

    if (countType == 'RAW_MATERIALS' || countType == 'FULL_INVENTORY') {
      for (final m in db.rawMaterials) {
        countingRows.add({
          'id': m.materialId,
          'name': m.name,
          'category': 'HAMMADDE',
          'systemKg': m.stock.physicalKg,
          'controller': TextEditingController(text: m.stock.physicalKg.toStringAsFixed(0)),
        });
      }
    }

    if (countType == 'FINISHED_GOODS' || countType == 'FULL_INVENTORY') {
      final warehouseLots = db.lots.where((l) => l.isInWarehouse).toList();
      // Sipariş/ürün bazında topla
      final Map<String, double> prodTotals = {};
      for (final l in warehouseLots) {
        prodTotals[l.recipeId] = (prodTotals[l.recipeId] ?? 0.0) + l.netWeightKg;
      }

      prodTotals.forEach((recId, kg) {
        final rec = db.recipes.where((r) => r.recipeId == recId).firstOrNull;
        countingRows.add({
          'id': recId,
          'name': rec?.name ?? recId,
          'category': 'MAMUL',
          'systemKg': kg,
          'controller': TextEditingController(text: kg.toStringAsFixed(0)),
        });
      });
    }

    final isMobile = MediaQuery.of(context).size.width < 900;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 40, vertical: 24),
          title: Text('${_formatCountType(countType)} Formu'),
          content: SizedBox(
            width: isMobile ? double.infinity : 650,
            height: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: countedByCtrl,
                          decoration: const InputDecoration(labelText: 'Sayımı Yapan Personel *'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: notesCtrl,
                          decoration: const InputDecoration(labelText: 'Sayım Notları (Örn: Ay sonu sayımı)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('FİZİKİ SAYIM KALEMLERİ:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.accentCyan)),
                  const SizedBox(height: 8),

                  if (countingRows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text('Sayım yapılacak stok kalemi bulunamadı.', style: TextStyle(color: AppColors.textMuted)),
                      ),
                    )
                  else
                    ...countingRows.map((row) {
                      final ctrl = row['controller'] as TextEditingController;
                      final sysKg = row['systemKg'] as double;
                      final enteredKg = double.tryParse(ctrl.text) ?? sysKg;
                      final diff = enteredKg - sysKg;

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(row['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  Text('${row['category']} • Sistem: ${Formatters.formatKg(sysKg)}',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: ctrl,
                                decoration: const InputDecoration(
                                  labelText: 'Fiili Sayılan (KG)',
                                  isDense: true,
                                ),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                onChanged: (_) => setDialogState(() {}),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'Fark: ${diff > 0 ? '+' : ''}${Formatters.formatKg(diff)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: diff == 0
                                      ? AppColors.successGreen
                                      : diff < 0
                                          ? AppColors.dangerRed
                                          : AppColors.warningOrange,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
              onPressed: () {
                final items = countingRows.map((row) {
                  final ctrl = row['controller'] as TextEditingController;
                  final countedKg = double.tryParse(ctrl.text) ?? (row['systemKg'] as double);
                  return StockCountItem(
                    itemId: row['id'] as String,
                    itemName: row['name'] as String,
                    category: row['category'] as String,
                    systemKg: row['systemKg'] as double,
                    countedKg: countedKg,
                  );
                }).toList();

                final countId = 'SAYIM-${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, "0")}-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';
                final newCount = StockCountModel(
                  countId: countId,
                  countType: countType,
                  countedBy: countedByCtrl.text.trim(),
                  countDate: DateTime.now(),
                  items: items,
                  notes: notesCtrl.text.trim(),
                  isApplied: false,
                );

                db.addStockCount(newCount);
                // Otomatik uygula seçeneği
                db.applyStockCount(newCount.countId, newCount.countedBy);

                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$countId sayımı başarıyla kaydedildi ve stoklara uygulandı!')),
                );
              },
              child: const Text('Sayımı Kaydet ve Stokları Eşitle', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}