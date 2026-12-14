import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../models/machine_model.dart';
import '../../models/work_order_model.dart';
import '../../models/lot_model.dart';
import '../../models/order_model.dart';
import '../../services/database_service.dart';
import '../../services/auth_service.dart';
import '../../services/pdf_service.dart';

class ProductionView extends StatefulWidget {
  const ProductionView({super.key});

  @override
  State<ProductionView> createState() => _ProductionViewState();
}

class _ProductionViewState extends State<ProductionView> {
  String? _selectedMachineId;
  int _mainTab = 0; // 0: Aktif Saha, 1: İş Emri Arşivi
  String _archiveCustomerFilter = 'Tümü';
  String _archiveSearchQuery = '';
  final Set<String> _expandedArchiveWorkOrderIds = {};

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        final machines = db.machines;
        if (_selectedMachineId == null && machines.isNotEmpty) {
          _selectedMachineId = machines.first.id;
        }

        final selectedMachine = machines.where((m) => m.id == _selectedMachineId).firstOrNull ??
            (machines.isNotEmpty ? machines.first : null);

        // Aktif ekstrüderin iş emri
        final activeWorkOrder = selectedMachine?.currentWorkOrderId != null
            ? db.workOrders.where((w) => w.workOrderId == selectedMachine!.currentWorkOrderId && w.status != 'COMPLETED' && w.status != 'ARCHIVED').firstOrNull
            : db.workOrders.where((w) => w.lineId == (selectedMachine?.name ?? '') && w.status != 'COMPLETED' && w.status != 'ARCHIVED').firstOrNull;

        final machineLots = activeWorkOrder != null
            ? db.lots.where((l) => l.workOrderId == activeWorkOrder.workOrderId).toList()
            : <LotModel>[];

        final archivedWorkOrders = db.workOrders.where((w) => w.status == 'ARCHIVED' || w.status == 'COMPLETED').toList();
        final isMobile = MediaQuery.of(context).size.width < 900;

