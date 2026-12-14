import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../models/customer_model.dart';
import '../../models/order_model.dart';
import '../../models/shipment_model.dart';
import '../../models/recipe_model.dart';
import '../../models/cheque_model.dart';
import '../../services/database_service.dart';
import '../../services/pdf_service.dart';

class CustomersView extends StatefulWidget {
  final Function(int)? onNavigate;

  const CustomersView({super.key, this.onNavigate});

  @override
  State<CustomersView> createState() => _CustomersViewState();
}

class _CustomersViewState extends State<CustomersView> {
  String _searchQuery = '';
  String _typeFilter = 'ALL'; // 'ALL', 'CUSTOMER', 'SUPPLIER'
  String? _selectedCustomerId;
  bool _isDetailFullScreen = false;
  String _consolidatedViewCurrency = 'USD'; // 'USD' veya 'TRY' konsolide görünüm

  late final ScrollController _horizontalScrollCtrl;
  late final ScrollController _verticalScrollCtrl;

  @override
  void initState() {
    super.initState();
    _horizontalScrollCtrl = ScrollController();
    _verticalScrollCtrl = ScrollController();
  }

  @override
  void dispose() {
    _horizontalScrollCtrl.dispose();
    _verticalScrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        final filteredCustomers = db.customers.where((c) {
          final matchesSearch = c.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              c.customerId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              c.taxNo.contains(_searchQuery);
          final matchesType = _typeFilter == 'ALL' || c.type == _typeFilter || c.type == 'BOTH';
          return matchesSearch && matchesType;
        }).toList();

        final isMobile = MediaQuery.of(context).size.width < 900;

        final selectedCustomer = _selectedCustomerId != null
            ? db.customers.where((c) => c.customerId == _selectedCustomerId).firstOrNull
            : (!isMobile && filteredCustomers.isNotEmpty ? filteredCustomers.first : null);

        return Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header & Action (Mobile/Desktop)
              if (isMobile)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'CARİ YÖNETİMİ',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        AppButton(
                          text: '+ Yeni Cari',
                          icon: Icons.person_add_alt_1,
                          variant: ButtonVariant.primary,
                          height: 34,
                          fontSize: 11,
                          onPressed: () => _showAddCustomerDialog(context, db),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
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
                          'CARİ YÖNETİMİ & MÜŞTERİ / TEDARİKÇİ KARTLARI',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Cari Kartları, Sipariş Geçmişi, Sevkiyatlar, Özel Reçeteler ve Hesap Ekstresi',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    AppButton(
                      text: '+ Yeni Cari Kartı Aç',
                      icon: Icons.person_add_alt_1,
                      variant: ButtonVariant.primary,
                      onPressed: () => _showAddCustomerDialog(context, db),
                    ),
                  ],
                ),
              const SizedBox(height: 12),

              // Search & Filter Bar
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Cari Ünvanı, Kod veya Vergi No...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      onChanged: (val) => setState(() => _searchQuery = val),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: _typeFilter,
                    dropdownColor: AppColors.surfaceElevated,
                    style: const TextStyle(color: AppColors.textPrimary, fontSize: 12),
                    items: const [
                      DropdownMenuItem(value: 'ALL', child: Text('Tümü')),
                      DropdownMenuItem(value: 'CUSTOMER', child: Text('Müşteriler')),
                      DropdownMenuItem(value: 'SUPPLIER', child: Text('Tedarikçiler')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _typeFilter = val);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Main Layout (Mobile Master-Detail vs Desktop Side-by-Side)
              Expanded(
                child: isMobile
                    ? (selectedCustomer != null
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  TextButton.icon(
                                    icon: const Icon(Icons.arrow_back, size: 16),
                                    label: const Text('← Cari Listesine Dön', style: TextStyle(fontSize: 12, color: AppColors.accentCyan)),
                                    onPressed: () => setState(() => _selectedCustomerId = null),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Expanded(
                                child: _buildCustomerDetailPanel(selectedCustomer, db, isMobile: true),
                              ),
                            ],
                          )
                        : DarkCard(
                            padding: EdgeInsets.zero,
                            child: filteredCustomers.isEmpty
                                ? const Center(
                                    child: Padding(
                                      padding: EdgeInsets.all(24),
                                      child: Text('Kayıtlı cari kartı bulunamadı.', style: TextStyle(color: AppColors.textMuted)),
                                    ),
                                  )
                                : ListView.separated(
                                    itemCount: filteredCustomers.length,
                                    separatorBuilder: (_, __) => const Divider(height: 1),
                                    itemBuilder: (ctx, i) {
                                      final cust = filteredCustomers[i];
                                      return ListTile(
                                        onTap: () => setState(() => _selectedCustomerId = cust.customerId),
                                        leading: CircleAvatar(
                                          backgroundColor: cust.type == 'SUPPLIER'
                                              ? AppColors.warningOrange.withOpacity(0.2)
                                              : AppColors.primaryBlue.withOpacity(0.2),
                                          child: Icon(
                                            cust.type == 'SUPPLIER' ? Icons.local_shipping : Icons.business,
                                            size: 16,
                                            color: cust.type == 'SUPPLIER' ? AppColors.warningOrange : AppColors.primaryBlue,
                                          ),
                                        ),
                                        title: Text(cust.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        subtitle: Text(
                                          '${cust.customerId} • ${cust.city}',
                                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                        ),
                                        trailing: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              Formatters.formatCurrency(cust.calculatedBalance, symbol: cust.defaultCurrency),
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: cust.calculatedBalance > 0
                                                    ? AppColors.warningOrange
                                                    : cust.calculatedBalance < 0
                                                        ? AppColors.dangerRed
                                                        : AppColors.successGreen,
                                              ),
                                            ),
                                            const Icon(Icons.chevron_right, size: 16, color: AppColors.textMuted),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                          ))
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!_isDetailFullScreen)
                            Expanded(
                              flex: 3,
                              child: DarkCard(
                                padding: EdgeInsets.zero,
                                child: filteredCustomers.isEmpty
                                    ? const Center(
                                        child: Padding(
                                          padding: EdgeInsets.all(24),
                                          child: Text('Kayıtlı cari kartı bulunamadı. Yukarıdaki butondan yeni cari ekleyebilirsiniz.',
                                              style: TextStyle(color: AppColors.textMuted)),
                                        ),
                                      )
                                    : ListView.separated(
                                        itemCount: filteredCustomers.length,
                                        separatorBuilder: (_, __) => const Divider(height: 1),
                                        itemBuilder: (ctx, i) {
                                          final cust = filteredCustomers[i];
                                          final isSelected = cust.customerId == selectedCustomer?.customerId;

                                          return ListTile(
                                            selected: isSelected,
                                            selectedTileColor: AppColors.primaryBlue.withOpacity(0.12),
                                            onTap: () => setState(() => _selectedCustomerId = cust.customerId),
                                            leading: CircleAvatar(
                                              backgroundColor: cust.type == 'SUPPLIER'
                                                  ? AppColors.warningOrange.withOpacity(0.2)
                                                  : AppColors.primaryBlue.withOpacity(0.2),
                                              child: Icon(
                                                cust.type == 'SUPPLIER' ? Icons.local_shipping : Icons.business,
                                                size: 18,
                                                color: cust.type == 'SUPPLIER' ? AppColors.warningOrange : AppColors.primaryBlue,
                                              ),
                                            ),
                                            title: Text(
                                              cust.name,
                                              style: TextStyle(
                                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                                color: isSelected ? AppColors.accentCyan : AppColors.textPrimary,
                                              ),
                                            ),
                                            subtitle: Text(
                                              '${cust.customerId} • ${cust.countryType == 'YURT_DISI' ? 'İhracat (Yurt Dışı)' : 'Yurt İçi'} • ${cust.city}',
                                              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                            ),
                                            trailing: Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              crossAxisAlignment: CrossAxisAlignment.end,
                                              children: [
                                                Text(
                                                  Formatters.formatCurrency(cust.calculatedBalance, symbol: cust.defaultCurrency),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: cust.calculatedBalance > 0
                                                        ? AppColors.warningOrange
                                                        : cust.calculatedBalance < 0
                                                            ? AppColors.dangerRed
                                                            : AppColors.successGreen,
                                                  ),
                                                ),
                                                Text(
                                                  cust.type == 'SUPPLIER' ? 'Tedarikçi' : 'Müşteri',
                                                  style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                              ),
                            ),
                          if (!_isDetailFullScreen) const SizedBox(width: 16),

                          Expanded(
                            flex: _isDetailFullScreen ? 10 : 7,
                            child: selectedCustomer == null
                                ? const DarkCard(
                                    child: Center(
                                      child: Text('Görüntülemek için soldan bir cari seçin.',
                                          style: TextStyle(color: AppColors.textMuted)),
                                    ),
                                  )
                                : _buildCustomerDetailPanel(selectedCustomer, db, isMobile: false),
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

  Widget _buildCustomerDetailPanel(CustomerModel cust, DatabaseService db, {bool isMobile = false}) {
    final relatedOrders = db.orders.where((o) => o.customerId == cust.customerId).toList();
    final relatedShipments = db.shipments.where((s) => s.customerId == cust.customerId).toList();
    final relatedRecipes = db.recipes.where((r) => r.customerName.toLowerCase() == cust.name.toLowerCase()).toList();

    return DefaultTabController(
      length: 4,
      child: DarkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cari Kart Başlığı & Hızlı Aksiyonlar
            if (isMobile)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          cust.name,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.accentCyan),
                        tooltip: 'Cariyi Düzenle',
                        onPressed: () => _showEditCustomerDialog(context, db, cust),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                        tooltip: 'Cariyi Sil',
                        onPressed: () => _showDeleteCustomerDialog(context, db, cust),
                      ),
                    ],
                  ),
                  Text(
                    '${cust.customerId} • ${cust.countryType == 'YURT_DISI' ? '🌍 İhracat' : '🇹🇷 Yurt İçi'} • ${cust.city}',
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  // Mobilde Hızlı Butonlar (Tek satırda veya temiz 2x2 gridde)
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          text: '+ Tahsilat',
                          icon: Icons.add_card,
                          variant: ButtonVariant.success,
                          height: 32,
                          fontSize: 11,
                          onPressed: () => _showAddTransactionDialog(context, db, cust, defaultType: 'PAYMENT'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: AppButton(
                          text: '- Ödeme/Çek',
                          icon: Icons.payments_outlined,
                          variant: ButtonVariant.danger,
                          height: 32,
                          fontSize: 11,
                          onPressed: () => _showAddTransactionDialog(context, db, cust, defaultType: 'SUPPLIER_PAYMENT'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      AppButton(
                        text: 'Finans',
                        icon: Icons.account_balance_wallet_outlined,
                        variant: ButtonVariant.ghost,
                        height: 32,
                        fontSize: 11,
                        onPressed: () => widget.onNavigate?.call(7),
                      ),
                    ],
                  ),
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cust.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(
                          'Kod: ${cust.customerId} | Vergi No: ${cust.taxNo.isNotEmpty ? cust.taxNo : '-'} (${cust.taxOffice}) | ${cust.countryType == 'YURT_DISI' ? '🌍 İhracat / Yurt Dışı (KDV %0)' : '🇹🇷 Yurt İçi (KDV %20)'}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AppButton(
                        text: 'Cariyi Düzenle',
                        icon: Icons.edit_outlined,
                        variant: ButtonVariant.secondary,
                        height: 32,
                        fontSize: 11,
                        onPressed: () => _showEditCustomerDialog(context, db, cust),
                      ),
                      AppButton(
                        text: 'Cariyi Sil',
                        icon: Icons.delete_outline,
                        variant: ButtonVariant.danger,
                        height: 32,
                        fontSize: 11,
                        onPressed: () => _showDeleteCustomerDialog(context, db, cust),
                      ),
                      AppButton(
                        text: '+ Tahsilat Al',
                        icon: Icons.add_card,
                        variant: ButtonVariant.success,
                        height: 32,
                        fontSize: 11,
                        onPressed: () => _showAddTransactionDialog(context, db, cust, defaultType: 'PAYMENT'),
                      ),
                      AppButton(
                        text: '- Ödeme Yap / Çek Cirola',
                        icon: Icons.payments_outlined,
                        variant: ButtonVariant.danger,
                        height: 32,
                        fontSize: 11,
                        onPressed: () => _showAddTransactionDialog(context, db, cust, defaultType: 'SUPPLIER_PAYMENT'),
                      ),
                      AppButton(
                        text: 'Finans Modülü',
                        icon: Icons.account_balance_wallet_outlined,
                        variant: ButtonVariant.ghost,
                        height: 32,
                        fontSize: 11,
                        onPressed: () => widget.onNavigate?.call(7),
                      ),
                      IconButton(
                        icon: Icon(_isDetailFullScreen ? Icons.fullscreen_exit : Icons.fullscreen, color: AppColors.accentCyan),
                        tooltip: _isDetailFullScreen ? 'Normal Görünüm' : 'Tam Ekran Görünüm',
                        onPressed: () {
                          setState(() {
                            _isDetailFullScreen = !_isDetailFullScreen;
                          });
                        },
                      ),
                    ],
                  ),
                ],
              ),
            const SizedBox(height: 12),

            // Çoklu Para Birimi & Konsolide Bakiye Paneli
            _buildMultiCurrencyBalanceBar(cust, db, isMobile),

            const Divider(height: 20),

            // Tabs
            TabBar(
              isScrollable: isMobile,
              tabAlignment: isMobile ? TabAlignment.start : TabAlignment.fill,
              indicatorColor: AppColors.primaryBlue,
              labelColor: AppColors.primaryBlue,
              unselectedLabelColor: AppColors.textSecondary,
              tabs: const [
                Tab(text: 'Hesap Hareketleri'),
                Tab(text: 'Siparişler'),
                Tab(text: 'Sevkiyatlar'),
                Tab(text: 'Özel Reçeteler'),
              ],
            ),
            const SizedBox(height: 12),

            // Tab Views
            Expanded(
              child: TabBarView(
                children: [
                  // 1. Hesap Hareketleri
                  _buildTransactionsTab(cust, isMobile: isMobile),

                  // 2. Siparişler
                  _buildOrdersTab(cust, relatedOrders),

                  // 3. Sevkiyatlar
                  _buildShipmentsTab(cust, relatedShipments),

                  // 4. Özel Reçeteler
                  _buildRecipesTab(cust, relatedRecipes),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMultiCurrencyBalanceBar(CustomerModel cust, DatabaseService db, bool isMobile) {
    final tryBal = cust.balanceTry;
    final usdBal = cust.balanceOnlyUsd;
    final eurBal = cust.balanceEur;

    final usdTryRate = db.usdTrySell > 0 ? db.usdTrySell : 49.36;
    final eurUsdRate = db.eurUsd > 0 ? db.eurUsd : 1.08;

    final consolidatedUsd = cust.consolidatedBalanceUsd(usdTryRate: usdTryRate, eurUsdRate: eurUsdRate);
    final consolidatedTry = cust.consolidatedBalanceTry(usdTryRate: usdTryRate, eurUsdRate: eurUsdRate);

    Widget buildCurrencyChip(String label, double val, String symbol, Color color) {
      final isPos = val > 0;
      final isNeg = val < 0;
      final statusText = isPos ? 'Alacaklı' : (isNeg ? 'Borçlu' : 'Bakiye Sıfır');
      final valColor = isPos ? AppColors.successGreen : (isNeg ? AppColors.dangerRed : AppColors.textMuted);

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF131D2E),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
                const SizedBox(width: 4),
                Text('($statusText)', style: TextStyle(fontSize: 9, color: valColor)),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              Formatters.formatCurrency(val, symbol: symbol),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: valColor),
            ),
          ],
        ),
      );
    }

    final isConsUsd = _consolidatedViewCurrency == 'USD';
    final consVal = isConsUsd ? consolidatedUsd : consolidatedTry;
    final consSymbol = isConsUsd ? 'USD' : 'TRY';
    final isConsPos = consVal > 0;
    final isConsNeg = consVal < 0;
    final consColor = isConsPos ? AppColors.successGreen : (isConsNeg ? AppColors.dangerRed : AppColors.textMuted);

    return Container(
      padding: EdgeInsets.all(isMobile ? 8 : 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.primaryBlue.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.account_balance, size: 14, color: AppColors.accentCyan),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isMobile ? 'ÇOKLU DÖVİZ BAKİYELERİ' : 'ÇOKLU PARA BİRİMİ BAKİYELERİ & GÜNCEL KONSOLİDE DURUM',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              // USD / TRY Çevirici Buton
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isMobile) const Text('Konsolide: ', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                  InkWell(
                    onTap: () => setState(() => _consolidatedViewCurrency = 'USD'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: isConsUsd ? AppColors.primaryBlue : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.primaryBlue),
                      ),
                      child: Text('USD', style: TextStyle(fontSize: 10, fontWeight: isConsUsd ? FontWeight.bold : FontWeight.normal)),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: () => setState(() => _consolidatedViewCurrency = 'TRY'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: !isConsUsd ? AppColors.primaryBlue : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.primaryBlue),
                      ),
                      child: Text('TRY', style: TextStyle(fontSize: 10, fontWeight: !isConsUsd ? FontWeight.bold : FontWeight.normal)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (isMobile)
            // Mobilde 2x2 düzenli Grid/Wrap
            Column(
              children: [
                Row(
                  children: [
                    Expanded(child: buildCurrencyChip('🇹🇷 TRY', tryBal, 'TRY', Colors.amber)),
                    const SizedBox(width: 6),
                    Expanded(child: buildCurrencyChip('🇺🇸 USD', usdBal, 'USD', Colors.greenAccent)),
                    const SizedBox(width: 6),
                    Expanded(child: buildCurrencyChip('🇪🇺 EUR', eurBal, 'EUR', Colors.lightBlueAccent)),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.primaryBlue.withOpacity(0.2), const Color(0xFF1E293B)],
                    ),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: consColor.withOpacity(0.5)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text('🌐 NET KONSOLİDE: ', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                          Text(
                            isConsPos ? '(ALACAKLI)' : (isConsNeg ? '(BORÇLU)' : '(SIFIR)'),
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: consColor),
                          ),
                        ],
                      ),
                      Text(
                        Formatters.formatCurrency(consVal, symbol: consSymbol),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: consColor),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                buildCurrencyChip('🇹🇷 TRY Hesabı', tryBal, 'TRY', Colors.amber),
                buildCurrencyChip('🇺🇸 USD Hesabı', usdBal, 'USD', Colors.greenAccent),
                buildCurrencyChip('🇪🇺 EUR Hesabı', eurBal, 'EUR', Colors.lightBlueAccent),
                
                // Konsolide Genel Durum Kutusu
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.primaryBlue.withOpacity(0.2), const Color(0xFF1E293B)],
                    ),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: consColor.withOpacity(0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('🌐 NET KONSOLİDE: ', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                          Text(
                            isConsPos ? '(GENELDE ALACAKLIYIZ)' : (isConsNeg ? '(GENELDE BORÇLUYUZ)' : '(HESAP KAPALI)'),
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: consColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        Formatters.formatCurrency(consVal, symbol: consSymbol),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: consColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildTransactionsTab(CustomerModel cust, {bool isMobile = false}) {
    // Kümülatif bakiye hesabı
    double runningBalance = 0.0;
    final txWithBalances = cust.transactions.map((tx) {
      runningBalance += (tx.debit - tx.credit);
      return {'tx': tx, 'balance': runningBalance};
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Cari Hesap Hareketleri (${cust.transactions.length} Kayıt)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan),
            ),
            AppButton(
              text: 'Ekstre PDF İndir / Yazdır',
              icon: Icons.picture_as_pdf,
              variant: ButtonVariant.ghost,
              height: 30,
              fontSize: 11,
              onPressed: () {
                PdfService.showPdfPreview('Ekstre_${cust.name}', () => PdfService.generateCustomerStatementPdf(cust));
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: cust.transactions.isEmpty
              ? const Center(
                  child: Text('Bu cariye ait henüz hesap hareketi bulunmuyor.', style: TextStyle(color: AppColors.textMuted)),
                )
              : isMobile
                  ? ListView.separated(
                      itemCount: txWithBalances.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final item = txWithBalances[idx];
                        final tx = item['tx'] as CustomerTransaction;
                        final bal = item['balance'] as double;
                        final isDebit = tx.debit > 0;
                        final amount = isDebit ? tx.debit : tx.credit;

                        final balColor = bal > 0
                            ? AppColors.warningOrange
                            : (bal < 0 ? AppColors.dangerRed : AppColors.textMuted);

                        return Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131D2E),
                            borderRadius: BorderRadius.circular(8),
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
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: tx.type.contains('PAYMENT') ? AppColors.successGreen.withOpacity(0.15) : AppColors.primaryBlue.withOpacity(0.15),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          tx.type == 'PAYMENT'
                                              ? 'TAHSİLAT'
                                              : (tx.type == 'SUPPLIER_PAYMENT'
                                                  ? 'ÖDEME'
                                                  : (tx.type == 'INVOICE' ? 'FATURA' : 'MAL ALIMI')),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: tx.type.contains('PAYMENT') ? AppColors.successGreen : AppColors.accentCyan,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        tx.documentNo,
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    Formatters.formatDateTime(tx.date),
                                    style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                tx.description,
                                style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                              ),
                              if (tx.originalCurrency != tx.currency || tx.exchangeRate != 1.0) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'Döviz: ${Formatters.formatNumber(tx.originalAmount)} ${tx.originalCurrency}  (Kur: ${tx.exchangeRate.toStringAsFixed(2)})',
                                  style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                                ),
                              ],
                              const SizedBox(height: 6),
                              const Divider(height: 8, color: AppColors.border),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Text(isDebit ? 'BORÇ (+): ' : 'ALACAK (-): ', style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                      Text(
                                        Formatters.formatCurrency(amount, symbol: tx.currency),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isDebit ? AppColors.warningOrange : AppColors.successGreen,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      const Text('Kalan: ', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                      Text(
                                        Formatters.formatCurrency(bal, symbol: tx.currency),
                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: balColor),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  : Scrollbar(
                      controller: _horizontalScrollCtrl,
                      thumbVisibility: true,
                      trackVisibility: true,
                      child: SingleChildScrollView(
                        controller: _horizontalScrollCtrl,
                        scrollDirection: Axis.horizontal,
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: SizedBox(
                          width: 1100, // Tablonun rahatça sığması ve kaydırılabilmesi için sabit ferah genişlik
                          child: Scrollbar(
                            controller: _verticalScrollCtrl,
                            thumbVisibility: true,
                            child: SingleChildScrollView(
                              controller: _verticalScrollCtrl,
                              scrollDirection: Axis.vertical,
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: DataTable(
                                horizontalMargin: 12,
                                columnSpacing: 16,
                                headingRowHeight: 38,
                                dataRowMinHeight: 38,
                                dataRowMaxHeight: 48,
                                headingRowColor: WidgetStateProperty.all(const Color(0xFF131D2E)),
                                columns: const [
                                  DataColumn(label: Text('TARİH', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(label: Text('İŞLEM TİPİ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(label: Text('BELGE NO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(label: Text('AÇIKLAMA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(label: Text('İŞLEM DÖVİZİ & KUR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                                  DataColumn(label: Text('BORÇ (+)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.warningOrange))),
                                  DataColumn(label: Text('ALACAK (-)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.successGreen))),
                                  DataColumn(label: Text('BAKİYE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.accentCyan))),
                                ],
                                rows: txWithBalances.map((item) {
                                  final tx = item['tx'] as CustomerTransaction;
                                  final bal = item['balance'] as double;

                                  final hasFx = tx.originalCurrency != tx.currency || tx.exchangeRate != 1.0;
                                  final fxText = hasFx
                                      ? '${Formatters.formatNumber(tx.originalAmount)} ${tx.originalCurrency}  (Kur: ${tx.exchangeRate.toStringAsFixed(3)})'
                                      : '${tx.currency} (1.000)';

                                  final balColor = bal > 0
                                      ? AppColors.warningOrange
                                      : (bal < 0 ? AppColors.dangerRed : AppColors.textMuted);

                                  return DataRow(
                                    cells: [
                                      DataCell(Text(Formatters.formatDateTime(tx.date), style: const TextStyle(fontSize: 11))),
                                      DataCell(Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: tx.type.contains('PAYMENT') ? AppColors.successGreen.withOpacity(0.15) : AppColors.primaryBlue.withOpacity(0.15),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          tx.type == 'PAYMENT'
                                              ? 'TAHSİLAT'
                                              : (tx.type == 'SUPPLIER_PAYMENT'
                                                  ? 'ÖDEME'
                                                  : (tx.type == 'INVOICE' ? 'FATURA / BORÇ' : 'MAL ALIMI')),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: tx.type.contains('PAYMENT') ? AppColors.successGreen : AppColors.accentCyan,
                                          ),
                                        ),
                                      )),
                                      DataCell(Text(tx.documentNo, style: const TextStyle(fontSize: 11, color: AppColors.accentCyan, fontWeight: FontWeight.w600))),
                                      DataCell(SizedBox(
                                        width: 220,
                                        child: Text(tx.description, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
                                      )),
                                      DataCell(Text(fxText, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary))),
                                      DataCell(Text(
                                        tx.debit > 0 ? Formatters.formatCurrency(tx.debit, symbol: tx.currency) : '-',
                                        style: const TextStyle(fontSize: 11, color: AppColors.warningOrange, fontWeight: FontWeight.bold),
                                      )),
                                      DataCell(Text(
                                        tx.credit > 0 ? Formatters.formatCurrency(tx.credit, symbol: tx.currency) : '-',
                                        style: const TextStyle(fontSize: 11, color: AppColors.successGreen, fontWeight: FontWeight.bold),
                                      )),
                                      DataCell(Text(
                                        Formatters.formatCurrency(bal, symbol: tx.currency),
                                        style: TextStyle(fontSize: 11, color: balColor, fontWeight: FontWeight.bold),
                                      )),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildOrdersTab(CustomerModel cust, List<OrderModel> orders) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Cari Siparişleri (${orders.length} Kayıt)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan),
            ),
            AppButton(
              text: 'Sipariş Listesi PDF',
              icon: Icons.picture_as_pdf,
              variant: ButtonVariant.ghost,
              height: 30,
              fontSize: 11,
              onPressed: () {
                PdfService.showPdfPreview('Siparisler_${cust.name}', () => PdfService.generateCustomerOrdersPdf(cust, orders));
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: orders.isEmpty
              ? const Center(
                  child: Text('Bu cariye ait aktif veya tamamlanan sipariş bulunmuyor.', style: TextStyle(color: AppColors.textMuted)),
                )
              : ListView.separated(
                  itemCount: orders.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final ord = orders[i];
                    return InkWell(
                      onTap: () {
                        widget.onNavigate?.call(2); // Satış Masasına Git
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131D2E),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text('${ord.orderId} • ${ord.recipeName}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.open_in_new, size: 14, color: AppColors.accentCyan),
                                  ],
                                ),
                                Text(
                                  'Miktar: ${Formatters.formatKg(ord.targetAmountKg)} | Üretilen: ${Formatters.formatKg(ord.producedAmountKg)} | Sevk: ${Formatters.formatKg(ord.shippedAmountKg)}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(Formatters.formatCurrency(ord.totalWithTax, symbol: ord.currency),
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                                Text('Durum: ${ord.status}', style: const TextStyle(fontSize: 10, color: AppColors.warningOrange)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildShipmentsTab(CustomerModel cust, List<ShipmentModel> shipments) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Cari Sevkiyatları (${shipments.length} İrsaliye)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan),
            ),
            AppButton(
              text: 'Sevkiyat Listesi PDF',
              icon: Icons.picture_as_pdf,
              variant: ButtonVariant.ghost,
              height: 30,
              fontSize: 11,
              onPressed: () {
                PdfService.showPdfPreview('Sevkiyatlar_${cust.name}', () => PdfService.generateCustomerShipmentsPdf(cust, shipments));
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: shipments.isEmpty
              ? const Center(
                  child: Text('Bu cariye yapılmış bir sevkiyat bulunmuyor.', style: TextStyle(color: AppColors.textMuted)),
                )
              : ListView.separated(
                  itemCount: shipments.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final s = shipments[i];
                    return InkWell(
                      onTap: () {
                        widget.onNavigate?.call(4); // Sevkiyat Masasına Git
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131D2E),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text('İrsaliye: ${s.shipmentId} (Araç: ${s.plateNumber})', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.open_in_new, size: 14, color: AppColors.accentCyan),
                                  ],
                                ),
                                Text('Tarih: ${Formatters.formatDateTime(s.shipmentDate)} | Şoför: ${s.driverName}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                            Text(
                              '${Formatters.formatKg(s.totalKg)} (${s.selectedLotNumbers.length} Lot)',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildRecipesTab(CustomerModel cust, List<RecipeModel> recipes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Cariye Tanımlı Reçeteler (${recipes.length} Reçete)',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan),
            ),
            AppButton(
              text: 'Reçeteler Listesi PDF',
              icon: Icons.picture_as_pdf,
              variant: ButtonVariant.ghost,
              height: 30,
              fontSize: 11,
              onPressed: () {
                PdfService.showPdfPreview('Receteler_${cust.name}', () => PdfService.generateCustomerRecipesPdf(cust, recipes));
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: recipes.isEmpty
              ? const Center(
                  child: Text('Bu cariye özel tanımlanmış reçete bulunmuyor.', style: TextStyle(color: AppColors.textMuted)),
                )
              : ListView.separated(
                  itemCount: recipes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final r = recipes[i];
                    return InkWell(
                      onTap: () {
                        widget.onNavigate?.call(3); // Reçete Masasına Git
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131D2E),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text('${r.name} (${r.recipeId})', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.open_in_new, size: 14, color: AppColors.accentCyan),
                                  ],
                                ),
                                Text('Shore: ${r.measuredShore} | Yoğunluk: ${r.measuredDensity} g/cm³ | Özellikler: ${r.properties}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              ],
                            ),
                            Text('${r.items.length} Hammadde', style: const TextStyle(fontSize: 11, color: AppColors.accentCyan)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showAddCustomerDialog(BuildContext context, DatabaseService db) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController(text: 'CARI-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}');
    final taxNoCtrl = TextEditingController();
    final taxOfficeCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final cityCtrl = TextEditingController(text: 'İstanbul');
    String type = 'CUSTOMER';
    String countryType = 'YURT_ICI';
    String currency = 'USD';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Yeni Cari Kartı Oluştur'),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: nameCtrl,
                            decoration: const InputDecoration(labelText: 'Firma / Cari Ünvanı *'),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: codeCtrl,
                            decoration: const InputDecoration(labelText: 'Cari Kodu *'),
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
                            value: type,
                            decoration: const InputDecoration(labelText: 'Cari Tipi'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: const [
                              DropdownMenuItem(value: 'CUSTOMER', child: Text('Müşteri (Alıcı)')),
                              DropdownMenuItem(value: 'SUPPLIER', child: Text('Tedarikçi (Satıcı)')),
                              DropdownMenuItem(value: 'BOTH', child: Text('Hem Müşteri Hem Tedarikçi')),
                            ],
                            onChanged: (val) {
                              if (val != null) setDialogState(() => type = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: countryType,
                            decoration: const InputDecoration(labelText: 'Pazar / Ülke'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: const [
                              DropdownMenuItem(value: 'YURT_ICI', child: Text('Yurt İçi (KDV %20)')),
                              DropdownMenuItem(value: 'YURT_DISI', child: Text('Yurt Dışı / İhracat (KDV %0)')),
                            ],
                            onChanged: (val) {
                              if (val != null) setDialogState(() => countryType = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: taxNoCtrl,
                            decoration: const InputDecoration(labelText: 'Vergi No / TC No'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: taxOfficeCtrl,
                            decoration: const InputDecoration(labelText: 'Vergi Dairesi'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: phoneCtrl,
                            decoration: const InputDecoration(labelText: 'Telefon'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: emailCtrl,
                            decoration: const InputDecoration(labelText: 'E-Posta'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: cityCtrl,
                            decoration: const InputDecoration(labelText: 'Şehir / İlçe'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: currency,
                            decoration: const InputDecoration(labelText: 'Varsayılan Para Birimi'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: const [
                              DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                              DropdownMenuItem(value: 'EUR', child: Text('EUR (€)')),
                              DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)')),
                            ],
                            onChanged: (val) {
                              if (val != null) setDialogState(() => currency = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: addressCtrl,
                      decoration: const InputDecoration(labelText: 'Açık Adres'),
                      maxLines: 2,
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
                  final newCustomer = CustomerModel(
                    customerId: codeCtrl.text.trim(),
                    name: nameCtrl.text.trim(),
                    type: type,
                    countryType: countryType,
                    taxNo: taxNoCtrl.text.trim(),
                    taxOffice: taxOfficeCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    address: addressCtrl.text.trim(),
                    city: cityCtrl.text.trim(),
                    defaultCurrency: currency,
                  );
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(ctx);
                  db.addCustomer(newCustomer);
                  setState(() => _selectedCustomerId = newCustomer.customerId);
                  messenger.showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.successGreen,
                      content: Text('${newCustomer.name} cari kartı başarıyla kaydedildi!'),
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

  void _showEditCustomerDialog(BuildContext context, DatabaseService db, CustomerModel cust) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: cust.name);
    final taxNoCtrl = TextEditingController(text: cust.taxNo);
    final taxOfficeCtrl = TextEditingController(text: cust.taxOffice);
    final phoneCtrl = TextEditingController(text: cust.phone);
    final emailCtrl = TextEditingController(text: cust.email);
    final addressCtrl = TextEditingController(text: cust.address);
    final cityCtrl = TextEditingController(text: cust.city);
    String type = cust.type;
    String countryType = cust.countryType;
    String currency = cust.defaultCurrency;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('Cari Kartı Düzenle (${cust.customerId})'),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: nameCtrl,
                            decoration: const InputDecoration(labelText: 'Firma / Cari Ünvanı *'),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            initialValue: cust.customerId,
                            enabled: false,
                            decoration: const InputDecoration(labelText: 'Cari Kodu (Sabit)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: type,
                            decoration: const InputDecoration(labelText: 'Cari Tipi'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: const [
                              DropdownMenuItem(value: 'CUSTOMER', child: Text('Müşteri (Alıcı)')),
                              DropdownMenuItem(value: 'SUPPLIER', child: Text('Tedarikçi (Satıcı)')),
                              DropdownMenuItem(value: 'BOTH', child: Text('Hem Müşteri Hem Tedarikçi')),
                            ],
                            onChanged: (val) {
                              if (val != null) setDialogState(() => type = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: countryType,
                            decoration: const InputDecoration(labelText: 'Pazar / Ülke'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: const [
                              DropdownMenuItem(value: 'YURT_ICI', child: Text('Yurt İçi (KDV %20)')),
                              DropdownMenuItem(value: 'YURT_DISI', child: Text('Yurt Dışı / İhracat (KDV %0)')),
                            ],
                            onChanged: (val) {
                              if (val != null) setDialogState(() => countryType = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: taxNoCtrl,
                            decoration: const InputDecoration(labelText: 'Vergi No / TC No'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: taxOfficeCtrl,
                            decoration: const InputDecoration(labelText: 'Vergi Dairesi'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: phoneCtrl,
                            decoration: const InputDecoration(labelText: 'Telefon'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: emailCtrl,
                            decoration: const InputDecoration(labelText: 'E-Posta'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: cityCtrl,
                            decoration: const InputDecoration(labelText: 'Şehir / İlçe'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: currency,
                            decoration: const InputDecoration(labelText: 'Varsayılan Para Birimi'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: const [
                              DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                              DropdownMenuItem(value: 'EUR', child: Text('EUR (€)')),
                              DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)')),
                            ],
                            onChanged: (val) {
                              if (val != null) setDialogState(() => currency = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: addressCtrl,
                      decoration: const InputDecoration(labelText: 'Açık Adres'),
                      maxLines: 2,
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
                  final updatedCustomer = cust.copyWith(
                    name: nameCtrl.text.trim(),
                    type: type,
                    countryType: countryType,
                    taxNo: taxNoCtrl.text.trim(),
                    taxOffice: taxOfficeCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    address: addressCtrl.text.trim(),
                    city: cityCtrl.text.trim(),
                    defaultCurrency: currency,
                  );
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(ctx);
                  db.updateCustomer(updatedCustomer);
                  messenger.showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.successGreen,
                      content: Text('${updatedCustomer.name} cari kartı güncellendi!'),
                    ),
                  );
                }
              },
              child: const Text('Güncelle', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddTransactionDialog(BuildContext context, DatabaseService db, CustomerModel cust, {String? defaultType}) {
    final formKey = GlobalKey<FormState>();
    final amountCtrl = TextEditingController();
    final docCtrl = TextEditingController(text: 'MAK-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}');
    final descCtrl = TextEditingController();
    final chequeNumCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final drawerCtrl = TextEditingController();
    DateTime chequeDueDate = DateTime.now().add(const Duration(days: 30));

    String txType = defaultType ?? (cust.type == 'SUPPLIER' ? 'SUPPLIER_PAYMENT' : 'PAYMENT');
    String txCurrency = cust.defaultCurrency;
    String financeMethod = 'CASH'; // 'CASH', 'BANK', 'CHEQUE', 'ENDORSE'
    String? selectedAccountId = db.financeAccounts.isNotEmpty ? db.financeAccounts.first.id : null;
    String? selectedEndorseChequeId;

    final portfolioCheques = db.cheques.where((c) => c.status == 'PORTFOLIO').toList();
    if (portfolioCheques.isNotEmpty) {
      selectedEndorseChequeId = portfolioCheques.first.id;
    }

    double getAutoRate(String from, String to) {
      if (from == to) return 1.0;
      double inUsd = 1.0;
      if (from == 'USD') {
        inUsd = 1.0;
      } else if (from == 'TRY') {
        inUsd = db.usdTrySell > 0 ? 1.0 / db.usdTrySell : 1.0;
      } else if (from == 'EUR') {
        inUsd = db.eurUsd;
      }

      if (to == 'USD') {
        return inUsd;
      } else if (to == 'TRY') {
        return inUsd * db.usdTrySell;
      } else if (to == 'EUR') {
        return db.eurUsd > 0 ? inUsd / db.eurUsd : 1.0;
      }
      return 1.0;
    }

    final rateCtrl = TextEditingController(text: getAutoRate(txCurrency, cust.defaultCurrency).toStringAsFixed(4));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final origAmt = Formatters.parseDouble(amountCtrl.text, 0.0);
          final currRate = Formatters.parseDouble(rateCtrl.text, 1.0);
          final converted = origAmt * currRate;

          final isPaymentOrCollection = txType == 'PAYMENT' || txType == 'SUPPLIER_PAYMENT';

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text('${cust.name} - Finansal İşlem & Tahsilat/Ödeme'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        value: txType,
                        decoration: const InputDecoration(labelText: 'İşlem Türü'),
                        dropdownColor: AppColors.surfaceElevated,
                        items: const [
                          DropdownMenuItem(
                            value: 'PAYMENT',
                            child: Text('🟢 Tahsilat Al (Kasaya / Bankaya Giriş / Çek Alımı)', style: TextStyle(fontSize: 12)),
                          ),
                          DropdownMenuItem(
                            value: 'SUPPLIER_PAYMENT',
                            child: Text('🔴 Tedarikçiye Ödeme (Kasadan Çıkış / Çek Cirolama)', style: TextStyle(fontSize: 12)),
                          ),
                          DropdownMenuItem(
                            value: 'INVOICE',
                            child: Text('📄 Satış Faturası Borç Kaydı', style: TextStyle(fontSize: 12)),
                          ),
                          DropdownMenuItem(
                            value: 'SUPPLIER_PURCHASE',
                            child: Text('📦 Tedarikçi Alımı Alacak Kaydı', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) setDialogState(() => txType = val);
                        },
                      ),
                      const SizedBox(height: 12),

                      // Finans Yöntemi (Kasa, Banka, Çek, Ciro)
                      if (isPaymentOrCollection) ...[
                        DropdownButtonFormField<String>(
                          value: financeMethod,
                          decoration: const InputDecoration(labelText: 'Ödeme / Tahsilat Kanalı'),
                          dropdownColor: AppColors.surfaceElevated,
                          items: [
                            const DropdownMenuItem(value: 'CASH', child: Text('💵 Nakit Kasa')),
                            const DropdownMenuItem(value: 'BANK', child: Text('🏦 Banka Hesabı / Havale / EFT')),
                            if (txType == 'PAYMENT')
                              const DropdownMenuItem(value: 'CHEQUE', child: Text('📑 Müşteri Çeki Girişi (Portföye)'))
                            else ...[
                              const DropdownMenuItem(value: 'ENDORSE', child: Text('🔄 Portföydeki Çeki Cirola')),
                              const DropdownMenuItem(value: 'CHEQUE', child: Text('✍️ Kendi Çekimizi Düzenle / Ver')),
                            ],
                          ],
                          onChanged: (val) {
                            if (val != null) setDialogState(() => financeMethod = val);
                          },
                        ),
                        const SizedBox(height: 12),

                        // Kasa / Banka Seçimi
                        if ((financeMethod == 'CASH' || financeMethod == 'BANK') && db.financeAccounts.isNotEmpty) ...[
                          DropdownButtonFormField<String>(
                            value: selectedAccountId,
                            decoration: const InputDecoration(labelText: 'İlgili Finans Hesabı'),
                            dropdownColor: AppColors.surfaceElevated,
                            items: db.financeAccounts
                                .where((a) => financeMethod == 'CASH' ? a.type == 'CASH' : a.type == 'BANK')
                                .map((a) => DropdownMenuItem(
                                      value: a.id,
                                      child: Text('${a.name} (Bakiye: ${Formatters.formatNumber(a.balance)} ${a.currency})'),
                                    ))
                                .toList(),
                            onChanged: (val) => setDialogState(() => selectedAccountId = val),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Çek Cirolama Seçimi
                        if (financeMethod == 'ENDORSE') ...[
                          if (portfolioCheques.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: AppColors.dangerRed.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                              child: const Text('Portföyde cirolanabilecek müşteri çeki bulunmuyor.', style: TextStyle(color: AppColors.dangerRed, fontSize: 11)),
                            )
                          else
                            DropdownButtonFormField<String>(
                              value: selectedEndorseChequeId,
                              decoration: const InputDecoration(labelText: 'Cirolanacak Portföy Çeki'),
                              dropdownColor: AppColors.surfaceElevated,
                              items: portfolioCheques.map((c) {
                                return DropdownMenuItem(
                                  value: c.id,
                                  child: Text('${c.bankName} - No: ${c.chequeNumber} (${Formatters.formatNumber(c.amount)} ${c.currency}, Vade: ${Formatters.formatDate(c.dueDate)})'),
                                );
                              }).toList(),
                              onChanged: (val) {
                                setDialogState(() {
                                  selectedEndorseChequeId = val;
                                  final ch = portfolioCheques.firstWhere((c) => c.id == val);
                                  amountCtrl.text = ch.amount.toString();
                                  txCurrency = ch.currency;
                                  rateCtrl.text = getAutoRate(ch.currency, cust.defaultCurrency).toStringAsFixed(4);
                                });
                              },
                            ),
                          const SizedBox(height: 12),
                        ],

                        // Yeni Çek Girişi Detayları
                        if (financeMethod == 'CHEQUE') ...[
                          Row(
                            children: [
                              Expanded(child: TextFormField(controller: chequeNumCtrl, decoration: const InputDecoration(labelText: 'Çek No *'))),
                              const SizedBox(width: 8),
                              Expanded(child: TextFormField(controller: bankCtrl, decoration: const InputDecoration(labelText: 'Banka Adı *'))),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextFormField(controller: drawerCtrl, decoration: const InputDecoration(labelText: 'Keşideci (Firma Adı)')),
                          const SizedBox(height: 8),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Vade Tarihi', style: TextStyle(fontSize: 12)),
                            subtitle: Text(Formatters.formatDate(chequeDueDate), style: const TextStyle(fontWeight: FontWeight.bold)),
                            trailing: const Icon(Icons.calendar_today, size: 18),
                            onTap: () async {
                              final p = await showDatePicker(
                                context: context,
                                initialDate: chequeDueDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (p != null) setDialogState(() => chequeDueDate = p);
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],

                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              value: txCurrency,
                              decoration: const InputDecoration(labelText: 'Para Birimi'),
                              dropdownColor: AppColors.surfaceElevated,
                              items: const [
                                DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)')),
                                DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                                DropdownMenuItem(value: 'EUR', child: Text('EUR (€)')),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setDialogState(() {
                                    txCurrency = val;
                                    rateCtrl.text = getAutoRate(val, cust.defaultCurrency).toStringAsFixed(4);
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: amountCtrl,
                              decoration: InputDecoration(labelText: 'İşlem Tutarı ($txCurrency) *'),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setDialogState(() {}),
                              validator: (v) {
                                if (v == null || Formatters.parseDouble(v) <= 0) return 'Geçerli tutar girin';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: rateCtrl,
                              decoration: InputDecoration(
                                labelText: '📌 İşlem Kuru / Parite ($txCurrency ➔ ${cust.defaultCurrency})',
                                helperText: 'Canlı kurdan gelir, dilediğiniz kuru elle yazabilirsiniz',
                                prefixIcon: const Icon(Icons.currency_exchange, size: 16, color: AppColors.accentCyan),
                              ),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setDialogState(() {}),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: docCtrl,
                              decoration: const InputDecoration(labelText: 'Belge No'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.accentCyan.withOpacity(0.4)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Cari Hesabına İşlenecek (${cust.defaultCurrency}):',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                            Text(
                              Formatters.formatCurrency(converted, symbol: cust.defaultCurrency),
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      TextFormField(
                        controller: descCtrl,
                        decoration: const InputDecoration(labelText: 'Açıklama (Örn: Havale, Çek tahsilatı vb.)'),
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
                onPressed: () async {
                  if (formKey.currentState?.validate() == true) {
                    final originalAmount = Formatters.parseDouble(amountCtrl.text);
                    final rate = Formatters.parseDouble(rateCtrl.text, 1.0);
                    final description = descCtrl.text.trim();
                    final docNo = docCtrl.text.trim();

                    if (txType == 'PAYMENT') {
                      ChequeModel? newCheque;
                      if (financeMethod == 'CHEQUE') {
                        newCheque = ChequeModel(
                          id: 'CHK-${DateTime.now().millisecondsSinceEpoch}',
                          chequeNumber: chequeNumCtrl.text.trim(),
                          type: 'CUSTOMER',
                          status: 'PORTFOLIO',
                          amount: originalAmount,
                          currency: txCurrency,
                          exchangeRate: rate,
                          dueDate: chequeDueDate,
                          issueDate: DateTime.now(),
                          bankName: bankCtrl.text.trim(),
                          drawerName: drawerCtrl.text.trim(),
                          fromCustomerId: cust.customerId,
                          fromCustomerName: cust.name,
                        );
                      }

                      await db.executeCustomerCollection(
                        customerId: cust.customerId,
                        collectionMethod: financeMethod,
                        amount: originalAmount,
                        currency: txCurrency,
                        accountId: selectedAccountId,
                        newCheque: newCheque,
                        documentNo: docNo,
                        description: description,
                        exchangeRate: rate,
                      );
                    } else if (txType == 'SUPPLIER_PAYMENT') {
                      ChequeModel? ownCheque;
                      if (financeMethod == 'CHEQUE') {
                        ownCheque = ChequeModel(
                          id: 'CHK-${DateTime.now().millisecondsSinceEpoch}',
                          chequeNumber: chequeNumCtrl.text.trim(),
                          type: 'OWN',
                          status: 'PORTFOLIO',
                          amount: originalAmount,
                          currency: txCurrency,
                          exchangeRate: rate,
                          dueDate: chequeDueDate,
                          issueDate: DateTime.now(),
                          bankName: bankCtrl.text.trim(),
                          drawerName: 'EKMEN ERP (Kendi Çekimiz)',
                          endorsedToCustomerId: cust.customerId,
                          endorsedToCustomerName: cust.name,
                        );
                      }

                      await db.executeCustomerPayment(
                        customerId: cust.customerId,
                        paymentMethod: financeMethod == 'ENDORSE' ? 'ENDORSE_CHEQUE' : (financeMethod == 'CHEQUE' ? 'OWN_CHEQUE' : financeMethod),
                        amount: originalAmount,
                        currency: txCurrency,
                        accountId: selectedAccountId,
                        endorseChequeId: selectedEndorseChequeId,
                        ownCheque: ownCheque,
                        documentNo: docNo,
                        description: description,
                        exchangeRate: rate,
                      );
                    } else {
                      final convertedAmount = originalAmount * rate;
                      final isDebit = txType == 'INVOICE';
                      final tx = CustomerTransaction(
                        id: 'TX-${DateTime.now().millisecondsSinceEpoch}',
                        date: DateTime.now(),
                        type: txType,
                        documentNo: docNo,
                        description: description,
                        debit: isDebit ? convertedAmount : 0.0,
                        credit: !isDebit ? convertedAmount : 0.0,
                        currency: cust.defaultCurrency,
                        originalAmount: originalAmount,
                        originalCurrency: txCurrency,
                        exchangeRate: rate,
                      );
                      db.addCustomerTransaction(cust.customerId, tx);
                    }

                    if (ctx.mounted) Navigator.pop(ctx);
                  }
                },
                child: const Text('Hareketi Kaydet', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  // Cariyi Silme Dialogu (Reçete, Sipariş ve Bakiye Kontrolleri ile)
  void _showDeleteCustomerDialog(BuildContext context, DatabaseService db, CustomerModel cust) {
    final activeOrders = db.orders.where((o) =>
        (o.customerId == cust.customerId || o.customerName.toLowerCase() == cust.name.toLowerCase()) &&
        o.status != 'COMPLETED' &&
        o.status != 'CANCELLED').toList();

    final custRecipes = db.recipes.where((r) =>
        r.customerName.toLowerCase() == cust.name.toLowerCase()).toList();

    final hasBalance = cust.calculatedBalance.abs() > 0.01;
    final hasTx = cust.transactions.isNotEmpty;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.dangerRed),
            SizedBox(width: 8),
            Text('Cari Hesabı Sil'),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${cust.name} (${cust.customerId}) carisini sistemden silmek istediğinize emin misiniz?',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 12),
              if (activeOrders.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.dangerRed.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.dangerRed),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '⚠️ DİKKAT: Bu cariye ait ${activeOrders.length} adet devam eden sipariş bulunmaktadır!',
                        style: const TextStyle(color: AppColors.dangerRed, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        activeOrders.map((o) => o.orderId).join(', '),
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              if (custRecipes.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.warningOrange.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.warningOrange),
                  ),
                  child: Text(
                    '⚠️ Bilgi: Bu cariye atanmış ${custRecipes.length} adet özel reçete bulunmaktadır (${custRecipes.take(3).map((r) => r.name).join(", ")}...).',
                    style: const TextStyle(color: AppColors.warningOrange, fontSize: 12),
                  ),
                ),
              if (hasBalance || hasTx)
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    'ℹ️ Bu carinin ${cust.transactions.length} adet muhasebe hareketi mevcuttur. Silindiğinde cari kartı Firestore veritabanından kalıcı olarak kaldırılacaktır.',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ),
              const Text(
                'Bu işlem geri alınamaz.',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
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
              Navigator.pop(ctx);
              db.deleteCustomer(cust.customerId);
              setState(() {
                if (_selectedCustomerId == cust.customerId) {
                  _selectedCustomerId = null;
                }
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.dangerRed,
                  content: Text('${cust.name} carisi başarıyla silindi.'),
                ),
              );
            },
            child: const Text('Evet, Cariyi Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
