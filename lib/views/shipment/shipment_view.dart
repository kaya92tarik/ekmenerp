import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../models/shipment_model.dart';
import '../../models/order_model.dart';
import '../../models/lot_model.dart';
import '../../services/database_service.dart';
import '../../services/pdf_service.dart';

class ShipmentView extends StatefulWidget {
  const ShipmentView({super.key});

  @override
  State<ShipmentView> createState() => _ShipmentViewState();
}

class _ShipmentViewState extends State<ShipmentView> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Yeni Sevk Form State
  final Set<String> _selectedLotNumbers = {};
  final Set<String> _selectedOrderIds = {};
  bool _showAllWarehouseLots = false;
  String _lotSearchQuery = '';

  final TextEditingController _plateController = TextEditingController();
  final TextEditingController _driverController = TextEditingController();
  final TextEditingController _shipmentIdController = TextEditingController(
    text: 'IRS-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
  );

  // Geçmiş Sevkler Filtresi
  String _historyCustomerFilter = 'Tümü';
  String _historySearchQuery = '';
  DateTimeRange? _historyDateRange;

  // Mamul Deposu Filtreleri
  String _readyCustomerFilter = 'Tümü';
  DateTimeRange? _readyDateRange;
  String _shippedCustomerFilter = 'Tümü';
  DateTimeRange? _shippedDateRange;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _plateController.dispose();
    _driverController.dispose();
    _shipmentIdController.dispose();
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
              // Header & Tabs
              if (isMobile) ...[
                const Text(
                  'SEVKİYAT VE İRSALİYE YÖNETİMİ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    indicatorColor: AppColors.primaryBlue,
                    labelColor: AppColors.primaryBlue,
                    unselectedLabelColor: AppColors.textSecondary,
                    tabs: const [
                      Tab(text: 'Mamul Deposu'),
                      Tab(text: 'Yeni Sevk / Yükleme'),
                      Tab(text: 'Geçmiş Sevkler'),
                    ],
                  ),
                ),
              ] else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SEVKİYAT VE İRSALİYE YÖNETİMİ',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Sipariş/Müşteri Bazlı Lot Yükleme, Çoklu Yükleme, Geçmiş Sevkler ve İptal/Geri Alma',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    SizedBox(
                      width: 520,
                      child: TabBar(
                        controller: _tabController,
                        indicatorColor: AppColors.primaryBlue,
                        labelColor: AppColors.primaryBlue,
                        unselectedLabelColor: AppColors.textSecondary,
                        tabs: const [
                          Tab(text: 'Mamul Deposu (Hazır/Geçmiş)'),
                          Tab(text: 'Yeni Sevk / Araç Yükleme'),
                          Tab(text: 'Geçmiş Sevkler & İptal'),
                        ],
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),

              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildFinishedGoodsWarehouseTab(db),
                    _buildNewShipmentTab(db),
                    _buildShipmentHistoryTab(db),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // MAMUL DEPOSU (GÜNCEL HAZIR MAMULLER VE GEÇMİŞ SEVKLER)
  Widget _buildFinishedGoodsWarehouseTab(DatabaseService db) {
    final readyLots = db.lots.where((l) => l.isInWarehouse).toList();
    final shippedLots = db.lots.where((l) => l.status == 'SHIPPED').toList();

    final readyTotalKg = readyLots.fold<double>(0.0, (s, l) => s + l.netWeightKg);
    final shippedTotalKg = shippedLots.fold<double>(0.0, (s, l) => s + l.netWeightKg);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Özet İstatistik Kartları
          Row(
            children: [
              Expanded(
                child: DarkCard(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.successGreen.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.warehouse, color: AppColors.successGreen, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('DEPODAKİ HAZIR MAMUL', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                          const SizedBox(height: 2),
                          Text(Formatters.formatKg(readyTotalKg),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.successGreen)),
                          Text('${readyLots.length} Palet / Big-Bag Sevk Bekliyor', style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DarkCard(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.local_shipping, color: AppColors.primaryBlue, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('SEVK EDİLEN TOPLAM MAMUL', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                          const SizedBox(height: 2),
                          Text(Formatters.formatKg(shippedTotalKg),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                          Text('${shippedLots.length} Palet Müşterilere Sevk Edildi', style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 1. GÜNCEL MAMUL DEPOSU (SEVK BEKLEYENLER)
          DarkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.inventory_2, color: AppColors.successGreen, size: 20),
                        SizedBox(width: 8),
                        Text('GÜNCEL MAMUL STOĞU (Depoda Sevk Bekleyen Hazır Lotlar)',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                      ],
                    ),
                    Row(
                      children: [
                        Text('Toplam: ${Formatters.formatKg(readyLots.where((l) {
                          final matchesCust = _readyCustomerFilter == 'Tümü' || l.orderId.contains(_readyCustomerFilter);
                          final matchesDate = _readyDateRange == null ||
                              (!l.createdAt.isBefore(_readyDateRange!.start) &&
                                  !l.createdAt.isAfter(_readyDateRange!.end.add(const Duration(days: 1))));
                          return matchesCust && matchesDate;
                        }).fold<double>(0.0, (s, l) => s + l.netWeightKg))}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen)),
                        const SizedBox(width: 12),
                        AppButton(
                          text: 'Mamul Stok PDF',
                          icon: Icons.picture_as_pdf,
                          variant: ButtonVariant.ghost,
                          height: 28,
                          fontSize: 11,
                          onPressed: () {
                            final filtered = readyLots.where((l) {
                              final matchesCust = _readyCustomerFilter == 'Tümü' || l.orderId.contains(_readyCustomerFilter);
                              final matchesDate = _readyDateRange == null ||
                                  (!l.createdAt.isBefore(_readyDateRange!.start) &&
                                      !l.createdAt.isAfter(_readyDateRange!.end.add(const Duration(days: 1))));
                              return matchesCust && matchesDate;
                            }).toList();
                            PdfService.showPdfPreview('Guncel_Mamul_Stogu', () {
                              return PdfService.generateWarehouseStockPdf(
                                lots: filtered,
                                customerFilter: _readyCustomerFilter,
                                dateRange: _readyDateRange,
                                recipes: db.recipes,
                              );
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Filtreleme Barı
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        value: _readyCustomerFilter,
                        decoration: const InputDecoration(labelText: 'Müşteri / Cari Filtresi', isDense: true),
                        dropdownColor: AppColors.surfaceElevated,
                        items: ['Tümü', ...db.customers.map((c) => c.name).toSet()]
                            .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12))))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _readyCustomerFilter = val);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.date_range, size: 16),
                      label: Text(
                        _readyDateRange == null
                            ? 'Tarih Aralığı Seç'
                            : '${Formatters.formatDate(_readyDateRange!.start)} - ${Formatters.formatDate(_readyDateRange!.end)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () async {
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2030),
                          initialDateRange: _readyDateRange,
                        );
                        if (picked != null) setState(() => _readyDateRange = picked);
                      },
                    ),
                    if (_readyDateRange != null || _readyCustomerFilter != 'Tümü') ...[
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        tooltip: 'Filtreleri Temizle',
                        onPressed: () => setState(() {
                          _readyCustomerFilter = 'Tümü';
                          _readyDateRange = null;
                        }),
                      ),
                    ],
                  ],
                ),
                const Divider(height: 20),

                Builder(builder: (context) {
                  final filtered = readyLots.where((l) {
                    final matchesCust = _readyCustomerFilter == 'Tümü' || l.orderId.contains(_readyCustomerFilter);
                    final matchesDate = _readyDateRange == null ||
                        (!l.createdAt.isBefore(_readyDateRange!.start) &&
                            !l.createdAt.isAfter(_readyDateRange!.end.add(const Duration(days: 1))));
                    return matchesCust && matchesDate;
                  }).toList();

                  if (filtered.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('Filtrelere uygun sevk bekleyen hazır mamul lotu bulunmuyor.', style: TextStyle(color: AppColors.textMuted))),
                    );
                  }

                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('LOT NO')),
                        DataColumn(label: Text('SİPARİŞ NO')),
                        DataColumn(label: Text('ÜRÜN / REÇETE')),
                        DataColumn(label: Text('AMBALAJ')),
                        DataColumn(label: Text('NET KG')),
                        DataColumn(label: Text('ÜRETİM TARİHİ')),
                        DataColumn(label: Text('OPERATÖR')),
                        DataColumn(label: Text('İŞLEMLER')),
                      ],
                      rows: filtered.map((l) {
                        return DataRow(cells: [
                          DataCell(Text(l.lotNumber, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                          DataCell(Text(l.orderId)),
                          DataCell(Text(l.recipeId)),
                          DataCell(Text(l.packageType)),
                          DataCell(Text(Formatters.formatKg(l.netWeightKg), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen))),
                          DataCell(Text(Formatters.formatDateTime(l.createdAt), style: const TextStyle(fontSize: 11))),
                          DataCell(Text(l.operatorName)),
                          DataCell(Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.qr_code_scanner, size: 18, color: AppColors.primaryBlue),
                                tooltip: 'Etiket / Barkod Yazdır',
                                onPressed: () => PdfService.showPdfPreview('Lot_${l.lotNumber}', () => PdfService.generateLotLabelPdf(l)),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                tooltip: 'Lotu Sil (Stoğu İade Et)',
                                onPressed: () => _confirmDeleteLot(context, db, l),
                              ),
                            ],
                          )),
                        ]);
                      }).toList(),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 2. GEÇMİŞ SEVKİYAT HAREKETLERİ (MÜŞTERİYE ÇIKAN LOTLAR)
          DarkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.history, color: AppColors.accentCyan, size: 20),
                        SizedBox(width: 8),
                        Text('GEÇMİŞ SEVK EDİLEN MAMULLER (Müşterilere Çıkan Lotlar)',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                      ],
                    ),
                    Row(
                      children: [
                        Text('Toplam Sevk: ${Formatters.formatKg(shippedLots.where((l) {
                          final matchesCust = _shippedCustomerFilter == 'Tümü' || l.orderId.contains(_shippedCustomerFilter);
                          final matchesDate = _shippedDateRange == null ||
                              (!l.createdAt.isBefore(_shippedDateRange!.start) &&
                                  !l.createdAt.isAfter(_shippedDateRange!.end.add(const Duration(days: 1))));
                          return matchesCust && matchesDate;
                        }).fold<double>(0.0, (s, l) => s + l.netWeightKg))}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                        const SizedBox(width: 12),
                        AppButton(
                          text: 'Geçmiş Sevk PDF',
                          icon: Icons.picture_as_pdf,
                          variant: ButtonVariant.ghost,
                          height: 28,
                          fontSize: 11,
                          onPressed: () {
                            final filtered = shippedLots.where((l) {
                              final matchesCust = _shippedCustomerFilter == 'Tümü' || l.orderId.contains(_shippedCustomerFilter);
                              final matchesDate = _shippedDateRange == null ||
                                  (!l.createdAt.isBefore(_shippedDateRange!.start) &&
                                      !l.createdAt.isAfter(_shippedDateRange!.end.add(const Duration(days: 1))));
                              return matchesCust && matchesDate;
                            }).toList();
                            PdfService.showPdfPreview('Gecmis_Sevk_Mamulleri', () {
                              return PdfService.generateShippedLotsPdf(
                                lots: filtered,
                                customerFilter: _shippedCustomerFilter,
                                dateRange: _shippedDateRange,
                                recipes: db.recipes,
                              );
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Filtreleme Barı
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        value: _shippedCustomerFilter,
                        decoration: const InputDecoration(labelText: 'Müşteri / Cari Filtresi', isDense: true),
                        dropdownColor: AppColors.surfaceElevated,
                        items: ['Tümü', ...db.customers.map((c) => c.name).toSet()]
                            .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12))))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _shippedCustomerFilter = val);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.date_range, size: 16),
                      label: Text(
                        _shippedDateRange == null
                            ? 'Tarih Aralığı Seç'
                            : '${Formatters.formatDate(_shippedDateRange!.start)} - ${Formatters.formatDate(_shippedDateRange!.end)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () async {
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2030),
                          initialDateRange: _shippedDateRange,
                        );
                        if (picked != null) setState(() => _shippedDateRange = picked);
                      },
                    ),
                    if (_shippedDateRange != null || _shippedCustomerFilter != 'Tümü') ...[
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        tooltip: 'Filtreleri Temizle',
                        onPressed: () => setState(() {
                          _shippedCustomerFilter = 'Tümü';
                          _shippedDateRange = null;
                        }),
                      ),
                    ],
                  ],
                ),
                const Divider(height: 20),

                Builder(builder: (context) {
                  final filtered = shippedLots.where((l) {
                    final matchesCust = _shippedCustomerFilter == 'Tümü' || l.orderId.contains(_shippedCustomerFilter);
                    final matchesDate = _shippedDateRange == null ||
                        (!l.createdAt.isBefore(_shippedDateRange!.start) &&
                            !l.createdAt.isAfter(_shippedDateRange!.end.add(const Duration(days: 1))));
                    return matchesCust && matchesDate;
                  }).toList();

                  if (filtered.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('Filtrelere uygun sevk edilmiş mamul lotu bulunmuyor.', style: TextStyle(color: AppColors.textMuted))),
                    );
                  }

                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('LOT NO')),
                        DataColumn(label: Text('İRSALİYE NO')),
                        DataColumn(label: Text('SİPARİŞ NO')),
                        DataColumn(label: Text('ÜRÜN / REÇETE')),
                        DataColumn(label: Text('AMBALAJ')),
                        DataColumn(label: Text('NET KG')),
                        DataColumn(label: Text('DURUM')),
                        DataColumn(label: Text('ETİKET')),
                      ],
                      rows: filtered.map((l) {
                        return DataRow(cells: [
                          DataCell(Text(l.lotNumber, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textSecondary))),
                          DataCell(Text(l.shipmentId ?? '-', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.warningOrange))),
                          DataCell(Text(l.orderId)),
                          DataCell(Text(l.recipeId)),
                          DataCell(Text(l.packageType)),
                          DataCell(Text(Formatters.formatKg(l.netWeightKg), style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: AppColors.primaryBlue.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                            child: const Text('Sevk Edildi', style: TextStyle(fontSize: 10, color: AppColors.accentCyan, fontWeight: FontWeight.bold)),
                          )),
                          DataCell(IconButton(
                            icon: const Icon(Icons.qr_code_scanner, size: 18, color: AppColors.textMuted),
                            tooltip: 'Etiket / Barkod Yazdır',
                            onPressed: () => PdfService.showPdfPreview('Lot_${l.lotNumber}', () => PdfService.generateLotLabelPdf(l)),
                          )),
                        ]);
                      }).toList(),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 1. Yeni Sevk Masası
  Widget _buildNewShipmentTab(DatabaseService db) {
    // Depodaki hazır mamul lotları (Sadece IN_WAREHOUSE olanlar)
    final allAvailableLots = db.lots.where((l) => l.isInWarehouse).toList();

    // Filtreleme: Seçili siparişler varsa veya manuel tümü açıksa
    final displayedLots = allAvailableLots.where((l) {
      final matchesSearch = l.lotNumber.toLowerCase().contains(_lotSearchQuery.toLowerCase()) ||
          l.orderId.toLowerCase().contains(_lotSearchQuery.toLowerCase());

      if (!_showAllWarehouseLots && _selectedOrderIds.isNotEmpty) {
        return matchesSearch && _selectedOrderIds.contains(l.orderId);
      }
      return matchesSearch;
    }).toList();

    final selectedLotsList = allAvailableLots.where((l) => _selectedLotNumbers.contains(l.lotNumber)).toList();
    final selectedTotalKg = selectedLotsList.fold<double>(0.0, (sum, l) => sum + l.netWeightKg);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sipariş & Filtre Seçim Kartı
          DarkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('1. MÜŞTERİ VE SİPARİŞ SEÇİMİ (Çoklu Seçilebilir)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                    Row(
                      children: [
                        const Text('Manuel / Tüm Depo Lotlarını Göster: ', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        Switch(
                          value: _showAllWarehouseLots,
                          activeColor: AppColors.primaryBlue,
                          onChanged: (val) => setState(() => _showAllWarehouseLots = val),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 16),

                if (db.orders.isEmpty)
                  const Text('Sistemde aktif sipariş bulunmuyor.', style: TextStyle(color: AppColors.textMuted, fontSize: 12))
                else ...[
                  const Text('Yüklenecek Siparişleri İşaretleyin:', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: db.orders.where((o) => o.status != 'COMPLETED' || o.inWarehouseKg > 0).map((ord) {
                      final isSelected = _selectedOrderIds.contains(ord.orderId);
                      return FilterChip(
                        selected: isSelected,
                        label: Text(
                          '${ord.customerName} (${ord.orderId}) - ${ord.recipeName} [Depoda: ${Formatters.formatKg(ord.inWarehouseKg)}]',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                        selectedColor: AppColors.primaryBlue,
                        backgroundColor: AppColors.surfaceElevated,
                        onSelected: (val) {
                          setState(() {
                            if (val) {
                              _selectedOrderIds.add(ord.orderId);
                            } else {
                              _selectedOrderIds.remove(ord.orderId);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Lot Seçimi ve Araç Bilgileri
          Builder(
            builder: (ctx) {
              final isMobile = MediaQuery.of(ctx).size.width < 900;
              final availableLotsWidget = _buildAvailableLotsCard(displayedLots, selectedTotalKg);
              final vehicleInfoWidget = _buildVehicleInfoCard(ctx, db, selectedLotsList, selectedTotalKg);

              return isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        availableLotsWidget,
                        const SizedBox(height: 16),
                        vehicleInfoWidget,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Sol: Yüklenebilir Lotlar Tablosu
                        Expanded(
                          flex: 3,
                          child: availableLotsWidget,
                        ),
                        const SizedBox(width: 16),
                        // Sağ: Araç / İrsaliye Bilgileri ve Sevk Tamamlama
                        Expanded(
                          flex: 2,
                          child: vehicleInfoWidget,
                        ),
                      ],
                    );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAvailableLotsCard(List<LotModel> displayedLots, double selectedTotalKg) {
    return DarkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('2. YÜKLENECEK MAMUL LOTLARI (${displayedLots.length} Adet)',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                          Text('Seçilen: ${Formatters.formatKg(selectedTotalKg)} (${_selectedLotNumbers.length} Palet)',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Lot No veya Sipariş No ile filtrele...',
                          prefixIcon: Icon(Icons.search, size: 18),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        onChanged: (val) => setState(() => _lotSearchQuery = val),
                      ),
                      const Divider(height: 16),

                      if (displayedLots.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              _selectedOrderIds.isEmpty && !_showAllWarehouseLots
                                  ? 'Lütfen yukarıdan en az bir sipariş seçin veya "Tüm Depo Lotlarını Göster" anahtarını açın.'
                                  : 'Bu kriterlere uygun depoda hazır mamul lotu bulunmuyor.',
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: displayedLots.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (ctx, i) {
                            final lot = displayedLots[i];
                            final isChecked = _selectedLotNumbers.contains(lot.lotNumber);

                            return CheckboxListTile(
                              value: isChecked,
                              activeColor: AppColors.successGreen,
                              title: Row(
                                children: [
                                  Text(lot.lotNumber, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  const SizedBox(width: 8),
                                  Text('(${lot.orderId})', style: const TextStyle(fontSize: 11, color: AppColors.accentCyan)),
                                ],
                              ),
                              subtitle: Text(
                                'Ambalaj: ${lot.packageType} • Üretim: ${Formatters.formatDateTime(lot.createdAt)}',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                              secondary: Text(
                                Formatters.formatKg(lot.netWeightKg),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                              ),
                              onChanged: (val) {
                                setState(() {
                                  if (val == true) {
                                    _selectedLotNumbers.add(lot.lotNumber);
                                  } else {
                                    _selectedLotNumbers.remove(lot.lotNumber);
                                  }
                                });
                              },
                            );
                          },
                        ),
                    ],
                  ),
                );
  }

  Widget _buildVehicleInfoCard(BuildContext context, DatabaseService db, List<LotModel> selectedLotsList, double selectedTotalKg) {
    return DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('3. SEVKİYAT & ARAÇ BİLGİLERİ',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                      const Divider(height: 16),
                      TextFormField(
                        controller: _shipmentIdController,
                        decoration: const InputDecoration(labelText: 'İrsaliye Belge No *'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _plateController,
                        decoration: const InputDecoration(labelText: 'Kamyon / Tır Plakası *'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _driverController,
                        decoration: const InputDecoration(labelText: 'Şoför Adı Soyadı *'),
                      ),
                      const SizedBox(height: 20),

                      // Özet Kutusu
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131D2E),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Yüklenecek Palet:', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                                Text('${_selectedLotNumbers.length} Adet', style: const TextStyle(fontWeight: FontWeight.bold)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Toplam Sevk Tonajı:', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                                Text(Formatters.formatKg(selectedTotalKg),
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen, fontSize: 15)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // İrsaliye Kes & Tamamla Butonları
                      AppButton(
                        text: 'İrsaliyeyi Onayla ve Sevk Et',
                        icon: Icons.local_shipping,
                        variant: ButtonVariant.success,
                        height: 44,
                        onPressed: () {
                          if (_selectedLotNumbers.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Lütfen yüklenecek en az bir mamul lotu seçin!')),
                            );
                            return;
                          }

                          // İlgili sipariş
                          final firstLot = selectedLotsList.first;
                          final ord = db.orders.where((o) => o.orderId == firstLot.orderId).firstOrNull;

                          final newShipment = ShipmentModel(
                            shipmentId: _shipmentIdController.text.trim(),
                            orderId: ord?.orderId ?? firstLot.orderId,
                            customerId: ord?.customerId ?? 'CARI-SEVK',
                            customerName: ord?.customerName ?? 'Müşteri',
                            plateNumber: _plateController.text.trim(),
                            driverName: _driverController.text.trim(),
                            selectedLotNumbers: _selectedLotNumbers.toList(),
                            totalKg: selectedTotalKg,
                            shipmentDate: DateTime.now(),
                          );

                          db.addShipment(newShipment);
                          setState(() {
                            _selectedLotNumbers.clear();
                            _plateController.clear();
                            _driverController.clear();
                            _shipmentIdController.text =
                                'IRS-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                          });

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('${newShipment.shipmentId} irsaliyesi başarıyla kesildi ve sevk edildi!')),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      AppButton(
                        text: 'İrsaliye Belgesi Yazdır (PDF)',
                        icon: Icons.picture_as_pdf,
                        variant: ButtonVariant.ghost,
                        height: 38,
                        onPressed: () {
                          if (selectedLotsList.isEmpty) return;
                          final firstLot = selectedLotsList.first;
                          final ord = db.orders.where((o) => o.orderId == firstLot.orderId).firstOrNull ??
                              OrderModel(
                                orderId: firstLot.orderId,
                                customerId: 'CARI',
                                customerName: 'Müşteri',
                                recipeId: firstLot.recipeId,
                                recipeName: 'Granül',
                                targetAmountKg: selectedTotalKg,
                              );
                          final tempShip = ShipmentModel(
                            shipmentId: _shipmentIdController.text.trim(),
                            orderId: ord.orderId,
                            customerId: ord.customerId,
                            customerName: ord.customerName,
                            plateNumber: _plateController.text.trim(),
                            driverName: _driverController.text.trim(),
                            selectedLotNumbers: _selectedLotNumbers.toList(),
                            totalKg: selectedTotalKg,
                            shipmentDate: DateTime.now(),
                          );
                          PdfService.showPdfPreview('İrsaliye_${tempShip.shipmentId}', () => PdfService.generateWaybillPdf(tempShip, ord));
                        },
                      ),
                    ],
                  ),
                );
  }

  // 2. Geçmiş Sevkler & İptal / Geri Alma Masası
  Widget _buildShipmentHistoryTab(DatabaseService db) {
    final filteredShipments = db.shipments.where((s) {
      final matchesSearch = s.shipmentId.toLowerCase().contains(_historySearchQuery.toLowerCase()) ||
          s.plateNumber.toLowerCase().contains(_historySearchQuery.toLowerCase()) ||
          s.customerName.toLowerCase().contains(_historySearchQuery.toLowerCase());

      final matchesCustomer = _historyCustomerFilter == 'Tümü' ||
          s.customerName.toLowerCase() == _historyCustomerFilter.toLowerCase();

      bool matchesDate = true;
      if (_historyDateRange != null) {
        final start = DateTime(_historyDateRange!.start.year, _historyDateRange!.start.month, _historyDateRange!.start.day);
        final end = DateTime(_historyDateRange!.end.year, _historyDateRange!.end.month, _historyDateRange!.end.day, 23, 59, 59);
        matchesDate = s.shipmentDate.isAfter(start.subtract(const Duration(seconds: 1))) &&
            s.shipmentDate.isBefore(end.add(const Duration(seconds: 1)));
      }

      return matchesSearch && matchesCustomer && matchesDate;
    }).toList();

    return Column(
      children: [
        // Filtre Barı
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'İrsaliye no, plaka veya müşteri ara...',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
                onChanged: (val) => setState(() => _historySearchQuery = val),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.date_range, size: 16),
              label: Text(
                _historyDateRange == null
                    ? 'Tarih Aralığı Seç'
                    : '${Formatters.formatDate(_historyDateRange!.start)} - ${Formatters.formatDate(_historyDateRange!.end)}',
                style: const TextStyle(fontSize: 12),
              ),
              onPressed: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                  initialDateRange: _historyDateRange,
                );
                if (picked != null) {
                  setState(() => _historyDateRange = picked);
                }
              },
            ),
            if (_historyDateRange != null)
              IconButton(
                icon: const Icon(Icons.close, size: 16, color: AppColors.textMuted),
                tooltip: 'Tarih Filtresini Temizle',
                onPressed: () => setState(() => _historyDateRange = null),
              ),
            const SizedBox(width: 12),
            DropdownButton<String>(
              value: _historyCustomerFilter,
              dropdownColor: AppColors.surfaceElevated,
              items: ['Tümü', ...db.shipments.map((s) => s.customerName).toSet()]
                  .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12))))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _historyCustomerFilter = val);
              },
            ),
          ],
        ),
        const SizedBox(height: 16),

        // İrsaliyeler Tablosu
        Expanded(
          child: DarkCard(
            padding: EdgeInsets.zero,
            child: filteredShipments.isEmpty
                ? const Center(child: Text('Henüz sevk edilmiş irsaliye kaydı bulunmuyor.', style: TextStyle(color: AppColors.textMuted)))
                : SingleChildScrollView(
                    child: DataTable(
                      columns: const [
                        DataColumn(label: Text('İRSALİYE NO')),
                        DataColumn(label: Text('MÜŞTERİ')),
                        DataColumn(label: Text('TARİH')),
                        DataColumn(label: Text('ARAÇ / PLAKA')),
                        DataColumn(label: Text('SEVK TONAJI')),
                        DataColumn(label: Text('DURUM')),
                        DataColumn(label: Text('İŞLEM')),
                      ],
                      rows: filteredShipments.map((ship) {
                        final isCancelled = ship.isCancelled;

                        return DataRow(
                          cells: [
                            DataCell(Text(ship.shipmentId, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                            DataCell(Text(ship.customerName)),
                            DataCell(Text(Formatters.formatDateTime(ship.shipmentDate), style: const TextStyle(fontSize: 11))),
                            DataCell(Text('${ship.plateNumber} (${ship.driverName})')),
                            DataCell(Text('${Formatters.formatKg(ship.totalKg)} (${ship.selectedLotNumbers.length} Lot)')),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isCancelled
                                      ? AppColors.dangerRed.withOpacity(0.15)
                                      : AppColors.successGreen.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isCancelled ? 'İPTAL / GERİ ALINDI' : 'SEVK EDİLDİ',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isCancelled ? AppColors.dangerRed : AppColors.successGreen,
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.picture_as_pdf, size: 18, color: AppColors.primaryBlue),
                                    tooltip: 'İrsaliye Yazdır',
                                    onPressed: () {
                                      final ord = db.orders.where((o) => o.orderId == ship.orderId).firstOrNull ??
                                          OrderModel(
                                            orderId: ship.orderId,
                                            customerId: ship.customerId,
                                            customerName: ship.customerName,
                                            recipeId: 'REC',
                                            recipeName: 'Granül',
                                            targetAmountKg: ship.totalKg,
                                          );
                                      PdfService.showPdfPreview('İrsaliye_${ship.shipmentId}', () => PdfService.generateWaybillPdf(ship, ord));
                                    },
                                  ),
                                  if (!isCancelled)
                                    IconButton(
                                      icon: const Icon(Icons.undo, size: 18, color: AppColors.warningOrange),
                                      tooltip: 'İşlemi Geri Al (Sevkiyatı İptal Et ve Lotları Depoya İade Et)',
                                      onPressed: () => _confirmRevertShipment(context, db, ship),
                                    ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                    tooltip: 'İrsaliyeyi Kalıcı Olarak Sil',
                                    onPressed: () => _confirmDeleteShipment(context, db, ship),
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
      ],
    );
  }

  // Lot Silme Onay Modalı
  void _confirmDeleteLot(BuildContext context, DatabaseService db, LotModel lot) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.delete_forever, color: AppColors.dangerRed),
            SizedBox(width: 8),
            Text('Lotu Kalıcı Olarak Sil'),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${lot.lotNumber} numaralı mamul lotu (${Formatters.formatKg(lot.netWeightKg)}) kalıcı olarak silinecektir.\n\nHarcanan reçete hammaddeleri otomatik olarak hammadde stoğuna iade edilecek ve iş emri/sipariş üretim tonajı güncellenecektir.',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () {
              db.deleteLot(lot.lotNumber);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${lot.lotNumber} lotu silindi ve hammaddeler iade edildi.')),
              );
            },
            child: const Text('Kalıcı Olarak Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // İrsaliye Kalıcı Silme Onay Modalı
  void _confirmDeleteShipment(BuildContext context, DatabaseService db, ShipmentModel ship) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.delete_forever, color: AppColors.dangerRed),
            SizedBox(width: 8),
            Text('İrsaliyeyi Kalıcı Olarak Sil'),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${ship.shipmentId} numaralı irsaliye kaydı sistemden kalıcı olarak silinecektir.\n\nİçindeki ${ship.selectedLotNumbers.length} adet mamul lotu (${Formatters.formatKg(ship.totalKg)}) depoya tekrar hazır mamul olarak açılacak ve cari hareket kaydı silinecektir.',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () {
              db.deleteShipment(ship.shipmentId);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${ship.shipmentId} irsaliyesi kalıcı olarak silindi.')),
              );
            },
            child: const Text('Kalıcı Olarak Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Sevkiyatı Geri Alma / İptal Onay Modalı
  void _confirmRevertShipment(BuildContext context, DatabaseService db, ShipmentModel ship) {
    final reasonCtrl = TextEditingController(text: 'Yanlış sevk kaydı / müşteri talebi');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.warning, color: AppColors.dangerRed),
            SizedBox(width: 8),
            Text('Sevkiyatı Geri Al / İptal Et'),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${ship.shipmentId} numaralı irsaliye iptal edilecek. İçindeki ${ship.selectedLotNumbers.length} adet mamul lotu (${Formatters.formatKg(ship.totalKg)}) depoya tekrar hazır olarak iade edilecek ve sipariş sevk miktarı düşürülecektir.',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(labelText: 'İptal / Geri Alma Gerekçesi *'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () {
              db.revertShipment(ship.shipmentId, reason: reasonCtrl.text.trim());
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${ship.shipmentId} geri alındı! Lotlar depoya iade edildi.')),
              );
            },
            child: const Text('İşlemi Geri Al', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
