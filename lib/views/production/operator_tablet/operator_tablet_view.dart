import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/lot_generator.dart';
import '../../../core/widgets/dark_card.dart';
import '../../../core/widgets/numpad_modal.dart';
import '../../../models/lot_model.dart';
import '../../../models/work_order_model.dart';
import '../../../services/database_service.dart';
import '../../../services/cascade_service.dart';

class OperatorTabletView extends StatefulWidget {
  const OperatorTabletView({super.key});

  @override
  State<OperatorTabletView> createState() => _OperatorTabletViewState();
}

class _OperatorTabletViewState extends State<OperatorTabletView> {
  final CascadeService cascade = CascadeService();
  bool _isMachineRunning = false;
  final String _currentLine = 'Ekstrüder Hat-1';

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        final wo = db.workOrders.isNotEmpty
            ? db.workOrders.firstWhere(
                (w) => w.lineId == _currentLine || w.workOrderId == 'IE-1044',
                orElse: () => db.workOrders.first,
              )
            : const WorkOrderModel(
                workOrderId: 'IE-YENI',
                orderId: 'SIP-BEKLIYOR',
                recipeId: 'REC-01',
                recipeName: 'Standart PVC Granül',
                customerName: 'Yeni Üretim Emri',
                lineId: 'Ekstrüder Hat-1',
                assignedTargetKg: 5000.0,
              );

        final orderLots = db.lots.where((l) => l.workOrderId == wo.workOrderId).toList();
        final activeLots = orderLots.where((l) => !l.isCancelled).toList();

