import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../models/stock_count_model.dart';
import '../../services/database_service.dart';
import '../../services/auth_service.dart';
import '../../services/pdf_service.dart';

class ReportsView extends StatefulWidget {
  const ReportsView({super.key});

  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  // Seçili Rapor: null (Ana Menü), 'WORK_ORDERS', 'STOCK_COUNT'
  String? _selectedReport;

  // İş Emri Raporu Filtreleri
  String _woSearchQuery = '';
  String _woCustomerFilter = 'Tümü';
  DateTimeRange? _woDateRange;

  // Sayım Raporu Filtreleri
  String _countSearchQuery = '';

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;
    final isMobile = MediaQuery.of(context).size.width < 900;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        final workOrders = db.workOrders;
        final stockCounts = db.stockCounts;

        return Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: _selectedReport == null
              ? _buildReportSelectionMenu(context, db)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Üst Bar & Menüye Dönüş
                    if (isMobile) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          AppButton(
                            text: '← Menüye Dön',
                            icon: Icons.arrow_back,
                            variant: ButtonVariant.secondary,
                            height: 34,
                            fontSize: 12,
                            onPressed: () => setState(() => _selectedReport = null),
                          ),
                          Text(
                            _selectedReport == 'WORK_ORDERS' ? 'İŞ EMRİ RAPORU' : 'SAYIM RAPORU',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              text: 'İş Emri (${workOrders.length})',
                              icon: Icons.precision_manufacturing,
                              variant: _selectedReport == 'WORK_ORDERS' ? ButtonVariant.primary : ButtonVariant.ghost,
                              height: 32,
                              fontSize: 11,
                              onPressed: () => setState(() => _selectedReport = 'WORK_ORDERS'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: AppButton(
                              text: 'Depo Sayım (${stockCounts.length})',
                              icon: Icons.fact_check_outlined,
                              variant: _selectedReport == 'STOCK_COUNT' ? ButtonVariant.primary : ButtonVariant.ghost,
                              height: 32,
                              fontSize: 11,
                              onPressed: () => setState(() => _selectedReport = 'STOCK_COUNT'),
                            ),
                          ),
                        ],
                      ),
                    ] else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              AppButton(
                                text: '← Raporlar Menüsüne Dön',
                                icon: Icons.arrow_back,
                                variant: ButtonVariant.secondary,
                                height: 34,
                                fontSize: 12,
                                onPressed: () => setState(() => _selectedReport = null),
                              ),
                              const SizedBox(width: 16),
                              Text(
                                _selectedReport == 'WORK_ORDERS'
                                    ? 'İŞ EMRİ VE ÜRETİM İZLENEBİLİRLİK RAPORU'
                                    : 'DEPO SAYIM VE DÖNEM MUTABAKAT RAPORLARI',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              AppButton(
                                text: 'İş Emri Raporu (${workOrders.length})',
                                icon: Icons.precision_manufacturing,
                                variant: _selectedReport == 'WORK_ORDERS' ? ButtonVariant.primary : ButtonVariant.ghost,
                                height: 32,
                                fontSize: 11,
                                onPressed: () => setState(() => _selectedReport = 'WORK_ORDERS'),
                              ),
                              const SizedBox(width: 8),
                              AppButton(
                                text: 'Depo Sayım Raporu (${stockCounts.length})',
                                icon: Icons.fact_check_outlined,
                                variant: _selectedReport == 'STOCK_COUNT' ? ButtonVariant.primary : ButtonVariant.ghost,
                                height: 32,
                                fontSize: 11,
                                onPressed: () => setState(() => _selectedReport = 'STOCK_COUNT'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    const Divider(height: 24),

                    Expanded(
                      child: _selectedReport == 'WORK_ORDERS'
                          ? _buildWorkOrderReportTab(db)
                          : _buildStockCountReportTab(context, db),
                    ),
                  ],
                ),
        );
      },
    );
  }

  // ==========================================
  // RAPOR SEÇİM MENÜSÜ (GİRİŞ MERKEZİ)
  // ==========================================
  Widget _buildReportSelectionMenu(BuildContext context, DatabaseService db) {
    final workOrders = db.workOrders;
    final stockCounts = db.stockCounts;
    final isMobile = MediaQuery.of(context).size.width < 900;

    final card1 = DarkCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.accentCyan.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.precision_manufacturing, color: AppColors.accentCyan, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('İŞ EMRİ & ÜRETİM RAPORU',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text('Kayıtlı ${workOrders.length} İş Emri Dökümü',
                        style: const TextStyle(fontSize: 11, color: AppColors.accentCyan)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            '• Sipariş ve iş emirleri, hedef ve gerçekleşen üretim kg miktarları\n'
            '• Üretilen tüm mamul lotlarının listesi, net kg ve ambalaj tipleri\n'
            '• Operatör ve makine hattı bazında fire oranları ve verimlilik\n'
            '• Tarih aralığı ve müşteri filtreleme ile toplu PDF rapor dökümü',
            style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              text: 'İş Emri & Üretim Raporuna Gir →',
              icon: Icons.arrow_forward,
              variant: ButtonVariant.primary,
              height: 42,
              fontSize: 13,
              onPressed: () => setState(() => _selectedReport = 'WORK_ORDERS'),
            ),
          ),
        ],
      ),
    );

    final card2 = DarkCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.successGreen.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.fact_check_outlined, color: AppColors.successGreen, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('DEPO SAYIM & MUTABAKAT RAPORU',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text('Kayıtlı ${stockCounts.length} Sayım Oturumu',
                        style: const TextStyle(fontSize: 11, color: AppColors.successGreen)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            '• İki sayım arası dönem filtresi ve dönem içi hareket analizi\n'
            '• Hammadde Mutabakat Formülü: [Önceki Stok + Mal Kabul - Sarfiyat]\n'
            '• Teorik Olması Gereken Stok vs Fiziki Reel Sayım Farkı\n'
            '• Dönem içi mal kabul irsaliyeleri ve üretilen mamul lotları dökümü\n'
            '• Patron ve denetim heyeti onaylı A4 detaylı PDF çıktısı',
            style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: AppButton(
              text: 'Depo Sayım & Mutabakat Raporuna Gir →',
              icon: Icons.arrow_forward,
              variant: ButtonVariant.primary,
              height: 42,
              fontSize: 13,
              onPressed: () => setState(() => _selectedReport = 'STOCK_COUNT'),
            ),
          ),
        ],
      ),
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'FABRİKA RAPORLAMA VE DENETİM MERKEZİ',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
          ),
          const SizedBox(height: 6),
          const Text(
            'Lütfen detaylı analiz ve PDF çıktısı almak istediğiniz raporlama modülünü seçiniz:',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 28),
          isMobile
              ? Column(
                  children: [
                    card1,
                    const SizedBox(height: 16),
                    card2,
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: card1),
                    const SizedBox(width: 20),
                    Expanded(child: card2),
                  ],
                ),
        ],
      ),
    );
  }
  // ==========================================
  // 1. İŞ EMRİ VE ÜRETİM İZLENEBİLİRLİK RAPORU
  // ==========================================
  Widget _buildWorkOrderReportTab(DatabaseService db) {
    final filteredWo = db.workOrders.where((w) {
      final matchesQuery = _woSearchQuery.isEmpty ||
          w.workOrderId.toLowerCase().contains(_woSearchQuery.toLowerCase()) ||
          w.customerName.toLowerCase().contains(_woSearchQuery.toLowerCase()) ||
          w.recipeName.toLowerCase().contains(_woSearchQuery.toLowerCase()) ||
          w.orderId.toLowerCase().contains(_woSearchQuery.toLowerCase());
      final matchesCustomer = _woCustomerFilter == 'Tümü' || w.customerName == _woCustomerFilter;
      final matchesDate = _woDateRange == null ||
          (w.startTime != null &&
              !w.startTime!.isBefore(_woDateRange!.start) &&
              !w.startTime!.isAfter(_woDateRange!.end.add(const Duration(days: 1))));
      return matchesQuery && matchesCustomer && matchesDate;
    }).toList();

    final totalTarget = filteredWo.fold<double>(0.0, (s, w) => s + w.assignedTargetKg);
    final totalProduced = filteredWo.fold<double>(0.0, (s, w) => s + w.currentProducedKg);
    final totalWaste = filteredWo.fold<double>(0.0, (s, w) => s + w.currentWasteKg);
    final totalLots = filteredWo.fold<int>(0, (s, w) => s + db.lots.where((l) => l.workOrderId == w.workOrderId).length);

    final isMobile = MediaQuery.of(context).size.width < 900;

    return Column(
      children: [
        // KPI Özet Kartları
        if (isMobile)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                width: (MediaQuery.of(context).size.width - 40) / 2,
                child: DarkCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TOPLAM İŞ EMRİ', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      const SizedBox(height: 4),
                      Text('${filteredWo.length} Adet', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: (MediaQuery.of(context).size.width - 40) / 2,
                child: DarkCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('HEDEF TONAJ', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      const SizedBox(height: 4),
                      Text(Formatters.formatKg(totalTarget), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: (MediaQuery.of(context).size.width - 40) / 2,
                child: DarkCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('ÜRETİM', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      const SizedBox(height: 4),
                      Text(Formatters.formatKg(totalProduced), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.successGreen)),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: (MediaQuery.of(context).size.width - 40) / 2,
                child: DarkCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TOPLAM FİRE', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      const SizedBox(height: 4),
                      Text(Formatters.formatKg(totalWaste), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.dangerRed)),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: MediaQuery.of(context).size.width - 32,
                child: DarkCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('ÜRETİLEN LOT / PALET:', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      Text('$totalLots Adet', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.warningOrange)),
                    ],
                  ),
                ),
              ),
            ],
          )
        else
          Row(
            children: [
              Expanded(
                child: DarkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TOPLAM İŞ EMRİ', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      const SizedBox(height: 4),
                      Text('${filteredWo.length} Adet', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DarkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TOPLAM HEDEF TONAJ', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      const SizedBox(height: 4),
                      Text(Formatters.formatKg(totalTarget), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DarkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('GERÇEKLEŞEN ÜRETİM', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      const SizedBox(height: 4),
                      Text(Formatters.formatKg(totalProduced), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.successGreen)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DarkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TOPLAM FİRE', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      const SizedBox(height: 4),
                      Text(Formatters.formatKg(totalWaste), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.dangerRed)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DarkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('ÜRETİLEN LOT / PALET', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                      const SizedBox(height: 4),
                      Text('$totalLots Adet', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.warningOrange)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 14),

        // Filtre Barı & PDF Export Butonu
        DarkCard(
          padding: const EdgeInsets.all(12),
          child: isMobile
              ? Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'İş Emri, Müşteri, Reçete ara...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                      onChanged: (val) => setState(() => _woSearchQuery = val),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _woCustomerFilter,
                            decoration: const InputDecoration(labelText: 'Müşteri', isDense: true),
                            dropdownColor: AppColors.surfaceElevated,
                            items: ['Tümü', ...db.customers.map((c) => c.name).toSet()]
                                .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _woCustomerFilter = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.date_range, size: 16),
                          label: Text(
                            _woDateRange == null ? 'Tarih' : '${Formatters.formatDate(_woDateRange!.start)}...',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onPressed: () async {
                            final picked = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(2024),
                              lastDate: DateTime(2030),
                              initialDateRange: _woDateRange,
                            );
                            if (picked != null) setState(() => _woDateRange = picked);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        text: 'İş Emri Raporu PDF İndir',
                        icon: Icons.picture_as_pdf,
                        variant: ButtonVariant.primary,
                        height: 38,
                        fontSize: 12,
                        onPressed: () {
                          PdfService.showPdfPreview('Is_Emri_Raporu', () {
                            return PdfService.generateDetailedWorkOrderReportPdf(
                              workOrders: filteredWo,
                              lots: db.lots,
                              orders: db.orders,
                              shipments: db.shipments,
                              customerFilter: _woCustomerFilter,
                              dateRange: _woDateRange,
                            );
                          });
                        },
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'İş Emri No, Müşteri, Sipariş veya Reçete ara...',
                          prefixIcon: Icon(Icons.search, size: 18),
                          isDense: true,
                        ),
                        onChanged: (val) => setState(() => _woSearchQuery = val),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        value: _woCustomerFilter,
                        decoration: const InputDecoration(labelText: 'Müşteri Filtresi', isDense: true),
                        dropdownColor: AppColors.surfaceElevated,
                        items: ['Tümü', ...db.customers.map((c) => c.name).toSet()]
                            .map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 12))))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _woCustomerFilter = val);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.date_range, size: 16),
                      label: Text(
                        _woDateRange == null
                            ? 'Tarih Aralığı Seç'
                            : '${Formatters.formatDate(_woDateRange!.start)} - ${Formatters.formatDate(_woDateRange!.end)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () async {
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2024),
                          lastDate: DateTime(2030),
                          initialDateRange: _woDateRange,
                        );
                        if (picked != null) setState(() => _woDateRange = picked);
                      },
                    ),
                    if (_woDateRange != null || _woCustomerFilter != 'Tümü' || _woSearchQuery.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.clear, size: 16),
                        tooltip: 'Filtreleri Temizle',
                        onPressed: () => setState(() {
                          _woCustomerFilter = 'Tümü';
                          _woDateRange = null;
                          _woSearchQuery = '';
                        }),
                      ),
                    ],
                    const SizedBox(width: 12),
                    AppButton(
                      text: 'İş Emri Raporu PDF İndir',
                      icon: Icons.picture_as_pdf,
                      variant: ButtonVariant.primary,
                      height: 38,
                      fontSize: 12,
                      onPressed: () {
                        PdfService.showPdfPreview('Is_Emri_Raporu', () {
                          return PdfService.generateDetailedWorkOrderReportPdf(
                            workOrders: filteredWo,
                            lots: db.lots,
                            orders: db.orders,
                            shipments: db.shipments,
                            customerFilter: _woCustomerFilter,
                            dateRange: _woDateRange,
                          );
                        });
                      },
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),

        // İş Emirleri Listesi
        Expanded(
          child: filteredWo.isEmpty
              ? const Center(
                  child: Text('Filtrelere uygun iş emri kaydı bulunamadı.', style: TextStyle(color: AppColors.textMuted)),
                )
              : ListView.separated(
                  itemCount: filteredWo.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (ctx, i) {
                    final wo = filteredWo[i];
                    final matchingOrder = db.orders.where((o) => o.orderId == wo.orderId).firstOrNull;
                    final woLots = db.lots.where((l) => l.workOrderId == wo.workOrderId).toList();

                    return DarkCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Kart Başlığı
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    wo.workOrderId,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.accentCyan),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    wo.customerName,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '(${wo.recipeName})',
                                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: (wo.status == 'COMPLETED' ? AppColors.successGreen : AppColors.primaryBlue).withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      wo.status == 'COMPLETED' ? 'TAMAMLANDI' : 'ÜRETİMDE',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: wo.status == 'COMPLETED' ? AppColors.successGreen : AppColors.accentCyan,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Hedef: ${Formatters.formatKg(wo.assignedTargetKg)} | Üretilen: ${Formatters.formatKg(wo.currentProducedKg)}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen, fontSize: 13),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Sipariş No: ${wo.orderId} • '
                            'Sipariş Tarihi: ${matchingOrder != null ? Formatters.formatDate(matchingOrder.createdAt) : "-"} • '
                            'Teslim Tarihi: ${matchingOrder != null ? Formatters.formatDate(matchingOrder.dueDate) : "-"} • '
                            'Hat: ${wo.lineId} • Operatör: ${wo.assignedOperator} • Fire: ${Formatters.formatKg(wo.currentWasteKg)}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                          const Divider(height: 20),

                          // Üretilen Lotlar Tablosu
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'BU İŞ EMRİNDE ÜRETİLEN MAMUL LOTLARI (${woLots.length} Adet)',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textPrimary),
                              ),
                              Text(
                                'Toplam: ${Formatters.formatKg(woLots.fold<double>(0.0, (s, l) => s + l.netWeightKg))}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.accentCyan),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          if (woLots.isEmpty)
                            const Text('Bu iş emrine ait henüz lot basılmadı.', style: TextStyle(fontSize: 11, color: AppColors.textMuted))
                          else
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                columns: const [
                                  DataColumn(label: Text('LOT NO')),
                                  DataColumn(label: Text('NET KG')),
                                  DataColumn(label: Text('AMBALAJ')),
                                  DataColumn(label: Text('ÜRETİM TARİHİ')),
                                  DataColumn(label: Text('OPERATÖR')),
                                  DataColumn(label: Text('SEVK DURUMU')),
                                  DataColumn(label: Text('ETİKET')),
                                ],
                                rows: woLots.map((l) {
                                  final isShipped = l.status == 'SHIPPED';
                                  final matchingShipment = db.shipments.where((s) => s.shipmentId == l.shipmentId).firstOrNull;

                                  return DataRow(cells: [
                                    DataCell(Text(l.lotNumber, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                                    DataCell(Text(Formatters.formatKg(l.netWeightKg), style: const TextStyle(fontWeight: FontWeight.bold))),
                                    DataCell(Text(l.packageType)),
                                    DataCell(Text(Formatters.formatDateTime(l.createdAt), style: const TextStyle(fontSize: 11))),
                                    DataCell(Text(l.operatorName)),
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
                                    DataCell(IconButton(
                                      icon: const Icon(Icons.qr_code_scanner, size: 18, color: AppColors.primaryBlue),
                                      tooltip: 'Etiket / Barkod Yazdır',
                                      onPressed: () => PdfService.showPdfPreview('Lot_${l.lotNumber}', () => PdfService.generateLotLabelPdf(l)),
                                    )),
                                  ]);
                                }).toList(),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildStockCountReportTab(BuildContext context, DatabaseService db) {
    final isMobile = MediaQuery.of(context).size.width < 768;
    final filteredCounts = db.stockCounts.where((c) {
      return _countSearchQuery.isEmpty ||
          c.countId.toLowerCase().contains(_countSearchQuery.toLowerCase()) ||
          c.countedBy.toLowerCase().contains(_countSearchQuery.toLowerCase()) ||
          c.countType.toLowerCase().contains(_countSearchQuery.toLowerCase());
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Arama ve Bilgilendirme Barı
        DarkCard(
          padding: const EdgeInsets.all(12),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Sayım No, Personel veya Tür ara...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                      ),
                      onChanged: (val) => setState(() => _countSearchQuery = val),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Sayım raporları; devir stoğu, mal kabul ve sarfiyatlar mutabakat analizidir.',
                      style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Sayım No, Sayan Personel veya Sayım Türü ara...',
                          prefixIcon: Icon(Icons.search, size: 18),
                          isDense: true,
                        ),
                        onChanged: (val) => setState(() => _countSearchQuery = val),
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Text(
                      'Sayım raporları; devir stoğu, mal kabul alımları ve iş emri sarfiyatları üzerinden mutabakat analizini sunar.',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),

        // Sayım Oturumları Listesi
        Expanded(
          child: filteredCounts.isEmpty
              ? const Center(
                  child: Text('Kayıtlı depo sayım raporu bulunmuyor.', style: TextStyle(color: AppColors.textMuted)),
                )
              : ListView.separated(
                  itemCount: filteredCounts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (ctx, i) {
                    final count = filteredCounts[i];
                    final totalSystem = count.items.fold<double>(0.0, (s, it) => s + it.systemKg);
                    final totalCounted = count.items.fold<double>(0.0, (s, it) => s + it.countedKg);
                    final totalProduced = db.workOrders.fold<double>(0.0, (s, w) => s + w.currentProducedKg);
                    final isApplied = count.isApplied;

                    return DarkCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isMobile) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  count.countId,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.accentCyan),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: (isApplied ? AppColors.successGreen : AppColors.warningOrange).withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    isApplied ? 'İŞLENDİ' : 'ONAY BEKLİYOR',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isApplied ? AppColors.successGreen : AppColors.warningOrange,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${count.countType} • ${Formatters.formatDateTime(count.countDate)} • ${count.countedBy}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: AppButton(
                                    text: 'Denetim',
                                    icon: Icons.analytics_outlined,
                                    variant: ButtonVariant.ghost,
                                    height: 32,
                                    fontSize: 11,
                                    onPressed: () => _showCountDetailModal(context, db, count),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: AppButton(
                                    text: 'PDF İndir',
                                    icon: Icons.picture_as_pdf,
                                    variant: ButtonVariant.primary,
                                    height: 32,
                                    fontSize: 11,
                                    onPressed: () {
                                      final allCountsSorted = [...db.stockCounts]..sort((a, b) => b.countDate.compareTo(a.countDate));
                                      final earlierCounts = allCountsSorted.where((c) => c.countDate.isBefore(count.countDate)).toList();
                                      final previousCount = earlierCounts.firstOrNull;
                                      final periodStart = previousCount?.countDate;
                                      final periodEnd = count.countDate;

                                      final periodLots = db.lots.where((l) {
                                        if (periodStart != null && !l.createdAt.isAfter(periodStart)) return false;
                                        if (l.createdAt.isAfter(periodEnd)) return false;
                                        return true;
                                      }).toList();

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

                                      final periodReceiptLogs = db.auditLogs.where((l) {
                                        if (l.actionType != 'GOODS_RECEIPT') return false;
                                        if (periodStart != null && !l.timestamp.isAfter(periodStart)) return false;
                                        if (l.timestamp.isAfter(periodEnd)) return false;
                                        return true;
                                      }).toList();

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
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                  tooltip: 'Sayımı Sil',
                                  onPressed: () => _showDeleteCountConfirmDialog(context, db, count),
                                ),
                              ],
                            ),
                          ] else ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      count.countId,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.accentCyan),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '${count.countType} • ${Formatters.formatDateTime(count.countDate)}',
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '• Sorumlu: ${count.countedBy}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: (isApplied ? AppColors.successGreen : AppColors.warningOrange).withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        isApplied ? 'STOKLARA İŞLENDİ' : 'ONAY BEKLİYOR',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: isApplied ? AppColors.successGreen : AppColors.warningOrange,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    AppButton(
                                      text: 'Denetim Raporu Aç',
                                      icon: Icons.analytics_outlined,
                                      variant: ButtonVariant.ghost,
                                      height: 32,
                                      fontSize: 11,
                                      onPressed: () => _showCountDetailModal(context, db, count),
                                    ),
                                    const SizedBox(width: 8),
                                    AppButton(
                                      text: 'PDF Rapor İndir',
                                      icon: Icons.picture_as_pdf,
                                      variant: ButtonVariant.primary,
                                      height: 32,
                                      fontSize: 11,
                                      onPressed: () {
                                        final allCountsSorted = [...db.stockCounts]..sort((a, b) => b.countDate.compareTo(a.countDate));
                                        final earlierCounts = allCountsSorted.where((c) => c.countDate.isBefore(count.countDate)).toList();
                                        final previousCount = earlierCounts.firstOrNull;
                                        final periodStart = previousCount?.countDate;
                                        final periodEnd = count.countDate;

                                        final periodLots = db.lots.where((l) {
                                          if (periodStart != null && !l.createdAt.isAfter(periodStart)) return false;
                                          if (l.createdAt.isAfter(periodEnd)) return false;
                                          return true;
                                        }).toList();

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

                                        final periodReceiptLogs = db.auditLogs.where((l) {
                                          if (l.actionType != 'GOODS_RECEIPT') return false;
                                          if (periodStart != null && !l.timestamp.isAfter(periodStart)) return false;
                                          if (l.timestamp.isAfter(periodEnd)) return false;
                                          return true;
                                        }).toList();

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
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                      tooltip: 'Sayımı Sil',
                                      onPressed: () => _showDeleteCountConfirmDialog(context, db, count),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                          const Divider(height: 20),

                          // Özet Metrikleri
                          if (isMobile)
                            Wrap(
                              spacing: 12,
                              runSpacing: 10,
                              children: [
                                SizedBox(
                                  width: (MediaQuery.of(context).size.width - 64) / 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Teorik Sistem', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                      const SizedBox(height: 2),
                                      Text(Formatters.formatKg(totalSystem), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: (MediaQuery.of(context).size.width - 64) / 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Fiziki Reel Sayım', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                      const SizedBox(height: 2),
                                      Text(Formatters.formatKg(totalCounted), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: (MediaQuery.of(context).size.width - 64) / 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Dönem Üretim', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                      const SizedBox(height: 2),
                                      Text(Formatters.formatKg(totalProduced), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.successGreen)),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: (MediaQuery.of(context).size.width - 64) / 2,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Net Sayım Farkı', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${count.totalDifferenceKg > 0 ? "+" : ""}${Formatters.formatKg(count.totalDifferenceKg)}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: count.totalDifferenceKg == 0 ? AppColors.successGreen : AppColors.dangerRed,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          else
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Teorik Sistem Stoğu', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                    const SizedBox(height: 2),
                                    Text(Formatters.formatKg(totalSystem), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Fiziki Reel Sayım', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                    const SizedBox(height: 2),
                                    Text(Formatters.formatKg(totalCounted), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Dönem Toplam Üretim', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                    const SizedBox(height: 2),
                                    Text(Formatters.formatKg(totalProduced), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.successGreen)),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Toplam Kalem', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                    const SizedBox(height: 2),
                                    Text('${count.items.length} Kalem', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Net Sayım Farkı', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${count.totalDifferenceKg > 0 ? "+" : ""}${Formatters.formatKg(count.totalDifferenceKg)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: count.totalDifferenceKg == 0 ? AppColors.successGreen : AppColors.dangerRed,
                                      ),
                                    ),
                                  ],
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
    );
  }

  void _showCountDetailModal(BuildContext context, DatabaseService db, StockCountModel count) {
    final isMobile = MediaQuery.of(context).size.width < 750;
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

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 40, vertical: 20),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  const Icon(Icons.analytics, color: AppColors.accentCyan),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'DEPO DENETİM RAPORU (${count.countId})',
                      style: TextStyle(fontSize: isMobile ? 13 : 16, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                if (!isMobile)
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
                  )
                else
                  IconButton(
                    icon: const Icon(Icons.picture_as_pdf, color: AppColors.accentCyan, size: 20),
                    tooltip: 'PDF İndir',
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
          width: isMobile ? MediaQuery.of(context).size.width : 960,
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
                  child: isMobile
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.date_range, size: 14, color: AppColors.accentCyan),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Dönem: ${periodStart != null ? Formatters.formatDate(periodStart) : "Başlangıç"} → ${Formatters.formatDate(periodEnd)}',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('Önceki: ${previousCount != null ? previousCount.countId : "İlk Sayım"}',
                                style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                          ],
                        )
                      : Row(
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
                  child: isMobile
                      ? Wrap(
                          spacing: 12,
                          runSpacing: 10,
                          children: [
                            SizedBox(
                              width: (MediaQuery.of(context).size.width - 80) / 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('TEORİK STOK', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                  const SizedBox(height: 2),
                                  Text(Formatters.formatKg(count.items.fold<double>(0.0, (s, it) => s + it.systemKg)),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: (MediaQuery.of(context).size.width - 80) / 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('REEL SAYILAN', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                  const SizedBox(height: 2),
                                  Text(Formatters.formatKg(count.items.fold<double>(0.0, (s, it) => s + it.countedKg)),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: (MediaQuery.of(context).size.width - 80) / 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('DÖNEM MAL KABUL', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                  const SizedBox(height: 2),
                                  Text(Formatters.formatKg(totalReceiptKg),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.warningOrange)),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: (MediaQuery.of(context).size.width - 80) / 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('DÖNEM ÜRETİM', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                  const SizedBox(height: 2),
                                  Text(Formatters.formatKg(totalProducedKg),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.successGreen)),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: MediaQuery.of(context).size.width - 64,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('NET MUTABAKAT FARKI:', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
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
                            ),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
}