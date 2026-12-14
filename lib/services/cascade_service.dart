import '../models/audit_log_model.dart';
import '../models/lot_model.dart';
import '../models/work_order_model.dart';
import 'database_service.dart';

class CascadeService {
  final DatabaseService db = DatabaseService.instance;

  /// Senaryo 3 Düzeltmesi: Operatörün hatalı/mükerrer tartımını iptal eder.
  /// 1. Lot'u CANCELLED yapar.
  /// 2. İş emrindeki ve siparişteki üretilen kg'ı düşer.
  /// 3. Reçete oranlarına göre düşülen hammadde sarfiyatını depoya iade eder.
  /// 4. Audit Log kaydeder.
  void cancelLot({
    required String lotNumber,
    required String reason,
    String userName = 'Mehmet Usta (Operatör)',
  }) {
    final lotIdx = db.lots.indexWhere((l) => l.lotNumber == lotNumber);
    if (lotIdx == -1) return;

    final lot = db.lots[lotIdx];
    if (lot.isCancelled) return;

    // 1. Lot statüsünü güncelle
    final updatedLot = lot.copyWith(
      status: 'CANCELLED',
      cancellationReason: reason,
    );
    db.updateLot(updatedLot);

    // 2. İş Emrini güncelle
    final woIdx = db.workOrders.indexWhere((w) => w.workOrderId == lot.workOrderId);
    if (woIdx != -1) {
      final wo = db.workOrders[woIdx];
      final newProducedKg = (wo.currentProducedKg - lot.netWeightKg).clamp(0.0, double.infinity);
      final newCapacity = wo.totalActiveHours > 0 ? (newProducedKg / wo.totalActiveHours) : 0.0;
      db.updateWorkOrder(wo.copyWith(
        currentProducedKg: newProducedKg,
        calculatedCapacityKgPerHour: newCapacity,
      ));
    }

    // 3. Sipariş sayaç barını güncelle
    final orderIdx = db.orders.indexWhere((o) => o.orderId == lot.orderId);
    if (orderIdx != -1) {
      final order = db.orders[orderIdx];
      final newProducedKg = (order.producedAmountKg - lot.netWeightKg).clamp(0.0, double.infinity);
      String newStatus = order.status;
      if (newProducedKg == 0 && order.shippedAmountKg == 0) {
        newStatus = 'IN_PRODUCTION';
      }
      db.addOrUpdateOrder(order.copyWith(
        producedAmountKg: newProducedKg,
        status: newStatus,
      ));
    }

    // 4. Sanal hammadde sarfiyatını depoya iade et
    final recipeIdx = db.recipes.indexWhere((r) => r.recipeId == lot.recipeId);
    if (recipeIdx != -1) {
      final recipe = db.recipes[recipeIdx];
      for (final item in recipe.items) {
        final ratio = item.amountKg / recipe.totalBatchKg;
        final returnedKg = lot.netWeightKg * ratio;
        final matIdx = db.rawMaterials.indexWhere((m) => m.materialId == item.materialId);
        if (matIdx != -1) {
          final mat = db.rawMaterials[matIdx];
          db.updateRawMaterialStock(
            materialId: mat.materialId,
            newPhysicalKg: mat.stock.physicalKg + returnedKg,
            reason: 'Hatalı lot ($lotNumber) iptali nedeniyle hammadde iadesi ($returnedKg kg)',
            userName: userName,
          );
        }
      }
    }

    // 5. Audit Log
    db.addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: userName,
      actionType: 'CANCEL_LOT',
      entityType: 'LOT',
      entityId: lotNumber,
      timestamp: DateTime.now(),
      reason: reason,
      payload: {'reverted_kg': lot.netWeightKg, 'order_id': lot.orderId},
    ));
  }

  /// Senaryo 4 Düzeltmesi: İrsaliye iptali ve sevk edilen paletlerin depoya geri alınması.
  /// 1. İrsaliyeyi CANCELLED yapar.
  /// 2. Sevk edilen tüm lotları tekrar IN_WAREHOUSE yapar.
  /// 3. Siparişteki sevk edilen miktar sayacını geri çeker.
  /// 4. Audit Log kaydeder.
  void cancelShipment({
    required String shipmentId,
    required String reason,
    String userName = 'Serkan (Sevkiyat Sorumlusu)',
  }) {
    final sIdx = db.shipments.indexWhere((s) => s.shipmentId == shipmentId);
    if (sIdx == -1) return;

    final shipment = db.shipments[sIdx];
    if (shipment.isCancelled) return;

    // 1. İrsaliye statüsünü güncelle
    final updatedShipment = shipment.copyWith(
      status: 'CANCELLED',
      cancellationReason: reason,
    );
    db.updateShipment(updatedShipment);

    // 2. Sevk edilen lotları tekrar depoya iade et
    for (final lotNo in shipment.selectedLotNumbers) {
      final lIdx = db.lots.indexWhere((l) => l.lotNumber == lotNo);
      if (lIdx != -1) {
        final lot = db.lots[lIdx];
        db.updateLot(lot.copyWith(
          status: 'IN_WAREHOUSE',
          shipmentId: null,
        ));
      }
    }

    // 3. Siparişteki sevk edilen kg'ı geri düş
    final oIdx = db.orders.indexWhere((o) => o.orderId == shipment.orderId);
    if (oIdx != -1) {
      final order = db.orders[oIdx];
      final newShippedKg = (order.shippedAmountKg - shipment.totalKg).clamp(0.0, double.infinity);
      String newStatus = 'PARTIAL_PRODUCED';
      if (newShippedKg > 0) {
        newStatus = 'PARTIAL_SHIPPED';
      }
      db.addOrUpdateOrder(order.copyWith(
        shippedAmountKg: newShippedKg,
        status: newStatus,
      ));
    }

    // 4. Audit Log
    db.addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: userName,
      actionType: 'CANCEL_SHIPMENT',
      entityType: 'SHIPMENT',
      entityId: shipmentId,
      timestamp: DateTime.now(),
      reason: reason,
      payload: {
        'reverted_shipped_kg': shipment.totalKg,
        'lots': shipment.selectedLotNumbers,
      },
    ));
  }

  /// Yeni tartım girişi yapıldığında hammadde stoklarını düşer
  void recordProductionLot({
    required LotModel lot,
    required WorkOrderModel workOrder,
  }) {
    // 1. Lot'u ekle
    db.addLot(lot);

    // 2. İş Emrini güncelle
    final newProducedKg = workOrder.currentProducedKg + lot.netWeightKg;
    final newCapacity = workOrder.totalActiveHours > 0
        ? (newProducedKg / workOrder.totalActiveHours)
        : 600.0;

    db.updateWorkOrder(workOrder.copyWith(
      currentProducedKg: newProducedKg,
      calculatedCapacityKgPerHour: newCapacity,
      status: 'RUNNING',
    ));

    // 3. Siparişi güncelle
    final oIdx = db.orders.indexWhere((o) => o.orderId == workOrder.orderId);
    if (oIdx != -1) {
      final order = db.orders[oIdx];
      final totalOrderProduced = order.producedAmountKg + lot.netWeightKg;
      db.addOrUpdateOrder(order.copyWith(
        producedAmountKg: totalOrderProduced,
        status: totalOrderProduced >= order.targetAmountKg ? 'COMPLETED' : 'PARTIAL_PRODUCED',
      ));
    }

    // 4. Reçetedeki hammaddeleri oransal düş
    final rIdx = db.recipes.indexWhere((r) => r.recipeId == workOrder.recipeId);
    if (rIdx != -1) {
      final recipe = db.recipes[rIdx];
      for (final item in recipe.items) {
        final ratio = item.amountKg / recipe.totalBatchKg;
        final consumedKg = lot.netWeightKg * ratio;
        final mIdx = db.rawMaterials.indexWhere((m) => m.materialId == item.materialId);
        if (mIdx != -1) {
          final mat = db.rawMaterials[mIdx];
          final newPhysical = (mat.stock.physicalKg - consumedKg).clamp(0.0, double.infinity);
          db.updateRawMaterialStock(
            materialId: mat.materialId,
            newPhysicalKg: newPhysical,
            reason: 'İş Emri (${workOrder.workOrderId}) Üretim Tüketimi: Lot ${lot.lotNumber}',
            userName: lot.operatorName,
          );
        }
      }
    }
  }
}
