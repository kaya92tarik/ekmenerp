import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/order_status_counter_bar.dart';
import '../../services/database_service.dart';
import '../../services/auth_service.dart';
import '../../models/user_model.dart';
import '../../models/machine_model.dart';
import '../../models/work_order_model.dart';
import '../../models/raw_material_model.dart';

class DashboardView extends StatelessWidget {
  final Function(int) onNavigate;

  const DashboardView({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;
    final currentUser = AuthService.instance.currentUser;
    final hasRawMaterialsAccess = currentUser?.hasAccess('raw_materials') ?? false;
    final hasProductionAccess = currentUser?.hasAccess('production') ?? false;
    final hasShipmentAccess = currentUser?.hasAccess('shipment') ?? false;
    final hasSalesAccess = currentUser?.hasAccess('sales') ?? false;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        final order = db.orders.isNotEmpty ? db.orders.first : null;
        final wo = db.workOrders.isNotEmpty ? db.workOrders.first : null;
        final machine = db.machines.isNotEmpty ? db.machines.first : null;

        // Hesaplamalar
        final totalStockKg = db.rawMaterials.fold<double>(
          0.0,
          (sum, m) => sum + m.stock.physicalKg,
        );
        final shortageMaterials = db.getMaterialsWithShortage();
        final shortageCount = shortageMaterials.length;

        final isMobile = MediaQuery.of(context).size.width < 900;

        return SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header & Quick Currencies Bar
              _buildHeaderWithCurrencies(context, db, isMobile, currentUser),
              const SizedBox(height: 20),

              // Operational Stats Cards
              if (isMobile)
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: (MediaQuery.of(context).size.width - 36) / 2,
                      child: _buildMetricCard(
                        title: 'Fiziki Stok',
                        value: Formatters.formatTon(totalStockKg),
                        subtitle: '${db.rawMaterials.length} Kalem',
                        icon: Icons.inventory_2_outlined,
                        color: AppColors.accentCyan,
                        isPermitted: hasRawMaterialsAccess,
                        onTap: () => onNavigate(2),
                      ),
                    ),
                    SizedBox(
                      width: (MediaQuery.of(context).size.width - 36) / 2,
                      child: _buildMetricCard(
                        title: 'Kritik Stok (MRP)',
                        value: shortageCount > 0 ? '$shortageCount Hammadde Eksik' : 'Stoklar Yeterli',
                        subtitle: shortageCount > 0 ? '$shortageCount hammadde açıkta (Detay)' : 'Sipariş açığı yok',
                        icon: Icons.assignment_late_outlined,
                        color: shortageCount > 0 ? AppColors.warningOrange : AppColors.successGreen,
                        isPermitted: hasRawMaterialsAccess,
                        onTap: () => _showDashboardOrderShortageDialog(context, db, shortageMaterials),
                      ),
                    ),
                    SizedBox(
                      width: (MediaQuery.of(context).size.width - 36) / 2,
                      child: _buildMetricCard(
                        title: 'Hat Kapasitesi',
                        value: '${wo?.calculatedCapacityKgPerHour.toStringAsFixed(1) ?? machine?.capacityKgPerHour.toStringAsFixed(1) ?? "0.0"} kg/s',
                        subtitle: wo != null ? '${wo.lineId} (${wo.status})' : (machine?.name ?? 'Hat Beklemede'),
                        icon: Icons.speed_outlined,
                        color: AppColors.primaryBlue,
                        isPermitted: hasProductionAccess,
                        onTap: () => onNavigate(5),
                      ),
                    ),
                    SizedBox(
                      width: (MediaQuery.of(context).size.width - 36) / 2,
                      child: _buildMetricCard(
                        title: 'Sevk Tonajı',
                        value: Formatters.formatTon(order?.shippedAmountKg ?? 0),
                        subtitle: (order != null && order.shippedAmountKg > 0)
                            ? '${Formatters.formatKg(order.shippedAmountKg)} sevk'
                            : 'Bekleyen yok',
                        icon: Icons.local_shipping_outlined,
                        color: AppColors.successGreen,
                        isPermitted: hasShipmentAccess,
                        onTap: () => onNavigate(6),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Fiziki Hammadde Stoğu',
                        value: Formatters.formatTon(totalStockKg),
                        subtitle: '${db.rawMaterials.length} Farklı Kalem Depoda',
                        icon: Icons.inventory_2_outlined,
                        color: AppColors.accentCyan,
                        isPermitted: hasRawMaterialsAccess,
                        onTap: () => onNavigate(2), // Hammadde
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Sipariş Kritik Stok (MRP)',
                        value: shortageCount > 0 ? '$shortageCount Hammadde Eksik' : 'Stoklar Yeterli',
                        subtitle: shortageCount > 0 ? 'Siparişler için açık var (Detay için tıkla)' : 'Tüm sipariş formülasyonları karşılanıyor',
                        icon: Icons.assignment_late_outlined,
                        color: shortageCount > 0 ? AppColors.warningOrange : AppColors.successGreen,
                        isPermitted: hasRawMaterialsAccess,
                        onTap: () => _showDashboardOrderShortageDialog(context, db, shortageMaterials),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Aktif Hat Kapasitesi',
                        value: '${wo?.calculatedCapacityKgPerHour.toStringAsFixed(1) ?? machine?.capacityKgPerHour.toStringAsFixed(1) ?? "0.0"} kg/saat',
                        subtitle: wo != null ? '${wo.lineId} (${wo.status})' : (machine?.name ?? 'Hat Beklemede'),
                        icon: Icons.speed_outlined,
                        color: AppColors.primaryBlue,
                        isPermitted: hasProductionAccess,
                        onTap: () => onNavigate(5), // Üretim Saha
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildMetricCard(
                        title: 'Sevk Edilen Tonaj',
                        value: Formatters.formatTon(order?.shippedAmountKg ?? 0),
                        subtitle: (order != null && order.shippedAmountKg > 0)
                            ? '${Formatters.formatKg(order.shippedAmountKg)} sevk edildi'
                            : 'Bekleyen sevkiyat yok',
                        icon: Icons.local_shipping_outlined,
                        color: AppColors.successGreen,
                        isPermitted: hasShipmentAccess,
                        onTap: () => onNavigate(6), // Sevkiyat
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 24),

              // Live Order Status Counter Bar (Öncelikli Sipariş)
              if (order != null) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ÖNCELİKLİ CANLI SİPARİŞ TAKİBİ: ${order.customerName} (${order.orderId})',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (hasSalesAccess)
                      TextButton.icon(
                        icon: const Icon(Icons.arrow_forward, size: 14),
                        label: const Text('Siparişe Git', style: TextStyle(fontSize: 12, color: AppColors.accentCyan)),
                        onPressed: () => onNavigate(4), // Satış / Sipariş
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                OrderStatusCounterBar(
                  targetKg: order.targetAmountKg,
                  producedKg: order.producedAmountKg,
                  shippedKg: order.shippedAmountKg,
                  statusLabel: order.status,
                ),
                const SizedBox(height: 24),
              ],

              // Two Columns / Stacked on Mobile: Production Line & Recent Audit Logs
              if (isMobile)
                Column(
                  children: [
                    DarkCard(
                      child: _buildMachineStatusContent(machine, wo, hasProductionAccess),
                    ),
                    const SizedBox(height: 16),
                    DarkCard(
                      child: _buildAuditLogsContent(db),
                    ),
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left: Active Production Machine Status
                    Expanded(
                      flex: 3,
                      child: DarkCard(
                        child: _buildMachineStatusContent(machine, wo, hasProductionAccess),
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Right: Live Audit Log & System Activity
                    Expanded(
                      flex: 2,
                      child: DarkCard(
                        child: _buildAuditLogsContent(db),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMachineStatusContent(MachineModel? machine, WorkOrderModel? wo, bool hasProductionAccess) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.precision_manufacturing, color: AppColors.primaryBlue),
                const SizedBox(width: 8),
                Text(
                  machine?.name.toUpperCase() ?? 'EKSTRÜDER HATTI',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: (wo != null && wo.status == 'RUNNING'
                        ? AppColors.successGreen
                        : AppColors.warningOrange)
                    .withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: wo != null && wo.status == 'RUNNING'
                      ? AppColors.successGreen
                      : AppColors.warningOrange,
                ),
              ),
              child: Text(
                wo?.status ?? 'BEKLEMEDE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: wo != null && wo.status == 'RUNNING'
                      ? AppColors.successGreen
                      : AppColors.warningOrange,
                ),
              ),
            ),
          ],
        ),
        const Divider(height: 24),
        _buildLineInfoRow('Aktif İş Emri:', '${wo?.workOrderId ?? '-'} (${wo?.customerName ?? '-'})'),
        _buildLineInfoRow('Üretilen Reçete:', wo?.recipeName ?? '-'),
        _buildLineInfoRow('Hedef Miktar:', Formatters.formatKg(wo?.assignedTargetKg ?? 0)),
        _buildLineInfoRow('Mevcut Üretim:', Formatters.formatKg(wo?.currentProducedKg ?? 0)),
        _buildLineInfoRow('Fire:', '${wo?.currentWasteKg ?? 0} kg'),
        _buildLineInfoRow('Sorumlu Operatör:', wo?.assignedOperator ?? '-'),
        if (hasProductionAccess) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.precision_manufacturing, size: 16),
                  label: const Text('Üretim Masasını Aç'),
                  onPressed: () => onNavigate(5),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildAuditLogsContent(DatabaseService db) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.history, color: AppColors.accentCyan),
            SizedBox(width: 8),
            Text(
              'DENETİM İZİ & CANLI HAREKETLER',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
        const Divider(height: 24),
        if (db.auditLogs.isEmpty)
          const Text('Henüz işlem kaydı yok.', style: TextStyle(color: AppColors.textMuted))
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: db.auditLogs.take(5).length,
            separatorBuilder: (_, __) => const Divider(height: 16),
            itemBuilder: (ctx, i) {
              final log = db.auditLogs[i];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        log.actionType,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: log.actionType.contains('CANCEL') || log.actionType.contains('DELETE')
                              ? AppColors.dangerRed
                              : AppColors.accentCyan,
                        ),
                      ),
                      Text(
                        Formatters.formatDateTime(log.timestamp),
                        style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    log.reason.isNotEmpty ? log.reason : '${log.entityType}: ${log.entityId}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                  Text(
                    'Yapan: ${log.userName}',
                    style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _buildHeaderWithCurrencies(BuildContext context, DatabaseService db, bool isMobile, [UserModel? currentUser]) {
    final canEditCurrencies = currentUser?.role == 'YÖNETİCİ' || (currentUser?.hasAccess('finance') ?? false);

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'EKMEN ERP',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
              color: AppColors.textPrimary,
            ),
          ),
          const Text(
            'PVC Granül Compound - Canlı Fabrika Yönetimi',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF131C2E),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.currency_exchange, size: 14, color: db.isCurrencyLive ? AppColors.successGreen : AppColors.accentCyan),
                  const SizedBox(width: 6),
                  _buildCurrencyPill('USD Alış', db.usdTryBuy.toStringAsFixed(2)),
                  const SizedBox(width: 8),
                  _buildCurrencyPill('USD Satış', db.usdTrySell.toStringAsFixed(2)),
                  const SizedBox(width: 8),
                  _buildCurrencyPill('EUR Satış', db.eurTrySell.toStringAsFixed(2)),
                  const SizedBox(width: 8),
                  _buildCurrencyPill('EUR/USD', db.eurUsd.toStringAsFixed(3)),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 14, color: AppColors.accentCyan),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: 'Yenile',
                    onPressed: () async {
                      await db.fetchLiveCurrencies();
                    },
                  ),
                  if (canEditCurrencies) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.edit, size: 14, color: AppColors.textMuted),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: 'Düzenle',
                      onPressed: () => _showManualCurrencyDialog(context, db),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'EKMEN PVC GRANÜL COMPOUND ERP',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Canlı Fabrika Yönetimi, Hat Performansı & Finans Masası',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        // Canlı Döviz Masası
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF131C2E),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Icon(Icons.currency_exchange, size: 16, color: db.isCurrencyLive ? AppColors.successGreen : AppColors.accentCyan),
              const SizedBox(width: 8),
              _buildCurrencyPill('USD/TL Alış', db.usdTryBuy.toStringAsFixed(2)),
              const SizedBox(width: 10),
              _buildCurrencyPill('USD/TL Satış', db.usdTrySell.toStringAsFixed(2)),
              const SizedBox(width: 10),
              _buildCurrencyPill('EUR/TL Satış', db.eurTrySell.toStringAsFixed(2)),
              const SizedBox(width: 10),
              _buildCurrencyPill('EUR/USD', db.eurUsd.toStringAsFixed(3)),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.refresh, size: 16, color: AppColors.accentCyan),
                tooltip: 'Canlı Kurları Yenile',
                onPressed: () async {
                  await db.fetchLiveCurrencies();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Döviz kurları canlı piyasadan güncellendi.')),
                    );
                  }
                },
              ),
              if (canEditCurrencies) ...[
                IconButton(
                  icon: const Icon(Icons.edit, size: 14, color: AppColors.textMuted),
                  tooltip: 'Kurları Manuel Düzenle',
                  onPressed: () => _showManualCurrencyDialog(context, db),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _showManualCurrencyDialog(BuildContext context, DatabaseService db) {
    final usdBuyCtrl = TextEditingController(text: db.usdTryBuy.toStringAsFixed(2));
    final usdSellCtrl = TextEditingController(text: db.usdTrySell.toStringAsFixed(2));
    final eurBuyCtrl = TextEditingController(text: db.eurTryBuy.toStringAsFixed(2));
    final eurSellCtrl = TextEditingController(text: db.eurTrySell.toStringAsFixed(2));
    final eurUsdCtrl = TextEditingController(text: db.eurUsd.toStringAsFixed(4));

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Döviz Kurlarını Manuel Güncelle'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: usdBuyCtrl, decoration: const InputDecoration(labelText: 'USD/TRY Alış')),
              const SizedBox(height: 8),
              TextField(controller: usdSellCtrl, decoration: const InputDecoration(labelText: 'USD/TRY Satış')),
              const SizedBox(height: 8),
              TextField(controller: eurBuyCtrl, decoration: const InputDecoration(labelText: 'EUR/TRY Alış')),
              const SizedBox(height: 8),
              TextField(controller: eurSellCtrl, decoration: const InputDecoration(labelText: 'EUR/TRY Satış')),
              const SizedBox(height: 8),
              TextField(controller: eurUsdCtrl, decoration: const InputDecoration(labelText: 'EUR/USD Parite')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              db.setManualCurrencies(
                usdBuy: double.tryParse(usdBuyCtrl.text) ?? db.usdTryBuy,
                usdSell: double.tryParse(usdSellCtrl.text) ?? db.usdTrySell,
                eurBuy: double.tryParse(eurBuyCtrl.text) ?? db.eurTryBuy,
                eurSell: double.tryParse(eurSellCtrl.text) ?? db.eurTrySell,
                eurUsdRatio: double.tryParse(eurUsdCtrl.text) ?? db.eurUsd,
              );
              Navigator.pop(ctx);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrencyPill(String label, String val) {
    return Row(
      children: [
        Text('$label: ', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
        Text(val, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
    bool isPermitted = true,
  }) {
    return DarkCard(
      onTap: isPermitted ? onTap : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 12,
                          color: isPermitted ? AppColors.textSecondary : AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!isPermitted) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.lock, size: 12, color: AppColors.textMuted),
                    ],
                  ],
                ),
              ),
              Icon(icon, size: 18, color: isPermitted ? color : AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: isPermitted ? color : AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          Text(
            isPermitted ? subtitle : 'Erişim Yetkisi Yok',
            style: TextStyle(
              fontSize: 11,
              color: isPermitted ? AppColors.textMuted : AppColors.dangerRed.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLineInfoRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          Text(val, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  void _showDashboardOrderShortageDialog(
    BuildContext context,
    DatabaseService db,
    List<RawMaterialModel> shortages,
  ) {
    final isMobile = MediaQuery.of(context).size.width < 750;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.assignment_late_outlined, color: AppColors.warningOrange),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Sipariş Hammadde İhtiyaç & Açık Tablosu (MRP)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: isMobile ? double.infinity : 680,
          child: shortages.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_outline, size: 48, color: AppColors.successGreen),
                      SizedBox(height: 12),
                      Text(
                        'Tüm Siparişlerin Hammadde Stoğu Yeterli!',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.successGreen),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Mevcut onaylı ve üretimdeki siparişlerin formülasyon ihtiyaçları depodaki fiziki stoklar tarafından eksiksiz karşılanmaktadır.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.warningOrange.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.warningOrange.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, color: AppColors.warningOrange, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Aşağıdaki ${shortages.length} hammadde, siparişi alınmış formülasyonları üretmek için yetersizdir. Üretimin aksamaması için acil tedarik gereklidir.',
                                style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...shortages.map((mat) {
                        final shortageKg = db.getMaterialShortageKg(mat);
                        final details = db.getMaterialShortageDetails(mat.materialId);
                        final totalReqKg = details.fold<double>(0.0, (sum, d) => sum + (d['required_mat_kg'] as double? ?? 0.0));

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      mat.name,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.accentCyan),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.dangerRed.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'Eksik: ${Formatters.formatKg(shortageKg)}',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.dangerRed),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Mevcut Depo: ${Formatters.formatKg(mat.stock.physicalKg)} (Serbest: ${Formatters.formatKg(mat.stock.netAvailableKg)})',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                  ),
                                  Text(
                                    'Sipariş İhtiyacı: ${Formatters.formatKg(totalReqKg > 0 ? totalReqKg : (mat.stock.netAvailableKg + shortageKg))}',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.warningOrange),
                                  ),
                                ],
                              ),
                              if (details.isNotEmpty) ...[
                                const Divider(height: 14),
                                const Text('Bu Hammaddeyi Bekleyen Siparişler:', style: TextStyle(fontSize: 10, color: AppColors.textMuted, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 4),
                                ...details.map((d) => Padding(
                                      padding: const EdgeInsets.only(bottom: 2),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('• ${d['customer_name']} (${d['order_id']})', style: const TextStyle(fontSize: 11)),
                                          Text('${Formatters.formatKg(d['required_mat_kg'] as double? ?? 0.0)} gerek', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                        ],
                                      ),
                                    )),
                              ],
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat')),
          ElevatedButton.icon(
            icon: const Icon(Icons.inventory_2_outlined, size: 16),
            label: const Text('Hammadde Sayfasına Git'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              Navigator.pop(ctx);
              onNavigate(2);
            },
          ),
        ],
      ),
    );
  }
}