        return Container(
          color: const Color(0xFF0B1120),
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // Tablet Top Bar (Büyük Okunaklı)
              _buildTabletHeader(wo),
              const SizedBox(height: 16),

              // Main Operational Tablet Area
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sol Panel: Kontrol Butonları ve Sayaç
                    Expanded(
                      flex: 3,
                      child: Column(
                        children: [
                          // Büyük Makine Durum Kartı
                          _buildMachineStatusCard(wo, activeLots),
                          const SizedBox(height: 16),

                          // Büyük Dokunmatik Aksiyon Butonları (Tablet Ergonomisi)
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: SizedBox(
                                  height: 72,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.successGreen,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      elevation: 4,
                                    ),
                                    icon: const Icon(Icons.scale, size: 28),
                                    label: const Text(
                                      '+ YENİ TARTIM EKLE (BIG-BAG)',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                                    onPressed: () => _handleNewWeighing(context, wo, activeLots.length),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 1,
                                child: SizedBox(
                                  height: 72,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.warningOrange,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    icon: const Icon(Icons.pause_circle_outline, size: 24),
                                    label: const Text('DURUŞ / ARIZA', style: TextStyle(fontWeight: FontWeight.bold)),
                                    onPressed: () => _handleDowntimeModal(context, wo),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 1,
                                child: SizedBox(
                                  height: 72,
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF475569),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    icon: const Icon(Icons.delete_sweep, size: 24),
                                    label: const Text('FİRE BİLDİR', style: TextStyle(fontWeight: FontWeight.bold)),
                                    onPressed: () => _handleWasteModal(context, wo),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Sağ Panel: Bu Vardiyada Basılan Paketler & İptal Çöp Kutusu
                    Expanded(
                      flex: 2,
                      child: DarkCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'BU VARDİYADA ÜRETİLEN PAKETLER',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan),
                                ),
                                Text(
                                  'Toplam: ${activeLots.length} Adet',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                            const Divider(height: 20),

                            Expanded(
                              child: orderLots.isEmpty
                                  ? const Center(child: Text('Henüz tartım kaydı yok.'))
                                  : ListView.separated(
                                      itemCount: orderLots.length,
                                      separatorBuilder: (_, __) => const Divider(height: 12),
                                      itemBuilder: (ctx, i) {
                                        final lot = orderLots[i];
                                        return Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: lot.isCancelled
                                                ? AppColors.dangerRed.withOpacity(0.08)
                                                : const Color(0xFF0F172A),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(
                                              color: lot.isCancelled ? AppColors.dangerRed.withOpacity(0.4) : AppColors.border,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Text(
                                                        lot.lotNumber,
                                                        style: TextStyle(
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 13,
                                                          decoration: lot.isCancelled ? TextDecoration.lineThrough : null,
                                                          color: lot.isCancelled ? AppColors.textMuted : AppColors.textPrimary,
                                                        ),
                                                      ),
                                                      if (lot.isCancelled) ...[
                                                        const SizedBox(width: 6),
                                                        const Text(
                                                          '[İPTAL EDİLDİ]',
                                                          style: TextStyle(fontSize: 10, color: AppColors.dangerRed, fontWeight: FontWeight.bold),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  Text(
                                                    '${Formatters.formatTime(lot.createdAt)} • ${lot.packageType}',
                                                    style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                                  ),
                                                ],
                                              ),
                                              Row(
                                                children: [
                                                  Text(
                                                    Formatters.formatKg(lot.netWeightKg),
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 14,
                                                      color: lot.isCancelled ? AppColors.textMuted : AppColors.accentCyan,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  if (!lot.isCancelled)
                                                    IconButton(
                                                      icon: const Icon(Icons.delete_outline, color: AppColors.dangerRed, size: 20),
                                                      tooltip: 'Hatalı / Mükerrer Tartımı İptal Et',
                                                      onPressed: () => _confirmCancelLot(context, lot),
                                                    ),
                                                ],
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
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTabletHeader(WorkOrderModel wo) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF16233B),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.tablet_android, color: AppColors.accentCyan),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$_currentLine - SAHA OPERATÖR PANELİ',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  Text(
                    'Operatör: ${wo.assignedOperator} | Vardiya: Gündüz (08:00 - 16:00)',
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ],
          ),
          Row(
            children: [
              Text(
                wo.workOrderId,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primaryBlue),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _isMachineRunning ? AppColors.successGreen : AppColors.warningOrange,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  _isMachineRunning ? 'HAT ÇALIŞIYOR' : 'BEKLEMEDE / HAZIR',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMachineStatusCard(WorkOrderModel wo, List<LotModel> activeLots) {
    return DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${wo.workOrderId}: ${wo.customerName}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    wo.recipeName,
                    style: const TextStyle(fontSize: 13, color: AppColors.accentCyan),
                  ),
                ],
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isMachineRunning ? AppColors.warningOrange : AppColors.successGreen,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                icon: Icon(_isMachineRunning ? Icons.pause : Icons.play_arrow),
                label: Text(
                  _isMachineRunning ? 'Vardiyayı / İşi Durdur' : 'Üretimi Başlat',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  setState(() {
                    _isMachineRunning = !_isMachineRunning;
                  });
                },
              ),
            ],
          ),
          const Divider(height: 24),

          // Sayaç Metrikleri
          Row(
            children: [
              _buildTabletMetric('Hedef Miktar', Formatters.formatKg(wo.assignedTargetKg), AppColors.textPrimary),
              const SizedBox(width: 12),
              _buildTabletMetric('Toplam Üretilen', Formatters.formatKg(wo.currentProducedKg), AppColors.accentCyan),
              const SizedBox(width: 12),
              _buildTabletMetric('Kalan İhtiyaç', Formatters.formatKg(wo.remainingTargetKg), AppColors.warningOrange),
              const SizedBox(width: 12),
              _buildTabletMetric('Hattın Hızı (Kapasite)', '${wo.calculatedCapacityKgPerHour.toStringAsFixed(1)} kg/saat', AppColors.successGreen),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTabletMetric(String title, String val, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
            const SizedBox(height: 4),
            Text(val, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  void _handleNewWeighing(BuildContext context, WorkOrderModel wo, int currentLotCount) async {
    final val = await NumpadModal.show(
      context,
      title: 'Net Kantar Tartımı',
      subtitle: 'Dolum kantarındaki net ağırlığı giriniz',
      initialValue: 1020.0,
    );

    if (val != null && context.mounted) {
      final lotCode = LotGenerator.generate(
        workOrderId: wo.workOrderId,
        packageIndex: currentLotCount + 1,
      );

      final newLot = LotModel(
        lotNumber: lotCode,
        workOrderId: wo.workOrderId,
        orderId: wo.orderId,
        recipeId: wo.recipeId,
        packageType: 'BIG_BAG',
        netWeightKg: val,
        createdAt: DateTime.now(),
        operatorId: 'USER-001',
        operatorName: 'Mehmet Usta',
      );

      cascade.recordProductionLot(lot: newLot, workOrder: wo);

      if (context.mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Row(
              children: [
                Icon(Icons.print, color: AppColors.accentCyan),
                SizedBox(width: 8),
                Text('Barkod Etiketi Yazdırıldı'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lot No: $lotCode', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text('Net Ağırlık: ${Formatters.formatKg(val)}'),
                Text('Ürün: ${wo.recipeName}'),
                const SizedBox(height: 8),
                const Text('Termal barkod yazıcıdan etiket basıldı.', style: TextStyle(color: AppColors.textSecondary)),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Tamam')),
            ],
          ),
        );
      }
    }
  }

  void _confirmCancelLot(BuildContext context, LotModel lot) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Lot Tartımını İptal Et'),
        content: Text(
          '${lot.lotNumber} numaralı ${Formatters.formatKg(lot.netWeightKg)}\'lık tartım silinecektir.\n\nSistem mamul stoğundan bu miktarı düşecek ve harcanan hammaddeyi depoya iade edecektir. Onaylıyor musunuz?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Vazgeç')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () {
              Navigator.of(ctx).pop();
              cascade.cancelLot(
                lotNumber: lot.lotNumber,
                reason: 'Operatör sehven mükerrer/yanlış tartım girdiğini bildirdi',
              );
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${lot.lotNumber} iptal edildi, hammadde stoğu geri yüklendi!')),
              );
            },
            child: const Text('Evet, Hatalı Girişi Sil'),
          ),
        ],
      ),
    );
  }

  void _handleDowntimeModal(BuildContext context, WorkOrderModel wo) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Duruş / Arıza Bildir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Filtre Değişimi & Elek Tıkanması'),
              onTap: () {
                DatabaseService.instance.updateWorkOrder(
                  wo.copyWith(status: 'PAUSED', pauseReason: 'Filtre Değişimi & Elek Tıkanması'),
                );
                Navigator.of(ctx).pop();
              },
            ),
            ListTile(
              title: const Text('Renk Geçişi & Kafa Temizliği'),
              onTap: () {
                DatabaseService.instance.updateWorkOrder(
                  wo.copyWith(status: 'PAUSED', pauseReason: 'Renk Geçişi & Kafa Temizliği'),
                );
                Navigator.of(ctx).pop();
              },
            ),
            ListTile(
              title: const Text('Hammadde / Dozajlama Bekleme'),
              onTap: () {
                DatabaseService.instance.updateWorkOrder(
                  wo.copyWith(status: 'PAUSED', pauseReason: 'Hammadde Bekleme'),
                );
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _handleWasteModal(BuildContext context, WorkOrderModel wo) async {
    final val = await NumpadModal.show(
      context,
      title: 'Kafa Temizleme / Takoz Fire Girişi',
      subtitle: 'Çıkan fire miktarını giriniz (kg)',
      initialValue: 60.0,
    );
    if (val != null) {
      DatabaseService.instance.updateWorkOrder(
        wo.copyWith(currentWasteKg: wo.currentWasteKg + val),
      );
    }
  }
}

