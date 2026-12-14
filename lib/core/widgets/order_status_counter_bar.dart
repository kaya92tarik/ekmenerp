import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../utils/formatters.dart';

class OrderStatusCounterBar extends StatelessWidget {
  final double targetKg;
  final double producedKg;
  final double shippedKg;
  final String? statusLabel;

  const OrderStatusCounterBar({
    super.key,
    required this.targetKg,
    required this.producedKg,
    required this.shippedKg,
    this.statusLabel,
  });

  @override
  Widget build(BuildContext context) {
    // Depodaki hazır mamul = Üretilen - Sevk Edilen
    final inWarehouseKg = (producedKg - shippedKg).clamp(0.0, double.infinity);
    // Kalan üretim ihtiyacı = Hedef - Üretilen
    final remainingProductionKg = (targetKg - producedKg).clamp(0.0, double.infinity);

    final producedRatio = targetKg > 0 ? (producedKg / targetKg).clamp(0.0, 1.0) : 0.0;
    final shippedRatio = targetKg > 0 ? (shippedKg / targetKg).clamp(0.0, 1.0) : 0.0;
    final warehouseRatio = targetKg > 0 ? (inWarehouseKg / targetKg).clamp(0.0, 1.0) : 0.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF131C2E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.analytics_outlined, size: 16, color: AppColors.accentCyan),
                  SizedBox(width: 6),
                  Text(
                    'CANLI SİPARİŞ & ÜRETİM SAYAÇ BARI',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              if (statusLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.primaryBlue.withOpacity(0.4)),
                  ),
                  child: Text(
                    statusLabel!,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.accentCyan,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Multi-color Segmented Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 10,
              width: double.infinity,
              color: const Color(0xFF1E293B),
              child: Row(
                children: [
                  // Sevk Edilen (Yeşil)
                  if (shippedRatio > 0)
                    Flexible(
                      flex: (shippedRatio * 1000).toInt(),
                      child: Container(color: AppColors.successGreen),
                    ),
                  // Depoda Hazır Bekleyen (Mavi)
                  if (warehouseRatio > 0)
                    Flexible(
                      flex: (warehouseRatio * 1000).toInt(),
                      child: Container(color: AppColors.primaryBlue),
                    ),
                  // Kalan Üretim İhtiyacı (Koyu Gri / Boş)
                  Flexible(
                    flex: (((1.0 - producedRatio).clamp(0.0, 1.0)) * 1000).toInt(),
                    child: Container(color: const Color(0xFF334155)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 5 Metric Counters in Industrial Grid
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: [
              _buildMetricItem(
                label: 'Hedef Sipariş',
                value: Formatters.formatKg(targetKg),
                color: AppColors.textPrimary,
                icon: Icons.flag_outlined,
              ),
              _buildMetricItem(
                label: 'Üretilen (Toplam)',
                value: Formatters.formatKg(producedKg),
                pct: '${(producedRatio * 100).toStringAsFixed(1)}%',
                color: AppColors.accentCyan,
                icon: Icons.precision_manufacturing_outlined,
              ),
              _buildMetricItem(
                label: 'Sevk Edilen',
                value: Formatters.formatKg(shippedKg),
                pct: '${(shippedRatio * 100).toStringAsFixed(1)}%',
                color: AppColors.successGreen,
                icon: Icons.local_shipping_outlined,
              ),
              _buildMetricItem(
                label: 'Depoda Hazır Mamul',
                value: Formatters.formatKg(inWarehouseKg),
                color: AppColors.primaryBlue,
                icon: Icons.inventory_2_outlined,
              ),
              _buildMetricItem(
                label: 'Kalan Üretim İhtiyacı',
                value: Formatters.formatKg(remainingProductionKg),
                color: remainingProductionKg > 0 ? AppColors.warningOrange : AppColors.textMuted,
                icon: Icons.pending_actions_outlined,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricItem({
    required String label,
    required String value,
    String? pct,
    required Color color,
    required IconData icon,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color.withOpacity(0.8)),
        const SizedBox(width: 4),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
            Row(
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                if (pct != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    '($pct)',
                    style: TextStyle(fontSize: 10, color: color.withOpacity(0.8)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}
