import 'package:intl/intl.dart';

class LotGenerator {
  /// Üretilen çuval veya palet için benzersiz lot barkod kodu üretir.
  /// Format: [workOrderId]-[GGAA]-[PXX]
  /// Örnek: IE1044-0410-P01
  static String generate({
    required String workOrderId,
    required int packageIndex,
    DateTime? date,
  }) {
    final now = date ?? DateTime.now();
    final dayMonth = DateFormat('ddMM').format(now);
    final cleanWorkOrderId = workOrderId.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final packageCode = 'P${packageIndex.toString().padLeft(2, '0')}';
    return '$cleanWorkOrderId-$dayMonth-$packageCode';
  }
}