        return SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header & Aksiyonlar
              if (isMobile)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ÜRETİM SAHA VE EKSTRÜDER HAT YÖNETİMİ',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            text: '+ Yeni Hat',
                            icon: Icons.precision_manufacturing,
                            variant: ButtonVariant.ghost,
                            onPressed: () => _showAddMachineDialog(context, db),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: AppButton(
                            text: '🚀 Başlat',
                            icon: Icons.play_arrow,
                            variant: ButtonVariant.primary,
                            onPressed: () => _showStartProductionDialog(context, db, selectedMachine),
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
                          'ÜRETİM SAHA VE EKSTRÜDER HAT YÖNETİMİ',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Ekstrüder Kontrolü, Anlık Verim (kg/saat), Canlı Tartım/Fire ve İş Emri Arşivi',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        AppButton(
                          text: '+ Yeni Ekstrüder Ekle',
                          icon: Icons.precision_manufacturing,
                          variant: ButtonVariant.ghost,
                          onPressed: () => _showAddMachineDialog(context, db),
                        ),
                        const SizedBox(width: 10),
                        AppButton(
                          text: '🚀 Üretimi Başlat (İş Emri / Manuel)',
                          icon: Icons.play_arrow,
                          variant: ButtonVariant.primary,
                          onPressed: () => _showStartProductionDialog(context, db, selectedMachine),
                        ),
                      ],
                    ),
                  ],
                ),
              const SizedBox(height: 16),

              // Ana Sekmeler (Aktif Saha vs İş Emri Arşivi)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text('Aktif Ekstrüderler (${machines.length} Hat)'),
                      selected: _mainTab == 0,
                      selectedColor: AppColors.primaryBlue.withOpacity(0.3),
                      onSelected: (val) => setState(() => _mainTab = 0),
                    ),
                    const SizedBox(width: 10),
                    ChoiceChip(
                      label: Text('İş Emri Arşivi (${archivedWorkOrders.length})'),
                      selected: _mainTab == 1,
                      selectedColor: AppColors.accentCyan.withOpacity(0.3),
                      onSelected: (val) => setState(() => _mainTab = 1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (_mainTab == 1)
                _buildWorkOrderArchiveSection(context, db)
              else ...[
                // Ekstrüder Hatları Seçim Kartları
                const Text('FABRİKA EKSTRÜDER HATLARI & ANLIK VERİM (PATRON GÖSTERGESİ)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textMuted)),
                const SizedBox(height: 10),

                if (machines.isEmpty)
                  DarkCard(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Column(
                          children: [
                            const Icon(Icons.precision_manufacturing, size: 40, color: AppColors.textMuted),
                            const SizedBox(height: 8),
                            const Text('Henüz ekstrüder hattı tanımlanmadı. Fabrikanızdaki hatları tanımlayarak başlayın.',
                                style: TextStyle(color: AppColors.textSecondary)),
                            const SizedBox(height: 12),
                            AppButton(
                              text: '+ İlk Ekstrüder Hattını Tanımla',
                              icon: Icons.add,
                              onPressed: () => _showAddMachineDialog(context, db),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: machines.map((m) {
                      final isSelected = m.id == selectedMachine?.id;
                      final isRunning = m.status == 'ACTIVE';

                      return SizedBox(
                        width: isMobile ? (MediaQuery.of(context).size.width - 36) : 280,
                        child: InkWell(
                          onTap: () => setState(() => _selectedMachineId = m.id),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isSelected ? AppColors.surfaceElevated : AppColors.surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected ? AppColors.primaryBlue : AppColors.border,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: isRunning
                                              ? AppColors.successGreen.withOpacity(0.2)
                                              : AppColors.textMuted.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          isRunning ? 'ÇALIŞIYOR' : 'BEKLEMEDE',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: isRunning ? AppColors.successGreen : AppColors.textMuted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text('Kapasite: ${m.capacityKgPerHour.toInt()} kg/saat',
                                      style: const TextStyle(fontSize: 11, color: AppColors.accentCyan)),
                                  const SizedBox(height: 6),

                                  // Canlı Verim Göstergesi (kg/saat)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: AppColors.accentCyan.withOpacity(0.3)),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.speed, size: 14, color: AppColors.accentCyan),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Anlık Verim: ${m.liveCalculatedEfficiency.toStringAsFixed(0)} kg/saat',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),

                                  // Operatörler için Ergonomik ve Belirgin Başlat / Durdur Butonları
                                  Row(
                                    children: [
                                      Expanded(
                                        child: isRunning
                                            ? ElevatedButton.icon(
                                                icon: const Icon(Icons.stop_circle, size: 16, color: Colors.white),
                                                label: const Text('HATTI DURDUR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: AppColors.dangerRed,
                                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                                  elevation: 2,
                                                ),
                                                onPressed: () {
                                                  db.stopMachine(m.id);
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(content: Text('${m.name} durduruldu.')),
                                                  );
                                                },
                                              )
                                            : ElevatedButton.icon(
                                                icon: const Icon(Icons.play_circle_fill, size: 16, color: Colors.white),
                                                label: const Text('HATTI ÇALIŞTIR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: AppColors.successGreen,
                                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                                  elevation: 2,
                                                ),
                                                onPressed: () {
                                                  db.startMachine(m.id);
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(content: Text('${m.name} çalışmaya başladı.')),
                                                  );
                                                },
                                              ),
                                      ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.textMuted),
                                      tooltip: 'Makineyi Sil',
                                      onPressed: () => _showDeleteMachineConfirmDialog(context, db, m),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 20),

                // Seçili Ekstrüderin Canlı Kontrol Paneli
                if (selectedMachine == null)
                  const DarkCard(child: Center(child: Text('Lütfen bir ekstrüder seçin.')))
                else
                  DarkCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Başlık ve Aksiyonlar
                        if (isMobile)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.tune, color: AppColors.accentCyan),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${selectedMachine.name.toUpperCase()} - ÜRETİM MASASI',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              if (activeWorkOrder != null) ...[
                                const SizedBox(height: 10),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      AppButton(
                                        text: '+ Tartım (Lot Üret)',
                                        icon: Icons.scale,
                                        variant: ButtonVariant.success,
                                        height: 34,
                                        fontSize: 11,
                                        onPressed: () => _showAddWeighingDialog(context, db, activeWorkOrder, selectedMachine),
                                      ),
                                      const SizedBox(width: 6),
                                      AppButton(
                                        text: 'Fire Bildir',
                                        icon: Icons.delete_sweep,
                                        variant: ButtonVariant.danger,
                                        height: 34,
                                        fontSize: 11,
                                        onPressed: () => _showAddWasteDialog(context, db, activeWorkOrder),
                                      ),
                                      const SizedBox(width: 6),
                                      AppButton(
                                        text: 'Duruş / Arıza',
                                        icon: Icons.pause_circle_outline,
                                        variant: ButtonVariant.warning,
                                        height: 34,
                                        fontSize: 11,
                                        onPressed: () => _showDowntimeDialog(context, db, activeWorkOrder),
                                      ),
                                      const SizedBox(width: 6),
                                      AppButton(
                                        text: 'İş Emri (PDF)',
                                        icon: Icons.picture_as_pdf,
                                        variant: ButtonVariant.secondary,
                                        height: 34,
                                        fontSize: 11,
                                        onPressed: () {
                                          final recipe = db.recipes.where((r) => r.recipeId == activeWorkOrder.recipeId).firstOrNull;
                                          final order = db.orders.where((o) => o.orderId == activeWorkOrder.orderId).firstOrNull;
                                          PdfService.showPdfPreview('Is_Emri_${activeWorkOrder.workOrderId}', () {
                                            return PdfService.generateWorkOrderHardCopyPdf(
                                              workOrder: activeWorkOrder,
                                              recipe: recipe,
                                              order: order,
                                            );
                                          });
                                        },
                                      ),
                                      const SizedBox(width: 6),
                                      AppButton(
                                        text: 'Tamamla & Arşivle',
                                        icon: Icons.archive_outlined,
                                        variant: ButtonVariant.ghost,
                                        height: 34,
                                        fontSize: 11,
                                        onPressed: () => _showCompleteWorkOrderConfirmDialog(context, db, activeWorkOrder),
                                      ),
                                      const SizedBox(width: 6),
                                      AppButton(
                                        text: 'Hattan Kaldır',
                                        icon: Icons.cancel_outlined,
                                        variant: ButtonVariant.danger,
                                        height: 34,
                                        fontSize: 11,
                                        onPressed: () => _showUnassignWorkOrderConfirmDialog(context, db, selectedMachine, activeWorkOrder),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          )
                        else
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.tune, color: AppColors.accentCyan),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${selectedMachine.name.toUpperCase()} - AKTİF ÜRETİM MASASI',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                ],
                              ),
                              if (activeWorkOrder != null)
                                Row(
                                  children: [
                                    AppButton(
                                      text: '+ Yeni Tartım Ekle (Lot Üret)',
                                      icon: Icons.scale,
                                      variant: ButtonVariant.success,
                                      height: 36,
                                      fontSize: 12,
                                      onPressed: () => _showAddWeighingDialog(context, db, activeWorkOrder, selectedMachine),
                                    ),
                                    const SizedBox(width: 8),
                                    AppButton(
                                      text: 'Fire Bildir',
                                      icon: Icons.delete_sweep,
                                      variant: ButtonVariant.danger,
                                      height: 36,
                                      fontSize: 12,
                                      onPressed: () => _showAddWasteDialog(context, db, activeWorkOrder),
                                    ),
                                    const SizedBox(width: 8),
                                    AppButton(
                                      text: 'Duruş / Arıza',
                                      icon: Icons.pause_circle_outline,
                                      variant: ButtonVariant.warning,
                                      height: 36,
                                      fontSize: 12,
                                      onPressed: () => _showDowntimeDialog(context, db, activeWorkOrder),
                                    ),
                                    const SizedBox(width: 8),
                                    AppButton(
                                      text: 'İş Emri Formu (PDF)',
                                      icon: Icons.picture_as_pdf,
                                      variant: ButtonVariant.secondary,
                                      height: 36,
                                      fontSize: 12,
                                      onPressed: () {
                                        final recipe = db.recipes.where((r) => r.recipeId == activeWorkOrder.recipeId).firstOrNull;
                                        final order = db.orders.where((o) => o.orderId == activeWorkOrder.orderId).firstOrNull;
                                        PdfService.showPdfPreview('Is_Emri_${activeWorkOrder.workOrderId}', () {
                                          return PdfService.generateWorkOrderHardCopyPdf(
                                            workOrder: activeWorkOrder,
                                            recipe: recipe,
                                            order: order,
                                          );
                                        });
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    AppButton(
                                      text: 'İş Emrini Tamamla & Arşive Kaldır',
                                      icon: Icons.archive_outlined,
                                      variant: ButtonVariant.ghost,
                                      height: 36,
                                      fontSize: 12,
                                      onPressed: () => _showCompleteWorkOrderConfirmDialog(context, db, activeWorkOrder),
                                    ),
                                    const SizedBox(width: 8),
                                    AppButton(
                                      text: 'Hattan Kaldır / İptal Et',
                                      icon: Icons.cancel_outlined,
                                      variant: ButtonVariant.danger,
                                      height: 36,
                                      fontSize: 12,
                                      onPressed: () => _showUnassignWorkOrderConfirmDialog(context, db, selectedMachine, activeWorkOrder),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        const Divider(height: 24),

                      // Aktif İş Emri Bilgileri
                      if (activeWorkOrder == null)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              children: [
                                const Icon(Icons.power_settings_new, size: 48, color: AppColors.textMuted),
                                const SizedBox(height: 12),
                                Text('${selectedMachine.name} üzerinde şu anda aktif bir iş emri çalışmıyor.',
                                    style: const TextStyle(color: AppColors.textSecondary)),
                                const SizedBox(height: 12),
                                AppButton(
                                  text: 'Bu Hatta Üretimi Başlat',
                                  icon: Icons.play_arrow,
                                  onPressed: () => _showStartProductionDialog(context, db, selectedMachine),
                                ),
                              ],
                            ),
                          ),
                        )
                      else ...[
                        // İş Emri Detay Kartları
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131D2E),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.primaryBlue.withOpacity(0.5)),
                          ),
                          child: isMobile
                              ? Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text('MÜŞTERİ / CARİ', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                              const SizedBox(height: 2),
                                              Text(activeWorkOrder.customerName,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                                              Text('Sipariş: ${activeWorkOrder.orderId}', style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text('ÜRETİLEN REÇETE', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                              const SizedBox(height: 2),
                                              Text(activeWorkOrder.recipeName,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                              Text('İş Emri: ${activeWorkOrder.workOrderId}', style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 16),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text('HEDEF / ÜRETİLEN', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${Formatters.formatKg(activeWorkOrder.currentProducedKg)} / ${Formatters.formatKg(activeWorkOrder.assignedTargetKg)}',
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.successGreen),
                                              ),
                                              Text('Fire: ${activeWorkOrder.currentWasteKg} kg',
                                                  style: const TextStyle(fontSize: 10, color: AppColors.dangerRed)),
                                            ],
                                          ),
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Text('OPERATÖR & DURUM', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                              const SizedBox(height: 2),
                                              Text(activeWorkOrder.assignedOperator, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                              Text('Durum: ${activeWorkOrder.status}', style: const TextStyle(fontSize: 10, color: AppColors.warningOrange)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('MÜŞTERİ / CARİ', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                          const SizedBox(height: 2),
                                          Text(activeWorkOrder.customerName,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.accentCyan)),
                                          Text('Sipariş No: ${activeWorkOrder.orderId}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('ÜRETİLEN REÇETE', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                          const SizedBox(height: 2),
                                          Text(activeWorkOrder.recipeName,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                          Text('İş Emri: ${activeWorkOrder.workOrderId}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('HEDEF / ÜRETİLEN', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${Formatters.formatKg(activeWorkOrder.currentProducedKg)} / ${Formatters.formatKg(activeWorkOrder.assignedTargetKg)}',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.successGreen),
                                          ),
                                          Text('Toplam Fire: ${activeWorkOrder.currentWasteKg} kg',
                                              style: const TextStyle(fontSize: 11, color: AppColors.dangerRed)),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('OPERATÖR & DURUM', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                          const SizedBox(height: 2),
                                          Text(activeWorkOrder.assignedOperator, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                          Text('Durum: ${activeWorkOrder.status}', style: const TextStyle(fontSize: 11, color: AppColors.warningOrange)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 20),

                        // Bu İş Emrine Ait Üretilen Lotlar Tablosu
                        const Text('BU İŞ EMRİ İÇİN ÜRETİLEN VE ETİKETLENEN LOTLAR',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                        const SizedBox(height: 8),
                        if (machineLots.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Center(
                              child: Text('Henüz tartım yapılmadı. Yukarıdaki "+ Yeni Tartım Ekle" butonuna basarak ilk lotu üretin.',
                                  style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                            ),
                          )
                        else
                          DataTable(
                            columns: const [
                              DataColumn(label: Text('LOT NUMARASI')),
                              DataColumn(label: Text('MÜŞTERİ')),
                              DataColumn(label: Text('ÜRÜN')),
                              DataColumn(label: Text('AMBALAJ')),
                              DataColumn(label: Text('NET KG')),
                              DataColumn(label: Text('TARİH / SAAT')),
                              DataColumn(label: Text('DURUM')),
                              DataColumn(label: Text('ETİKET')),
                              DataColumn(label: Text('İŞLEM')),
                            ],
                            rows: machineLots.map((l) {
                              return DataRow(
                                cells: [
                                  DataCell(Text(l.lotNumber, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                                  DataCell(Text(activeWorkOrder.customerName)),
                                  DataCell(Text(activeWorkOrder.recipeName)),
                                  DataCell(Text(l.packageType)),
                                  DataCell(Text(Formatters.formatKg(l.netWeightKg), style: const TextStyle(fontWeight: FontWeight.bold))),
                                  DataCell(Text(Formatters.formatDateTime(l.createdAt), style: const TextStyle(fontSize: 11))),
                                  DataCell(Text(
                                    l.status == 'IN_WAREHOUSE' ? 'Depoda Hazır' : 'Sevk Edildi',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                      color: l.status == 'IN_WAREHOUSE' ? AppColors.successGreen : AppColors.textMuted,
                                    ),
                                  )),
                                  DataCell(IconButton(
                                    icon: const Icon(Icons.qr_code_scanner, size: 18, color: AppColors.primaryBlue),
                                    tooltip: 'Barkod / Etiket Bas',
                                    onPressed: () {
                                      PdfService.showPdfPreview('Lot_${l.lotNumber}', () => PdfService.generateLotLabelPdf(l));
                                    },
                                  )),
                                  DataCell(IconButton(
                                    icon: const Icon(Icons.undo, size: 18, color: AppColors.dangerRed),
                                    tooltip: 'Bu Tartımı Geri Al / Sil (Stoğa İade Et)',
                                    onPressed: () {
                                      db.revertLot(l.lotNumber);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('${l.lotNumber} üretimi geri alındı, harcanan hammaddeler stoğa iade edildi.')),
                                      );
                                    },
                                  )),
                                ],
                              );
                            }).toList(),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  // İş Emri Arşivi & Geçmiş Lotlar Sekmesi (Item 15)
  Widget _buildWorkOrderArchiveSection(BuildContext context, DatabaseService db) {
    final archived = db.workOrders.where((w) {
      final matchesCustomer = _archiveCustomerFilter == 'Tümü' || w.customerName == _archiveCustomerFilter;
      final matchesQuery = w.workOrderId.toLowerCase().contains(_archiveSearchQuery.toLowerCase()) ||
          w.customerName.toLowerCase().contains(_archiveSearchQuery.toLowerCase()) ||
          w.recipeName.toLowerCase().contains(_archiveSearchQuery.toLowerCase()) ||
          w.orderId.toLowerCase().contains(_archiveSearchQuery.toLowerCase());
      final isArchived = w.status == 'ARCHIVED' || w.status == 'COMPLETED';
      return isArchived && matchesCustomer && matchesQuery;
    }).toList();

    final isMobile = MediaQuery.of(context).size.width < 900;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filtre Çubuğu
        DarkCard(
          padding: const EdgeInsets.all(12),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'İş Emri No, Müşteri, Sipariş No ara...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                      onChanged: (val) => setState(() => _archiveSearchQuery = val),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _archiveCustomerFilter,
                      decoration: const InputDecoration(labelText: 'Müşteri Filtresi', isDense: true),
                      dropdownColor: AppColors.surfaceElevated,
                      items: ['Tümü', ...db.customers.map((c) => c.name).toSet()]
                          .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _archiveCustomerFilter = val);
                      },
                    ),
                    const SizedBox(height: 10),
                    AppButton(
                      text: 'Tüm Arşiv Raporu (PDF)',
                      icon: Icons.picture_as_pdf_outlined,
                      variant: ButtonVariant.secondary,
                      height: 38,
                      fontSize: 12,
                      onPressed: () {
                        PdfService.showPdfPreview('Is_Emri_Arsivi', () => PdfService.generateDetailedWorkOrderReportPdf(
                          workOrders: archived,
                          lots: db.lots,
                          orders: db.orders,
                          shipments: db.shipments,
                        ));
                      },
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'İş Emri No, Müşteri, Sipariş No veya Reçete ile ara...',
                          prefixIcon: Icon(Icons.search, size: 18),
                          isDense: true,
                        ),
                        onChanged: (val) => setState(() => _archiveSearchQuery = val),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        value: _archiveCustomerFilter,
                        decoration: const InputDecoration(labelText: 'Müşteri Filtresi', isDense: true),
                        dropdownColor: AppColors.surfaceElevated,
                        items: ['Tümü', ...db.customers.map((c) => c.name).toSet()]
                            .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12))))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _archiveCustomerFilter = val);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    AppButton(
                      text: 'Tüm Arşiv Raporu (PDF)',
                      icon: Icons.picture_as_pdf_outlined,
                      variant: ButtonVariant.secondary,
                      height: 38,
                      fontSize: 12,
                      onPressed: () {
                        PdfService.showPdfPreview('Is_Emri_Arsivi', () => PdfService.generateDetailedWorkOrderReportPdf(
                          workOrders: archived,
                          lots: db.lots,
                          orders: db.orders,
                          shipments: db.shipments,
                        ));
                      },
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),

        if (archived.isEmpty)
          const DarkCard(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Text('Arşivlenmiş veya tamamlanmış iş emri kaydı bulunamadı.', style: TextStyle(color: AppColors.textMuted)),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: archived.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (ctx, i) {
              final wo = archived[i];
              final lots = db.lots.where((l) => l.workOrderId == wo.workOrderId).toList();
              final isExpanded = _expandedArchiveWorkOrderIds.contains(wo.workOrderId);
              final recipe = db.recipes.where((r) => r.recipeId == wo.recipeId).firstOrNull;
              final order = db.orders.where((o) => o.orderId == wo.orderId).firstOrNull;

              return DarkCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header & Tıklanabilir Başlık
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        setState(() {
                          if (isExpanded) {
                            _expandedArchiveWorkOrderIds.remove(wo.workOrderId);
                          } else {
                            _expandedArchiveWorkOrderIds.add(wo.workOrderId);
                          }
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: isMobile
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                                        color: AppColors.accentCyan,
                                        size: 22,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text('${wo.customerName} - ${wo.recipeName}',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.successGreen.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          wo.status == 'ARCHIVED' ? 'ARŞİVLENDİ' : 'TAMAMLANDI',
                                          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.successGreen),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text('İş Emri: ${wo.workOrderId} • Sipariş: ${wo.orderId}',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: AppButton(
                                          text: 'İş Emri (PDF)',
                                          icon: Icons.picture_as_pdf_outlined,
                                          variant: ButtonVariant.secondary,
                                          height: 30,
                                          fontSize: 11,
                                          onPressed: () {
                                            PdfService.showPdfPreview('Is_Emri_${wo.workOrderId}', () => PdfService.generateWorkOrderHardCopyPdf(workOrder: wo, recipe: recipe, order: order));
                                          },
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      AppButton(
                                        text: 'Geri Çağır',
                                        icon: Icons.unarchive_outlined,
                                        variant: ButtonVariant.secondary,
                                        height: 30,
                                        fontSize: 11,
                                        onPressed: () {
                                          db.restoreWorkOrderFromArchive(wo.workOrderId);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('${wo.workOrderId} aktif üretime geri çağrıldı!')),
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                        tooltip: 'İş Emrini Sil',
                                        onPressed: () => _showDeleteWorkOrderConfirmDialog(context, db, wo),
                                      ),
                                    ],
                                  ),
                                ],
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Icon(
                                          isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                                          color: AppColors.accentCyan,
                                          size: 24,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text('${wo.customerName} - ${wo.recipeName}',
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.accentCyan)),
                                        ),
                                        const SizedBox(width: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.successGreen.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            wo.status == 'ARCHIVED' ? 'ARŞİVLENDİ' : 'TAMAMLANDI',
                                            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.successGreen),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text('İş Emri: ${wo.workOrderId} • Sipariş: ${wo.orderId}',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                      const SizedBox(width: 8),
                                      AppButton(
                                        text: 'İş Emri Formu (PDF)',
                                        icon: Icons.picture_as_pdf_outlined,
                                        variant: ButtonVariant.secondary,
                                        height: 28,
                                        fontSize: 11,
                                        onPressed: () {
                                          PdfService.showPdfPreview('Is_Emri_${wo.workOrderId}', () => PdfService.generateWorkOrderHardCopyPdf(workOrder: wo, recipe: recipe, order: order));
                                        },
                                      ),
                                      const SizedBox(width: 6),
                                      AppButton(
                                        text: 'Geri Çağır',
                                        icon: Icons.unarchive_outlined,
                                        variant: ButtonVariant.secondary,
                                        height: 28,
                                        fontSize: 11,
                                        onPressed: () {
                                          db.restoreWorkOrderFromArchive(wo.workOrderId);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('${wo.workOrderId} iş emri başarıyla aktif üretime geri çağrıldı!')),
                                          );
                                        },
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                        tooltip: 'İş Emrini Sil',
                                        onPressed: () => _showDeleteWorkOrderConfirmDialog(context, db, wo),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Özet Barı
                    if (isMobile)
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          Text('Hedef: ${Formatters.formatKg(wo.assignedTargetKg)}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          Text('Üretilen: ${Formatters.formatKg(wo.currentProducedKg)}',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.successGreen)),
                          Text('Fire: ${Formatters.formatKg(wo.currentWasteKg)}', style: const TextStyle(fontSize: 11, color: AppColors.dangerRed)),
                          Text('Operatör: ${wo.assignedOperator}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                        ],
                      )
                    else
                      Row(
                        children: [
                          Text('Hedef: ${Formatters.formatKg(wo.assignedTargetKg)}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(width: 12),
                          Text('Gerçekleşen: ${Formatters.formatKg(wo.currentProducedKg)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.successGreen)),
                          const SizedBox(width: 12),
                          Text('Fire: ${Formatters.formatKg(wo.currentWasteKg)}', style: const TextStyle(fontSize: 12, color: AppColors.dangerRed)),
                          const SizedBox(width: 12),
                          Text('Operatör: ${wo.assignedOperator}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(width: 12),
                          Text('Hat: ${wo.lineId}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const Spacer(),
                          Text(
                            isExpanded ? 'Detayları gizlemek için tıklayın' : 'Üretilen lot detayları için tıklayın (${lots.length} lot)',
                            style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: AppColors.textMuted),
                          ),
                        ],
                      ),

                    if (isExpanded) ...[
                      const Divider(height: 20),
                      // Üretilen Lotlar Tablosu
                      Text('BU SİPARİŞTE ÜRETİLEN MAMUL LOTLARI (${lots.length} Adet)',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                      const SizedBox(height: 8),

                      if (lots.isEmpty)
                        const Text('Kayıtlı lot bulunamadı.', style: TextStyle(fontSize: 11, color: AppColors.textMuted))
                      else
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: const [
                              DataColumn(label: Text('LOT NO')),
                              DataColumn(label: Text('NET KG')),
                              DataColumn(label: Text('AMBALAJ')),
                              DataColumn(label: Text('ÜRETİM ZAMANI')),
                              DataColumn(label: Text('OPERATÖR / PERSONEL')),
                              DataColumn(label: Text('SEVK DURUMU')),
                              DataColumn(label: Text('BARKOD / ETİKET')),
                            ],
                            rows: lots.map((l) {
                              return DataRow(
                                cells: [
                                  DataCell(Text(l.lotNumber, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                                  DataCell(Text(Formatters.formatKg(l.netWeightKg), style: const TextStyle(fontWeight: FontWeight.bold))),
                                  DataCell(Text(l.packageType)),
                                  DataCell(Text(Formatters.formatDateTime(l.createdAt), style: const TextStyle(fontSize: 11))),
                                  DataCell(Text(wo.assignedOperator, style: const TextStyle(fontSize: 11))),
                                  DataCell(Text(
                                    l.status == 'IN_WAREHOUSE' ? 'Depoda Hazır' : 'Müşteriye Sevk Edildi',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: l.status == 'IN_WAREHOUSE' ? AppColors.successGreen : AppColors.textMuted,
                                    ),
                                  )),
                                  DataCell(IconButton(
                                    icon: const Icon(Icons.qr_code_scanner, size: 18, color: AppColors.primaryBlue),
                                    tooltip: 'Etiket / Barkod Yazdır',
                                    onPressed: () {
                                      PdfService.showPdfPreview('Lot_${l.lotNumber}', () => PdfService.generateLotLabelPdf(l));
                                    },
                                  )),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                    ],
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  // İş Emrini Tamamlama ve Arşive Kaldırma Onay Dialogu
  void _showCompleteWorkOrderConfirmDialog(BuildContext context, DatabaseService db, WorkOrderModel wo) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.archive_outlined, color: AppColors.accentCyan),
            SizedBox(width: 8),
            Text('İş Emrini Tamamlama Onayı'),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${wo.workOrderId} numaralı iş emrini tamamlayıp arşive kaldırmak istediğinize emin misiniz?'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF131D2E),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Müşteri: ${wo.customerName}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                    Text('Ürün: ${wo.recipeName} (${wo.lineId})', style: const TextStyle(fontSize: 12)),
                    Text('Hedef: ${Formatters.formatKg(wo.assignedTargetKg)} • Gerçekleşen: ${Formatters.formatKg(wo.currentProducedKg)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '⚠️ Onaylandığında ekstrüder hattı serbest kalacak (boşa çıkacak) ve iş emri aktif masadan kaldırılıp Arşiv sekmesine aktarılacaktır. İstendiğinde Arşiv sekmesinden tekrar geri çağrılabilir.',
                style: TextStyle(fontSize: 11, color: AppColors.warningOrange),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accentCyan),
            onPressed: () {
              Navigator.pop(ctx);
              db.archiveWorkOrder(wo.workOrderId);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${wo.workOrderId} iş emri başarıyla tamamlandı ve arşive kaldırıldı! Hat serbest bırakıldı.')),
              );
            },
            child: const Text('Evet, Tamamla ve Arşive Kaldır', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // Yeni Ekstrüder Makine Tanımlama
  void _showAddMachineDialog(BuildContext context, DatabaseService db) {
    final nameCtrl = TextEditingController(text: 'Ekstrüder Hat-${db.machines.length + 1}');
    final capacityCtrl = TextEditingController(text: '600');
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Yeni Ekstrüder Hattı Tanımla'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Hat İsmi / Kodu *')),
              const SizedBox(height: 12),
              TextField(
                controller: capacityCtrl,
                decoration: const InputDecoration(labelText: 'Nominal Kapasite (kg/saat) *'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Açıklama / Vida Çapı vb.')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              if (nameCtrl.text.isNotEmpty) {
                final newM = MachineModel(
                  id: 'HAT-0${db.machines.length + 1}',
                  name: nameCtrl.text.trim(),
                  capacityKgPerHour: double.tryParse(capacityCtrl.text) ?? 600.0,
                  notes: notesCtrl.text.trim(),
                );
                db.addMachine(newM);
                setState(() => _selectedMachineId = newM.id);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Hattı Ekle', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Üretimi Başlat (Siparişten Seç veya Manuel Üretim)
  void _showStartProductionDialog(BuildContext context, DatabaseService db, MachineModel? preselectedMachine) {
    int mode = 0; // 0: Siparişten Seç, 1: Manuel Üretim
    final availableOrders = db.orders.where((o) {
      if (o.status == 'COMPLETED' || o.status == 'CANCELLED' || o.status == 'QUOTE') return false;
      final wo = db.workOrders.where((w) => w.orderId == o.orderId).firstOrNull;
      if (wo != null && (wo.status == 'COMPLETED' || wo.status == 'ARCHIVED')) return false;
      if (wo != null && (wo.status == 'IN_PROGRESS' || db.machines.any((m) => m.currentWorkOrderId == wo.workOrderId))) return false;
      return true;
    }).toList();

    String? selectedOrderId = availableOrders.firstOrNull?.orderId;
    String selectedMachineId = preselectedMachine?.id ?? (db.machines.isNotEmpty ? db.machines.first.id : '');
    final currentUser = AuthService.instance.currentUser;
    final defaultOperator = (currentUser?.name.isNotEmpty == true)
        ? currentUser!.name
        : (currentUser?.username ?? 'Usta / Operatör');
    final operatorCtrl = TextEditingController(text: defaultOperator);

    // Manuel Mod için
    String? manualCustomerId = db.customers.firstOrNull?.customerId;
    final manualCustomerNameCtrl = TextEditingController(text: 'Serbest Müşteri');
    String? manualRecipeId = db.recipes.firstOrNull?.recipeId;
    final manualTargetKgCtrl = TextEditingController(text: '3000');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isMobile = MediaQuery.of(context).size.width < 700;
          return AlertDialog(
            backgroundColor: AppColors.surface,
            insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 40, vertical: 20),
            title: const Text('Üretim Emrini Başlat'),
            content: SizedBox(
              width: isMobile ? MediaQuery.of(context).size.width : 580,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Mod Seçimi
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 0, label: Text('Bekleyen Siparişten Seç'), icon: Icon(Icons.list_alt)),
                        ButtonSegment(value: 1, label: Text('Manuel Üretim Başlat'), icon: Icon(Icons.build)),
                      ],
                      selected: {mode},
                      onSelectionChanged: (set) => setDialogState(() => mode = set.first),
                    ),
                    const SizedBox(height: 16),

                    // Ortak: Ekstrüder ve Operatör Seçimi
                    if (isMobile) ...[
                      DropdownButtonFormField<String>(
                        value: selectedMachineId.isNotEmpty ? selectedMachineId : null,
                        decoration: const InputDecoration(labelText: 'Atanacak Ekstrüder Hattı *'),
                        dropdownColor: AppColors.surfaceElevated,
                        items: db.machines.map((m) {
                          return DropdownMenuItem(value: m.id, child: Text('${m.name} (${m.capacityKgPerHour.toInt()} kg/s)'));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedMachineId = val);
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: AuthService.instance.users.any((u) => u.name == operatorCtrl.text)
                            ? operatorCtrl.text
                            : (AuthService.instance.users.isNotEmpty ? AuthService.instance.users.first.name : null),
                        decoration: const InputDecoration(labelText: 'Sorumlu Operatör / Kullanıcı *'),
                        dropdownColor: AppColors.surfaceElevated,
                        items: [
                          ...AuthService.instance.users.map((u) {
                            return DropdownMenuItem(value: u.name, child: Text('${u.name} (${u.role})'));
                          }),
                          if (!AuthService.instance.users.any((u) => u.name == operatorCtrl.text))
                            DropdownMenuItem(value: operatorCtrl.text, child: Text(operatorCtrl.text)),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => operatorCtrl.text = val);
                          }
                        },
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedMachineId.isNotEmpty ? selectedMachineId : null,
                              decoration: const InputDecoration(labelText: 'Atanacak Ekstrüder Hattı *'),
                              dropdownColor: AppColors.surfaceElevated,
                              items: db.machines.map((m) {
                                return DropdownMenuItem(value: m.id, child: Text('${m.name} (${m.capacityKgPerHour.toInt()} kg/s)'));
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) setDialogState(() => selectedMachineId = val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: AuthService.instance.users.any((u) => u.name == operatorCtrl.text)
                                  ? operatorCtrl.text
                                  : (AuthService.instance.users.isNotEmpty ? AuthService.instance.users.first.name : null),
                              decoration: const InputDecoration(labelText: 'Sorumlu Operatör / Kullanıcı *'),
                              dropdownColor: AppColors.surfaceElevated,
                              items: [
                                ...AuthService.instance.users.map((u) {
                                  return DropdownMenuItem(value: u.name, child: Text('${u.name} (${u.role})'));
                                }),
                                if (!AuthService.instance.users.any((u) => u.name == operatorCtrl.text))
                                  DropdownMenuItem(value: operatorCtrl.text, child: Text(operatorCtrl.text)),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setDialogState(() => operatorCtrl.text = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Divider(height: 24),

                    if (mode == 0) ...[
                      // 1. Siparişten Seç
                      if (availableOrders.isEmpty)
                        const Text('Sipariş havuzunda bekleyen sipariş bulunmuyor. Manuel üretim sekmesini kullanabilirsiniz.',
                            style: TextStyle(color: AppColors.warningOrange, fontSize: 12))
                      else
                        DropdownButtonFormField<String>(
                          value: availableOrders.any((o) => o.orderId == selectedOrderId) ? selectedOrderId : availableOrders.first.orderId,
                          decoration: const InputDecoration(labelText: 'Havuzdaki Siparişi Seçin *'),
                          dropdownColor: AppColors.surfaceElevated,
                          isExpanded: true,
                          items: availableOrders.map((ord) {
                            return DropdownMenuItem(
                              value: ord.orderId,
                              child: Text(
                                '${ord.customerName} • ${ord.recipeName} (${Formatters.formatKg(ord.targetAmountKg)})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setDialogState(() => selectedOrderId = val);
                          },
                        ),
                    ] else ...[
                      // 2. Manuel Üretim
                      if (isMobile) ...[
                        if (db.customers.isNotEmpty)
                          DropdownButtonFormField<String>(
                            value: manualCustomerId,
                            decoration: const InputDecoration(labelText: 'Müşteri (Cari)'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: db.customers.map((c) => DropdownMenuItem(value: c.customerId, child: Text(c.name))).toList(),
                            onChanged: (val) => setDialogState(() => manualCustomerId = val),
                          )
                        else
                          TextFormField(
                            controller: manualCustomerNameCtrl,
                            decoration: const InputDecoration(labelText: 'Müşteri Adı'),
                          ),
                        const SizedBox(height: 12),
                        if (db.recipes.isNotEmpty)
                          DropdownButtonFormField<String>(
                            value: manualRecipeId,
                            decoration: const InputDecoration(labelText: 'Üretilecek Reçete *'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: db.recipes.map((r) => DropdownMenuItem(value: r.recipeId, child: Text('${r.name} (${r.measuredShore})'))).toList(),
                            onChanged: (val) => setDialogState(() => manualRecipeId = val),
                          )
                        else
                          const Text('Önce Reçete oluşturmalısınız!', style: TextStyle(color: AppColors.dangerRed)),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: db.customers.isNotEmpty
                                  ? DropdownButtonFormField<String>(
                                      value: manualCustomerId,
                                      decoration: const InputDecoration(labelText: 'Müşteri (Cari)'),
                                      dropdownColor: AppColors.surfaceElevated,
                                      items: db.customers.map((c) => DropdownMenuItem(value: c.customerId, child: Text(c.name))).toList(),
                                      onChanged: (val) => setDialogState(() => manualCustomerId = val),
                                    )
                                  : TextFormField(
                                      controller: manualCustomerNameCtrl,
                                      decoration: const InputDecoration(labelText: 'Müşteri Adı'),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: db.recipes.isNotEmpty
                                  ? DropdownButtonFormField<String>(
                                      value: manualRecipeId,
                                      decoration: const InputDecoration(labelText: 'Üretilecek Reçete *'),
                                      dropdownColor: AppColors.surfaceElevated,
                                      items: db.recipes.map((r) => DropdownMenuItem(value: r.recipeId, child: Text('${r.name} (${r.measuredShore})'))).toList(),
                                      onChanged: (val) => setDialogState(() => manualRecipeId = val),
                                    )
                                  : const Text('Önce Reçete oluşturmalısınız!', style: TextStyle(color: AppColors.dangerRed)),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: manualTargetKgCtrl,
                        decoration: const InputDecoration(labelText: 'Hedef Üretim Miktarı (KG) *'),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
              onPressed: () {
                final machine = db.machines.where((m) => m.id == selectedMachineId).firstOrNull;
                if (machine == null) return;

                if (mode == 0) {
                  // Siparişten
                  final order = db.orders.where((o) => o.orderId == selectedOrderId).firstOrNull;
                  if (order == null) return;

                  final newWo = WorkOrderModel(
                    workOrderId: 'IE-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
                    orderId: order.orderId,
                    recipeId: order.recipeId,
                    recipeName: order.recipeName,
                    customerName: order.customerName,
                    lineId: machine.name,
                    assignedTargetKg: order.targetAmountKg,
                    currentProducedKg: order.producedAmountKg,
                    status: 'RUNNING',
                    startTime: DateTime.now(),
                    calculatedCapacityKgPerHour: machine.capacityKgPerHour,
                    assignedOperator: operatorCtrl.text.trim(),
                  );

                  db.addWorkOrder(newWo);
                  db.updateMachine(machine.copyWith(status: 'ACTIVE', currentWorkOrderId: newWo.workOrderId));
                  db.addOrUpdateOrder(order.copyWith(status: 'IN_PRODUCTION'));
                } else {
                  // Manuel
                  final recipe = db.recipes.where((r) => r.recipeId == manualRecipeId).firstOrNull;
                  final cust = db.customers.where((c) => c.customerId == manualCustomerId).firstOrNull;
                  final custName = cust?.name ?? manualCustomerNameCtrl.text.trim();
                  final targetKg = double.tryParse(manualTargetKgCtrl.text) ?? 1000.0;

                  final orderId = 'SIP-MANUEL-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}';
                  final newWo = WorkOrderModel(
                    workOrderId: 'IE-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
                    orderId: orderId,
                    recipeId: recipe?.recipeId ?? 'MANUEL',
                    recipeName: recipe?.name ?? 'Manuel Granül',
                    customerName: custName,
                    lineId: machine.name,
                    assignedTargetKg: targetKg,
                    status: 'RUNNING',
                    startTime: DateTime.now(),
                    calculatedCapacityKgPerHour: machine.capacityKgPerHour,
                    assignedOperator: operatorCtrl.text.trim(),
                  );

                  db.addWorkOrder(newWo);
                  db.updateMachine(machine.copyWith(status: 'ACTIVE', currentWorkOrderId: newWo.workOrderId));

                  // İsteğe bağlı siparişe de ekleyelim ki sevkiyat görebilsin
                  db.addOrUpdateOrder(OrderModel(
                    orderId: orderId,
                    customerId: cust?.customerId ?? 'CARI-MANUEL',
                    customerName: custName,
                    recipeId: recipe?.recipeId ?? 'MANUEL',
                    recipeName: recipe?.name ?? 'Manuel Granül',
                    targetAmountKg: targetKg,
                    status: 'IN_PRODUCTION',
                  ));
                }

                setState(() => _selectedMachineId = machine.id);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${machine.name} hattında üretim başarıyla başlatıldı!')),
                );
              },
              child: const Text('Üretimi Başlat', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    ));
  }

  // Yeni Tartım Ekleme & Lot Oluşturma
  void _showAddWeighingDialog(BuildContext context, DatabaseService db, WorkOrderModel wo, MachineModel machine) {
    final formKey = GlobalKey<FormState>();
    final lotCount = db.lots.where((l) => l.workOrderId == wo.workOrderId).length + 1;
    final now = DateTime.now();
    final defaultLotNo = 'LOT-${now.year}${now.month.toString().padLeft(2, "0")}${now.day.toString().padLeft(2, "0")}-P${lotCount.toString().padLeft(2, "0")}';

    final lotNoCtrl = TextEditingController(text: defaultLotNo);
    final weightCtrl = TextEditingController(text: '1000.0');
    String packageType = 'BIG_BAG';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Row(
            children: [
              Icon(Icons.scale, color: AppColors.successGreen),
              SizedBox(width: 8),
              Text('Yeni Paket Tartımı & Lot Kaydı'),
            ],
          ),
          content: SizedBox(
            width: 480,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Detay Bilgi Kutusu (Müşteri, Sipariş, Ürün açıkça belli!)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131D2E),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('MÜŞTERİ: ${wo.customerName}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                        Text('SİPARİŞ NO: ${wo.orderId} | İŞ EMRİ: ${wo.workOrderId}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                        Text('ÜRÜN / REÇETE: ${wo.recipeName}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                        Text('HAT: ${machine.name} | OPERATÖR: ${wo.assignedOperator}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: lotNoCtrl,
                          decoration: const InputDecoration(labelText: 'Lot Numarası *'),
                          validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: packageType,
                          decoration: const InputDecoration(labelText: 'Ambalaj Türü'),
                          dropdownColor: AppColors.surfaceElevated,
                          items: const [
                            DropdownMenuItem(value: 'BIG_BAG', child: Text('Big-Bag (1000 kg)')),
                            DropdownMenuItem(value: 'BAG_25KG', child: Text('Torba / Çuval (25 kg)')),
                            DropdownMenuItem(value: 'OCTABIN', child: Text('Oktabin (750-1000 kg)')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() {
                                packageType = val;
                                if (val == 'BAG_25KG') weightCtrl.text = '25.0';
                                if (val == 'BIG_BAG') weightCtrl.text = '1000.0';
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: weightCtrl,
                    decoration: const InputDecoration(labelText: 'Kantar Tartım Net Ağırlığı (KG) *'),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) => (v == null || double.tryParse(v) == null) ? 'Geçerli kg giriniz' : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.successGreen),
              onPressed: () {
                if (formKey.currentState?.validate() == true) {
                  final netKg = double.parse(weightCtrl.text.trim());
                  final rec = db.recipes.where((r) => r.recipeId == wo.recipeId).firstOrNull;
                  final recipeTitle = (rec != null && rec.name.trim().isNotEmpty)
                      ? rec.name.trim()
                      : (wo.recipeName.trim().isNotEmpty ? wo.recipeName.trim() : 'Granül Compound');

                  final newLot = LotModel(
                    lotNumber: lotNoCtrl.text.trim(),
                    workOrderId: wo.workOrderId,
                    orderId: wo.orderId,
                    recipeId: wo.recipeId,
                    recipeName: recipeTitle,
                    packageType: packageType,
                    netWeightKg: netKg,
                    createdAt: DateTime.now(),
                    operatorName: wo.assignedOperator,
                    status: 'IN_WAREHOUSE',
                  );

                  db.addLot(newLot);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('${newLot.lotNumber} ($netKg kg) üretildi ve depoya eklendi!')),
                  );
                }
              },
              child: const Text('Tartımı Onayla & Depoya Ekle', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // Fire Bildirimi
  void _showAddWasteDialog(BuildContext context, DatabaseService db, WorkOrderModel wo) {
    final kgCtrl = TextEditingController(text: '25.0');
    String wasteType = 'Kafa Firesi (Start-up)';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('${wo.workOrderId} - Fire Bildir'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: wasteType,
                decoration: const InputDecoration(labelText: 'Fire Türü'),
                dropdownColor: AppColors.surfaceElevated,
                items: const [
                  DropdownMenuItem(value: 'Kafa Firesi (Start-up)', child: Text('Kafa Firesi (Start-up)')),
                  DropdownMenuItem(value: 'Takoz / Elek Tıkanması', child: Text('Takoz / Elek Tıkanması')),
                  DropdownMenuItem(value: 'Renk / Malzeme Geçişi', child: Text('Renk / Malzeme Geçişi')),
                  DropdownMenuItem(value: 'Nem / Gazlı Malzeme', child: Text('Nem / Gazlı Malzeme')),
                ],
                onChanged: (val) {
                  if (val != null) setDialogState(() => wasteType = val);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: kgCtrl,
                decoration: const InputDecoration(labelText: 'Fire Ağırlığı (KG)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
              onPressed: () {
                final fireKg = double.tryParse(kgCtrl.text.trim()) ?? 0.0;
                if (fireKg > 0) {
                  db.updateWorkOrder(wo.copyWith(currentWasteKg: wo.currentWasteKg + fireKg));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('$fireKg kg fire iş emrine kaydedildi.')),
                  );
                }
              },
              child: const Text('Fireyi Kaydet', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // Duruş / Arıza Bildirimi
  void _showDowntimeDialog(BuildContext context, DatabaseService db, WorkOrderModel wo) {
    final reasonCtrl = TextEditingController(text: 'Filtre / Elek Değişimi');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Hat Duruş / Arıza Bildir'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Duruş Nedeni')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.warningOrange),
            onPressed: () {
              db.updateWorkOrder(wo.copyWith(status: 'PAUSED', pauseReason: reasonCtrl.text.trim()));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Hat durduruldu olarak işaretlendi.')),
              );
            },
            child: const Text('Duruşa Al'),
          ),
        ],
      ),
    );
  }
  void _showDeleteMachineConfirmDialog(BuildContext context, DatabaseService db, MachineModel m) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.dangerRed),
            SizedBox(width: 8),
            Text('Üretim Hattını Sil'),
          ],
        ),
        content: Text(
          '${m.name} üretim hattını silmek istediğinize emin misiniz?\n\n'
          'Bu hatta bağlı bekleyen iş emri varsa boşa çıkacaktır.',
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal', style: TextStyle(color: AppColors.textMuted))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () {
              Navigator.pop(ctx);
              db.deleteMachine(m.id);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${m.name} üretim hattı silindi.')),
              );
            },
            child: const Text('Hattı Sil'),
          ),
        ],
      ),
    );
  }

  void _showUnassignWorkOrderConfirmDialog(BuildContext context, DatabaseService db, MachineModel m, WorkOrderModel wo) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.cancel_outlined, color: AppColors.warningOrange),
            SizedBox(width: 8),
            Text('İş Emrini Hattan Kaldır / İptal Et'),
          ],
        ),
        content: Text(
          '${wo.workOrderId} (${wo.recipeName}) iş emrini ${m.name} hattından kaldırmak istiyor musunuz?\n\n'
          '• Ekstruder hattı durdurulacak ve boşa çıkarılacak.\n'
          '• İş emri onaylı üretim havuzuna geri dönecek, doğru hattan tekrar başlatılabilecektir.',
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç', style: TextStyle(color: AppColors.textMuted))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.warningOrange),
            onPressed: () {
              Navigator.pop(ctx);
              db.unassignWorkOrderFromMachine(m.id, wo.workOrderId);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${wo.workOrderId} hattan kaldırıldı ve boşa çıkarıldı.')),
              );
            },
            child: const Text('Hattan Kaldır'),
          ),
        ],
      ),
    );
  }

  void _showDeleteWorkOrderConfirmDialog(BuildContext context, DatabaseService db, WorkOrderModel wo) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.delete_forever, color: AppColors.dangerRed),
            SizedBox(width: 8),
            Text('İş Emrini Kalıcı Olarak Sil'),
          ],
        ),
        content: Text(
          '${wo.workOrderId} (${wo.recipeName}) iş emrini kalıcı olarak silmek istediğinize emin misiniz?\n\n'
          'Bu işlem geri alınamaz.',
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal', style: TextStyle(color: AppColors.textMuted))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () {
              Navigator.pop(ctx);
              db.deleteWorkOrder(wo.workOrderId);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${wo.workOrderId} iş emri silindi.')),
              );
            },
            child: const Text('Kalıcı Olarak Sil'),
          ),
        ],
      ),
    );
  }
}
