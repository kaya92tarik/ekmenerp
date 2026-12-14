import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/order_status_counter_bar.dart';
import '../../models/order_model.dart';
import '../../models/recipe_model.dart';
import '../../models/customer_model.dart';
import '../../models/proforma_settings_model.dart';
import '../../services/database_service.dart';
import '../../services/cost_calculator_service.dart';
import '../../services/pdf_service.dart';
import '../../models/maturity_calculation_model.dart';
import '../../models/cheque_model.dart';

class SalesView extends StatefulWidget {
  final Function(int)? onNavigate;

  const SalesView({super.key, this.onNavigate});

  @override
  State<SalesView> createState() => _SalesViewState();
}

class _SalesViewState extends State<SalesView> {
  // Seçimler
  CustomerModel? _selectedCustomer;
  RecipeModel? _selectedRecipe;
  String _currency = 'USD';
  double _taxRatePct = 20.0;
  bool _isExport = false;

  // Başlangıçta boş gelen metin alanları (Kullanıcı doldurur)
  final TextEditingController _targetKgCtrl = TextEditingController();
  final TextEditingController _grossProfitCtrl = TextEditingController();
  final TextEditingController _paymentTermDaysCtrl = TextEditingController();
  final TextEditingController _monthlyTermRateCtrl = TextEditingController();
  final TextEditingController _paymentTermsNoteCtrl = TextEditingController(text: 'PEŞİN / BANKA HAVALESİ');
  final TextEditingController _productDescCtrl = TextEditingController();
  final TextEditingController _validityDaysCtrl = TextEditingController(text: '15');
  final TextEditingController _deliveryTypeCtrl = TextEditingController(text: 'Fabrika Teslim (EXW)');
  final TextEditingController _deliveryLeadTimeCtrl = TextEditingController(text: '3 - 5 İş Günü');

  // Çoklu Ürün Kalemleri Listesi
  final List<OrderItemModel> _quoteItems = [];

  // Kalem Düzenleme İndeksi (null: Yeni Kalem Ekleme Modu, int: Seçili Kalemi Düzenleme Modu)
  int? _editingQuoteItemIndex;

  // Hammadde İhtiyaç Listesi İçin Seçili Kalemlerin İndeksleri
  final Set<int> _selectedItemIndexesForMaterialReq = {};

  // Teklife Tanımlı Müşteri Çek / Ödeme Planı Kalemleri
  final List<MaturityItem> _quoteCheques = [];

  // Manuel / Özel Döviz Kurları (Kullanıcı dilediğinde teklif ve simülasyonda düzenleyebilir)
  double? _customUsdTry;
  double? _customEurUsd;

  // Proformada Gösterilecek Seçili Banka Şablonları ID'leri
  final Set<String> _selectedBankIds = {};

  // Reçetedeki hammaddelere teklif özelinde geçici fiyat atama haritası
  final Map<String, double> _customMaterialPrices = {};

  // Sekmeler & Filtreler
  int _selectedTab = 0; // 0: Teklifler, 1: Aktif Siparişler, 2: Sipariş Arşivi
  String _archiveSearch = '';
  String _archiveCustomer = 'Tümü';
  String _archiveStatus = 'Tümü';

  // Reçete bazlı son kullanılan brüt kâr hafızası
  final Map<String, double> _recipeLastGrossProfit = {};

  @override
  void initState() {
    super.initState();
    _loadLastGrossProfits();
  }

  Future<void> _loadLastGrossProfits() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString('ekmen_recipe_last_gross_profit');
      if (str != null && str.isNotEmpty) {
        final Map<String, dynamic> decoded = jsonDecode(str);
        decoded.forEach((k, v) {
          if (v is num) _recipeLastGrossProfit[k] = v.toDouble();
        });
        if (mounted && _selectedRecipe != null && _grossProfitCtrl.text.isEmpty && _recipeLastGrossProfit.containsKey(_selectedRecipe!.recipeId)) {
          setState(() {
            _grossProfitCtrl.text = _recipeLastGrossProfit[_selectedRecipe!.recipeId]!
                .toStringAsFixed(3)
                .replaceAll(RegExp(r'0+$'), '')
                .replaceAll(RegExp(r'\.$'), '');
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _saveRecipeGrossProfit(String recipeId, double val) async {
    _recipeLastGrossProfit[recipeId] = val;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_recipe_last_gross_profit', jsonEncode(_recipeLastGrossProfit));
    } catch (_) {}
  }

  @override
  void dispose() {
    _targetKgCtrl.dispose();
    _grossProfitCtrl.dispose();
    _paymentTermDaysCtrl.dispose();
    _monthlyTermRateCtrl.dispose();
    _paymentTermsNoteCtrl.dispose();
    _productDescCtrl.dispose();
    _validityDaysCtrl.dispose();
    _deliveryTypeCtrl.dispose();
    _deliveryLeadTimeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        // Otomatik varsayılan seçimler (Sadece müşteri ve reçete referansı için)
        if (_selectedCustomer == null && db.customers.isNotEmpty) {
          _selectedCustomer = db.customers.first;
          _isExport = _selectedCustomer?.countryType == 'YURT_DISI';
          _taxRatePct = _isExport ? 0.0 : 20.0;
          _currency = _selectedCustomer?.defaultCurrency ?? 'USD';
        }
        if (_selectedRecipe == null && db.recipes.isNotEmpty) {
          _selectedRecipe = db.recipes.first;
        }

        // Banka şablonu varsayılan seçimi (Eğer hiç seçilmemişse varsayılan seçili olanları al)
        if (_selectedBankIds.isEmpty && db.proformaBankTemplates.isNotEmpty) {
          for (final b in db.proformaBankTemplates) {
            if (b.isSelected) _selectedBankIds.add(b.id);
          }
          if (_selectedBankIds.isEmpty) {
            _selectedBankIds.add(db.proformaBankTemplates.first.id);
          }
        }

        // Hammadde Maliyeti Hesabı (Özel geçici fiyatlar veya güncel piyasa fiyatları)
        final effectiveMaterials = db.rawMaterials.map((m) {
          if (_customMaterialPrices.containsKey(m.materialId)) {
            return m.copyWith(currentMarketPrice: _customMaterialPrices[m.materialId]!);
          }
          return m;
        }).toList();

        final rawCost = _selectedRecipe != null
            ? CostCalculatorService.calculateRecipeUnitCost(
                recipe: _selectedRecipe!,
                materials: effectiveMaterials,
                targetCurrency: _currency,
                usdTry: db.usdTrySell,
                eurUsd: db.eurUsd,
              )
            : 0.0;
        // Kullanıcı girişleri (Boş ise 0)
        final activeKg = Formatters.parseDouble(_targetKgCtrl.text, 0.0);
        final activeProfit = Formatters.parseDouble(_grossProfitCtrl.text, 0.0);
        final termDays = int.tryParse(_paymentTermDaysCtrl.text.trim()) ?? 0;
        final monthlyTermRate = Formatters.parseDouble(_monthlyTermRateCtrl.text, 0.0);

        final cashPrice = rawCost + activeProfit;

        // Doğru Vade Formülü:
        // Peşin Satış Fiyatı * (30 Günlük Vade Oranı / 100) * (Vade Gün Sayısı / 30)
        final termInterestPerKg = (termDays > 0 && monthlyTermRate > 0 && cashPrice > 0)
            ? cashPrice * ((monthlyTermRate / 100.0) * (termDays / 30.0))
            : 0.0;

        final vadeliUnitPrice = cashPrice + termInterestPerKg;
        // Erken yuvarlama yapılmadan tam çarpım hassasiyeti korunur
        final activeItemSubtotal = activeKg * vadeliUnitPrice;

        // Çoklu Kalemler veya Aktif Tekil Giriş Toplamları
        final double totalKg;
        final double subtotal;

        if (_quoteItems.isNotEmpty) {
          totalKg = _quoteItems.fold(0.0, (s, i) => s + i.targetAmountKg);
          subtotal = _quoteItems.fold(0.0, (s, i) => s + (i.targetAmountKg * i.unitPrice));
        } else {
          totalKg = activeKg;
          subtotal = activeItemSubtotal;
        }

        final taxAmount = subtotal * (_taxRatePct / 100.0);
        final totalWithTax = subtotal + taxAmount;

        final isMobile = MediaQuery.of(context).size.width < 900;

        return SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              const Text(
                'SATIŞ, TEKLİF MASASI VE SİPARİŞ HAVUZU',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Çoklu Ürün Desteği, Müşteri Reçeteleri Önceliği, Doğru Vade Çarpanı, Şablonlu Proforma PDF Önizleme',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),

              // Teklif Simülatör Kartı
              DarkCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('HIZLI TEKLİF VE PROFORMA HESAPLAMA MASASI',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton.icon(
                              icon: const Icon(Icons.account_balance, size: 15),
                              label: const Text('Banka & Şart Şablonları', style: TextStyle(fontSize: 11)),
                              onPressed: () => _showManageBankTemplatesModal(context, db),
                            ),
                            TextButton.icon(
                              icon: const Icon(Icons.local_shipping_outlined, size: 15),
                              label: const Text('Teslimat Şablonları', style: TextStyle(fontSize: 11)),
                              onPressed: () => _showManageDeliveryTemplatesModal(context, db),
                            ),
                            if (_selectedRecipe != null)
                              TextButton.icon(
                                icon: const Icon(Icons.tune, size: 15),
                                label: const Text('Hammadde Fiyatları', style: TextStyle(fontSize: 11)),
                                onPressed: () => _showCustomMaterialPriceModal(context, db, _selectedRecipe!),
                              ),
                            if (_customMaterialPrices.isNotEmpty)
                              TextButton(
                                onPressed: () => setState(() => _customMaterialPrices.clear()),
                                child: const Text('Fiyatları Sıfırla', style: TextStyle(fontSize: 11, color: AppColors.warningOrange)),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    // Form Alanları ve Çıktı Kutusu
                    if (isMobile) ...[
                      _buildSalesForm(context, db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                      const SizedBox(height: 16),
                      _buildSummaryCard(rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice, totalKg, subtotal, taxAmount, totalWithTax, db, isMobile: true),
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Sol Form Alanları (Flex: 3)
                          Expanded(
                            flex: 3,
                            child: _buildSalesForm(context, db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                          ),
                          const SizedBox(width: 20),

                          // Sağ Tutar Çıktı Kutusu (Flex: 2)
                          Expanded(
                            flex: 2,
                            child: _buildSummaryCard(rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice, totalKg, subtotal, taxAmount, totalWithTax, db, isMobile: false),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Sekmeler: Teklifler / Aktif Siparişler / Sipariş Arşivi
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text('Hazırlanan Teklifler (${db.orders.where((o) => o.status == 'QUOTE').length})'),
                      selected: _selectedTab == 0,
                      selectedColor: AppColors.primaryBlue.withOpacity(0.3),
                      onSelected: (val) => setState(() => _selectedTab = 0),
                    ),
                    const SizedBox(width: 10),
                    ChoiceChip(
                      label: Text('Aktif Siparişler (${db.orders.where((o) => o.status != 'QUOTE' && o.status != 'COMPLETED' && o.status != 'CANCELLED').length})'),
                      selected: _selectedTab == 1,
                      selectedColor: AppColors.accentCyan.withOpacity(0.3),
                      onSelected: (val) => setState(() => _selectedTab = 1),
                    ),
                    const SizedBox(width: 10),
                    ChoiceChip(
                      label: Text('Tüm Siparişler & Geçmiş Arşiv (${db.orders.length})'),
                      selected: _selectedTab == 2,
                      selectedColor: AppColors.surfaceElevated,
                      onSelected: (val) => setState(() => _selectedTab = 2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_selectedTab == 0) _buildQuotesSection(context, db),
              if (_selectedTab == 1) _buildActiveOrdersSection(context, db),
              if (_selectedTab == 2) _buildOrderArchiveSection(context, db),
            ],
          ),
        );
      },
    );
  }

  /// Satış ve Teklif Giriş Formu
  Widget _buildSalesForm(
    BuildContext context,
    DatabaseService db,
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Satır: Müşteri (Aramalı Seçim) & Teklif Para Birimi & KDV Oranı
        Row(
          children: [
            // Müşteri (Cari Kartı) - Tıklanınca Arama Modalı Açılır
            Expanded(
              flex: 2,
              child: InkWell(
                onTap: () => _showCustomerSearchModal(context, db),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Müşteri (Cari Kartı) * (Tıkla ve Ara)',
                    suffixIcon: Icon(Icons.search, size: 18),
                  ),
                  child: Text(
                    _selectedCustomer != null
                        ? '${_selectedCustomer!.name} (${_selectedCustomer!.countryType == 'YURT_DISI' ? 'İhracat' : 'Yurtiçi'})'
                        : 'Müşteri Seçin...',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _selectedCustomer != null ? AppColors.textPrimary : AppColors.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Para Birimi
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _currency,
                decoration: const InputDecoration(labelText: 'Para Birimi'),
                dropdownColor: AppColors.surfaceElevated,
                items: const [
                  DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                  DropdownMenuItem(value: 'EUR', child: Text('EUR (€)')),
                  DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _currency = val);
                },
              ),
            ),
            const SizedBox(width: 10),

            // KDV Oranı
            Expanded(
              child: TextFormField(
                key: ValueKey(_taxRatePct),
                initialValue: _taxRatePct.toStringAsFixed(0),
                decoration: InputDecoration(
                  labelText: 'KDV (%)',
                  helperText: _isExport ? 'İhracat (%0)' : 'Yurtiçi (%20)',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (val) {
                  final p = Formatters.parseDouble(val, 20.0);
                  setState(() => _taxRatePct = p);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 2. Satır: Vade Gün Sayısı, 30 Günlük Vade Oranı (%), Hesaplanan Vade Farkı
        Row(
          children: [
            // Vade Gün (Başlangıçta Boş)
            Expanded(
              child: TextFormField(
                controller: _paymentTermDaysCtrl,
                decoration: const InputDecoration(
                  labelText: 'Vade (Gün) *',
                  hintText: 'Örn: 90',
                  helperText: 'Vade gün sayısı',
                ),
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),

            // 30 Günlük Vade Oranı (%) (Başlangıçta Boş)
            Expanded(
              child: TextFormField(
                controller: _monthlyTermRateCtrl,
                decoration: const InputDecoration(
                  labelText: '30 Günlük Vade Oranı (%) *',
                  hintText: 'Örn: 5',
                  helperText: 'Aylık faiz oranı',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),

            // Hesaplanan Vade Farkı Çıktısı
            Expanded(
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Vade Farkı ($_currency/kg)',
                  helperText: '30 günlük orana göre hesaplandı',
                ),
                child: Text(
                  '+${Formatters.formatUnitPrice(termInterestPerKg, symbol: '$_currency/kg')}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. Satır: Ödeme Şartı ve Banka Şablonu Hızlı Seçici
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _paymentTermsNoteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Proforma Ödeme Şekli Açıklaması',
                  hintText: 'Örn: PEŞİN / BANKA HAVALESİ veya 90 GÜN VADELİ ÇEK',
                  helperText: 'Proforma çıktısında yer alacak ödeme şartı',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.account_balance, size: 16),
                label: Text('Bankalar (${_selectedBankIds.length} Seçili)', style: const TextStyle(fontSize: 11)),
                onPressed: () => _showManageBankTemplatesModal(context, db),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 4. Satır: Teslimat Şekli, Teslimat Süresi ve Teklif Geçerlilik Süresi
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _deliveryTypeCtrl,
                decoration: InputDecoration(
                  labelText: 'Teslimat Şekli',
                  hintText: 'Örn: Fabrika Teslim (EXW)',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.tune, size: 18, color: AppColors.accentCyan),
                    tooltip: 'Teslimat Şablonlarını Yönet & Seç',
                    onPressed: () => _showManageDeliveryTemplatesModal(context, db),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _deliveryLeadTimeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Teslimat Süresi',
                  hintText: 'Örn: 3 - 5 İş Günü',
                  helperText: 'Termin süresi',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextFormField(
                controller: _validityDaysCtrl,
                decoration: const InputDecoration(
                  labelText: 'Geçerlilik (Gün)',
                  hintText: 'Örn: 15',
                  helperText: 'Teklif geçerlilik süresi',
                ),
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const Divider(height: 24),

        // Ürün Ekleme Bölümü (Çoklu Ürün Kalemi Ekleme)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated.withOpacity(0.5),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('TEKLİF ÜRÜN KALEMİ EKLE',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.accentCyan)),
                  if (_selectedRecipe != null)
                    Text(
                      'Hammadde Maliyeti: ${Formatters.formatUnitPrice(rawCost, symbol: '$_currency/kg')}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Kalem Düzenleme Modu Bilgilendirme Bannerı
              if (_editingQuoteItemIndex != null && _editingQuoteItemIndex! < _quoteItems.length)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.warningOrange.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.warningOrange.withOpacity(0.5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.edit_note, size: 20, color: AppColors.warningOrange),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'DÜZENLEME MODU: Kalem #${_editingQuoteItemIndex! + 1} (${_quoteItems[_editingQuoteItemIndex!].displayDescription}) Düzenleniyor',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.warningOrange),
                            ),
                            const Text(
                              'Değerleri değiştirerek maliyet ve fiyatı canlı gözden geçirin. Değişikliği kaydetmek için "Değişikliği Kaydet"e basın.',
                              style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.close, size: 14, color: AppColors.textMuted),
                        label: const Text('İptal / Yeni Kaleme Geç', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                        onPressed: _handleCancelQuoteItemEdit,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppColors.border.withOpacity(0.8)),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        ),
                      ),
                    ],
                  ),
                ),

              // 1. Satır: Reçete Seçici & Manuel Düzenlenebilir Ürün Açıklaması
              Row(
                children: [
                  // Reçete Seçici (Müşteri Reçeteleri Öncelikli)
                  Expanded(
                    flex: 4,
                    child: InkWell(
                      onTap: () => _showRecipeSearchModal(context, db),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Reçete / Formülasyon * (Tıkla ve Ara)',
                          suffixIcon: Icon(Icons.search, size: 18),
                        ),
                        child: Text(
                          _selectedRecipe != null
                              ? '${_selectedRecipe!.name} (${_selectedRecipe!.measuredShore} - ${_selectedRecipe!.measuredDensity} g/cm³)'
                              : 'Reçete Seçin...',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _selectedRecipe != null ? AppColors.textPrimary : AppColors.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Manuel Düzenlenebilir Ürün Açıklaması
                  Expanded(
                    flex: 6,
                    child: TextFormField(
                      controller: _productDescCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Ürün Açıklaması (Proforma Çıktısı) *',
                        hintText: 'Örn: EKP 715 SİYAH KABLO KILIFI',
                        helperText: 'Proformada yer alacak ürün tanımı',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 2. Satır: Talep Miktarı, Brüt Kâr Marjı, Kalem Ekle / Düzenle Butonları
              Row(
                children: [
                  // Talep Miktarı (KG) (Başlangıçta Boş)
                  Expanded(
                    child: TextFormField(
                      controller: _targetKgCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Talep Miktarı (KG) *',
                        hintText: 'Örn: 5000',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Brüt Kâr Marjı ($/kg) (Son Girilen Hatırlanır ve Ufak Not Gösterilir)
                  Expanded(
                    child: TextFormField(
                      controller: _grossProfitCtrl,
                      decoration: InputDecoration(
                        labelText: 'Brüt Kâr ($_currency/kg) *',
                        hintText: 'Örn: 0.200',
                        helperText: (_selectedRecipe != null && _recipeLastGrossProfit.containsKey(_selectedRecipe!.recipeId))
                            ? 'Son kâr: ${Formatters.formatNumber3(_recipeLastGrossProfit[_selectedRecipe!.recipeId]!)} $_currency/kg'
                            : 'Birim kâr marjı',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (val) {
                        final p = Formatters.parseDouble(val, -1.0);
                        if (_selectedRecipe != null && p >= 0) {
                          _saveRecipeGrossProfit(_selectedRecipe!.recipeId, p);
                        }
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Kalem Ekle veya Düzenleme Modunda 2 Onaylı Kaydet / İptal Butonları
                  if (_editingQuoteItemIndex == null) ...[
                    AppButton(
                      text: '+ Kalem Ekle',
                      icon: Icons.add,
                      variant: ButtonVariant.primary,
                      height: 48,
                      fontSize: 12,
                      onPressed: () => _handleAddItemToQuote(rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                    ),
                  ] else ...[
                    AppButton(
                      text: 'Değişikliği Kaydet (Kalem #${_editingQuoteItemIndex! + 1})',
                      icon: Icons.check,
                      variant: ButtonVariant.success,
                      height: 48,
                      fontSize: 12,
                      onPressed: () => _handleSaveQuoteItemEdit(rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      text: 'İptal',
                      icon: Icons.cancel_outlined,
                      variant: ButtonVariant.ghost,
                      height: 48,
                      fontSize: 12,
                      onPressed: _handleCancelQuoteItemEdit,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Teklif Kalemleri Tablosu (Birden fazla ürün)
        if (_quoteItems.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: _quoteItems.isNotEmpty && _selectedItemIndexesForMaterialReq.length == _quoteItems.length,
                    activeColor: AppColors.accentCyan,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedItemIndexesForMaterialReq.clear();
                          _selectedItemIndexesForMaterialReq.addAll(List.generate(_quoteItems.length, (i) => i));
                        } else {
                          _selectedItemIndexesForMaterialReq.clear();
                        }
                      });
                    },
                  ),
                  Text(
                    'TEKLİF KALEMLERİ (${_quoteItems.length} ÜRÜN${_selectedItemIndexesForMaterialReq.isNotEmpty ? ' • ${_selectedItemIndexesForMaterialReq.length} SEÇİLİ' : ''})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AppButton(
                    text: '📋 Hammadde İhtiyaç Listesi (PDF)',
                    icon: Icons.picture_as_pdf,
                    variant: ButtonVariant.secondary,
                    height: 32,
                    fontSize: 11,
                    onPressed: () => _handlePreviewMaterialRequirements(db),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.delete_sweep, size: 16, color: AppColors.dangerRed),
                    label: const Text('Tümünü Temizle', style: TextStyle(fontSize: 11, color: AppColors.dangerRed)),
                    onPressed: () {
                      setState(() {
                        _quoteItems.clear();
                        _selectedItemIndexesForMaterialReq.clear();
                        _editingQuoteItemIndex = null;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: Table(
              columnWidths: const {
                0: FixedColumnWidth(36),  // Seçim Checkbox
                1: FixedColumnWidth(30),  // No
                2: FlexColumnWidth(),     // Reçete / Açıklama
                3: FixedColumnWidth(85),  // Miktar
                4: FixedColumnWidth(95),  // Birim Fiyat
                5: FixedColumnWidth(105), // Tutar
                6: FixedColumnWidth(105), // İşlemler (Düzenle, Finans, Sil)
              },
              children: [
                const TableRow(
                  decoration: BoxDecoration(color: AppColors.surfaceElevated),
                  children: [
                    Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Center(child: Icon(Icons.checklist, size: 14, color: AppColors.accentCyan))),
                    Padding(padding: EdgeInsets.all(8), child: Text('No', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11), textAlign: TextAlign.center)),
                    Padding(padding: EdgeInsets.all(8), child: Text('Ürün Açıklaması / Reçete', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    Padding(padding: EdgeInsets.all(8), child: Text('Miktar (KG)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11), textAlign: TextAlign.right)),
                    Padding(padding: EdgeInsets.all(8), child: Text('Birim Fiyat', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11), textAlign: TextAlign.right)),
                    Padding(padding: EdgeInsets.all(8), child: Text('Tutar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11), textAlign: TextAlign.right)),
                    Padding(padding: EdgeInsets.all(8), child: Text('İşlemler', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11), textAlign: TextAlign.center)),
                  ],
                ),
                ...List.generate(_quoteItems.length, (idx) {
                  final it = _quoteItems[idx];
                  final isEditingThis = _editingQuoteItemIndex == idx;
                  return TableRow(
                    decoration: BoxDecoration(
                      color: isEditingThis ? AppColors.accentCyan.withOpacity(0.08) : null,
                      border: Border(
                        bottom: BorderSide(color: AppColors.border.withOpacity(0.5)),
                        left: isEditingThis ? const BorderSide(color: AppColors.accentCyan, width: 3) : BorderSide.none,
                      ),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Center(
                          child: Checkbox(
                            value: _selectedItemIndexesForMaterialReq.contains(idx),
                            activeColor: AppColors.accentCyan,
                            onChanged: (val) {
                              setState(() {
                                if (val == true) {
                                  _selectedItemIndexesForMaterialReq.add(idx);
                                } else {
                                  _selectedItemIndexesForMaterialReq.remove(idx);
                                }
                              });
                            },
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          '${idx + 1}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isEditingThis ? FontWeight.bold : FontWeight.normal,
                            color: isEditingThis ? AppColors.accentCyan : null,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(it.displayDescription, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                ),
                                if (isEditingThis)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: AppColors.warningOrange.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: const Text('DÜZENLENİYOR', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: AppColors.warningOrange)),
                                  ),
                              ],
                            ),
                            if (it.recipeName != it.displayDescription)
                              Text('Reçete: ${it.recipeName}', style: const TextStyle(fontSize: 9, color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      Padding(padding: const EdgeInsets.all(8), child: Text(Formatters.formatInt(it.targetAmountKg.round()), style: const TextStyle(fontSize: 11), textAlign: TextAlign.right)),
                      Padding(padding: const EdgeInsets.all(8), child: Text(Formatters.formatUnitPrice(it.unitPrice, symbol: _currency), style: const TextStyle(fontSize: 11), textAlign: TextAlign.right)),
                      Padding(padding: const EdgeInsets.all(8), child: Text(Formatters.formatCurrency(it.targetAmountKg * it.unitPrice, symbol: _currency), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold), textAlign: TextAlign.right)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_note, size: 18, color: AppColors.accentCyan),
                              tooltip: 'Kalemi Düzenle / Yukarı Çağır',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () => _handleEditQuoteItem(idx, db),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              icon: const Icon(Icons.analytics_outlined, size: 16, color: AppColors.warningOrange),
                              tooltip: 'Finansal Değer Analizi',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () => _showItemFinancialDetails(context, it),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline, size: 16, color: AppColors.dangerRed),
                              tooltip: 'Kalemi Çıkar',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: () {
                                setState(() {
                                  _quoteItems.removeAt(idx);
                                  _selectedItemIndexesForMaterialReq.remove(idx);
                                  if (_editingQuoteItemIndex == idx) {
                                    _editingQuoteItemIndex = null;
                                  } else if (_editingQuoteItemIndex != null && _editingQuoteItemIndex! > idx) {
                                    _editingQuoteItemIndex = _editingQuoteItemIndex! - 1;
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated.withOpacity(0.2),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border.withOpacity(0.5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 16, color: AppColors.accentCyan),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Birden fazla ürün eklemek için yukarıdan reçete ve miktar seçip "+ Kalem Ekle" butonuna basabilirsiniz. Tek ürün için formdaki değerler doğrudan kullanılabilir.',
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ),
                if (_selectedRecipe != null && (double.tryParse(_targetKgCtrl.text) ?? 0) > 0) ...[
                  const SizedBox(width: 8),
                  AppButton(
                    text: '📋 Hammadde İhtiyacını Gör (PDF)',
                    icon: Icons.picture_as_pdf,
                    variant: ButtonVariant.secondary,
                    height: 30,
                    fontSize: 11,
                    onPressed: () => _handlePreviewMaterialRequirements(db),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Sağ Tutar Özeti ve Aksiyon Butonları
  Widget _buildSummaryCard(
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
    double totalKg,
    double subtotal,
    double taxAmount,
    double totalWithTax,
    DatabaseService db, {
    required bool isMobile,
  }) {
    final termDays = int.tryParse(_paymentTermDaysCtrl.text.trim()) ?? 0;

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 18),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.accentCyan.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('HESAPLANAN BİRİM SATIŞ FİYATI (KDV HARİÇ)',
              style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
          const SizedBox(height: 4),
          Text(
            _quoteItems.isNotEmpty
                ? '${_quoteItems.length} Kalem Ürün'
                : Formatters.formatUnitPrice(vadeliUnitPrice, symbol: '$_currency/kg'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
          ),
          const Divider(height: 14),

          if (_quoteItems.isEmpty) ...[
            _buildSummaryItem('Hammadde Maliyeti:', Formatters.formatUnitPrice(rawCost, symbol: '$_currency/kg')),
            _buildSummaryItem('Peşin Satış Fiyatı:', Formatters.formatUnitPrice(cashPrice, symbol: '$_currency/kg')),
            _buildSummaryItem('Brüt Kâr Marjı:', Formatters.formatUnitPrice(Formatters.parseDouble(_grossProfitCtrl.text, 0.0), symbol: '$_currency/kg')),
            _buildSummaryItem('Vade Farkı ($termDays gün):', Formatters.formatUnitPrice(termInterestPerKg, symbol: '$_currency/kg')),
          ] else ...[
            _buildSummaryItem('Toplam Kalem Sayısı:', '${_quoteItems.length} Kalem'),
          ],

          _buildSummaryItem('Toplam Talep Miktarı:', '${Formatters.formatInt(totalKg.round())} KG'),
          _buildSummaryItem('KDV Hariç Tutar:', Formatters.formatCurrency(subtotal, symbol: _currency)),
          _buildSummaryItem('KDV (%${_taxRatePct.toInt()}):', Formatters.formatCurrency(taxAmount, symbol: _currency)),
          const Divider(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('GENEL TOPLAM:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white)),
              Text(
                Formatters.formatCurrency(totalWithTax, symbol: _currency),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.successGreen),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Çek / Ödeme Planı Özeti ve Simülatör Butonu
          _buildChequeSimulationSummaryBox(context, db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice, totalWithTax),
          const SizedBox(height: 16),

          // Aksiyon Butonları (Önizleme, Kaydet, Siparişe Aç)
          if (isMobile)
            Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    text: 'Proforma PDF Önizle',
                    icon: Icons.picture_as_pdf,
                    variant: ButtonVariant.primary,
                    height: 38,
                    fontSize: 12,
                    onPressed: () => _handlePreviewProforma(context, db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        text: 'Teklif Kaydet',
                        icon: Icons.description_outlined,
                        variant: ButtonVariant.ghost,
                        height: 36,
                        fontSize: 11,
                        onPressed: () => _handleSaveQuote(db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppButton(
                        text: 'Siparişe Aç',
                        icon: Icons.check_circle_outline,
                        variant: ButtonVariant.success,
                        height: 36,
                        fontSize: 11,
                        onPressed: () => _handleOpenOrder(db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                      ),
                    ),
                  ],
                ),
              ],
            )
          else
            Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    text: 'Proforma PDF Önizle',
                    icon: Icons.picture_as_pdf,
                    variant: ButtonVariant.primary,
                    height: 36,
                    fontSize: 12,
                    onPressed: () => _handlePreviewProforma(context, db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        text: 'Teklif Kaydet',
                        icon: Icons.description_outlined,
                        variant: ButtonVariant.ghost,
                        height: 36,
                        fontSize: 11,
                        onPressed: () => _handleSaveQuote(db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppButton(
                        text: 'Siparişe Aç',
                        icon: Icons.check_circle_outline,
                        variant: ButtonVariant.success,
                        height: 36,
                        fontSize: 11,
                        onPressed: () => _handleOpenOrder(db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Çoklu Ürün Kalemi Ekleme Mantığı
  void _handleAddItemToQuote(
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
  ) {
    if (_selectedRecipe == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen önce bir reçete seçiniz!')),
      );
      return;
    }

    final kg = Formatters.parseDouble(_targetKgCtrl.text, 0.0);
    if (kg <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen geçerli bir talep miktarı (kg) giriniz!')),
      );
      return;
    }

    final grossProfit = Formatters.parseDouble(_grossProfitCtrl.text, 0.0);
    final termDays = int.tryParse(_paymentTermDaysCtrl.text.trim()) ?? 0;
    final monthlyTermRate = Formatters.parseDouble(_monthlyTermRateCtrl.text, 0.0);

    if (grossProfit > 0 && _selectedRecipe != null) {
      _saveRecipeGrossProfit(_selectedRecipe!.recipeId, grossProfit);
    }

    final desc = _productDescCtrl.text.trim().isNotEmpty
        ? _productDescCtrl.text.trim()
        : _selectedRecipe!.name;

    setState(() {
      _quoteItems.add(OrderItemModel(
        recipeId: _selectedRecipe!.recipeId,
        recipeName: _selectedRecipe!.name,
        productDescription: desc,
        targetAmountKg: kg,
        rawCostPerKg: rawCost,
        grossProfitPerKg: grossProfit,
        cashUnitPrice: cashPrice,
        paymentTermDays: termDays,
        monthlyTermRatePct: monthlyTermRate,
        termInterestPerKg: termInterestPerKg,
        unitPrice: vadeliUnitPrice,
        subtotal: kg * vadeliUnitPrice,
        customMaterialPrices: Map.from(_customMaterialPrices),
      ));

      // Giriş alanlarını sıfırla
      _targetKgCtrl.clear();
      _grossProfitCtrl.clear();
      _productDescCtrl.clear();
      _customMaterialPrices.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$desc (${Formatters.formatInt(kg.round())} kg) teklife eklendi!')),
    );
  }

  /// Kalemi Düzenleme Moduna Alıp Üstteki Forma Çağırma
  void _handleEditQuoteItem(int idx, DatabaseService db) {
    if (idx < 0 || idx >= _quoteItems.length) return;
    final it = _quoteItems[idx];

    RecipeModel? matchingRecipe;
    try {
      matchingRecipe = db.recipes.firstWhere((r) => r.recipeId == it.recipeId);
    } catch (_) {
      matchingRecipe = null;
    }

    setState(() {
      _editingQuoteItemIndex = idx;
      if (matchingRecipe != null) {
        _selectedRecipe = matchingRecipe;
      }
      _targetKgCtrl.text = it.targetAmountKg.toStringAsFixed(0);
      _grossProfitCtrl.text = it.grossProfitPerKg > 0 ? Formatters.formatNumber3(it.grossProfitPerKg) : '';
      _productDescCtrl.text = it.productDescription ?? '';
      _paymentTermDaysCtrl.text = it.paymentTermDays.toString();
      _monthlyTermRateCtrl.text = it.monthlyTermRatePct.toString();
      _customMaterialPrices.clear();
      if (it.customMaterialPrices != null) {
        _customMaterialPrices.addAll(it.customMaterialPrices!);
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Kalem #${idx + 1} (${it.displayDescription}) düzenlenmek üzere forma çağrıldı.'),
        duration: const Duration(seconds: 3),
        backgroundColor: AppColors.accentCyan,
      ),
    );
  }

  /// Düzenlemeyi İptal Edip Formu Temiz / Yeni Kalem Moduna Getirme
  void _handleCancelQuoteItemEdit() {
    setState(() {
      _editingQuoteItemIndex = null;
      _targetKgCtrl.clear();
      _grossProfitCtrl.clear();
      _productDescCtrl.clear();
      _customMaterialPrices.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Kalem düzenleme iptal edildi, form yeni kalem eklemeye hazır.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  /// Düzenlenen Kalemi 2 Aşamalı Doğrulama (Onay Modalı) ile Kaydetme
  void _handleSaveQuoteItemEdit(
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
  ) {
    if (_editingQuoteItemIndex == null || _editingQuoteItemIndex! >= _quoteItems.length) return;
    if (_selectedRecipe == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen bir reçete seçiniz!')),
      );
      return;
    }

    final kg = Formatters.parseDouble(_targetKgCtrl.text, 0.0);
    if (kg <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen geçerli bir talep miktarı (kg) giriniz!')),
      );
      return;
    }

    final oldItem = _quoteItems[_editingQuoteItemIndex!];
    final grossProfit = Formatters.parseDouble(_grossProfitCtrl.text, 0.0);
    final termDays = int.tryParse(_paymentTermDaysCtrl.text.trim()) ?? 0;
    final monthlyTermRate = Formatters.parseDouble(_monthlyTermRateCtrl.text, 0.0);
    final desc = _productDescCtrl.text.trim().isNotEmpty
        ? _productDescCtrl.text.trim()
        : _selectedRecipe!.name;

    final newItem = OrderItemModel(
      recipeId: _selectedRecipe!.recipeId,
      recipeName: _selectedRecipe!.name,
      productDescription: desc,
      targetAmountKg: kg,
      rawCostPerKg: rawCost,
      grossProfitPerKg: grossProfit,
      cashUnitPrice: cashPrice,
      paymentTermDays: termDays,
      monthlyTermRatePct: monthlyTermRate,
      termInterestPerKg: termInterestPerKg,
      unitPrice: vadeliUnitPrice,
      subtotal: kg * vadeliUnitPrice,
      customMaterialPrices: Map.from(_customMaterialPrices),
    );

    // 2 Onaylı Doğrulama Modalı (Confirmation Dialog)
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.accentCyan, width: 1.5),
        ),
        title: Row(
          children: [
            const Icon(Icons.verified_outlined, color: AppColors.accentCyan),
            const SizedBox(width: 8),
            Text(
              'Kalem #${_editingQuoteItemIndex! + 1} Güncelleme Onayı (2. Onay)',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Aşağıdaki kalem değerlerinde değişiklik yaptınız. Bu güncellemeyi teklif kalemine uygulamak istediğinize emin misiniz?',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _buildCompareRow('Ürün / Açıklama', oldItem.displayDescription, newItem.displayDescription),
                    const Divider(color: AppColors.border, height: 12),
                    _buildCompareRow(
                      'Talep Miktarı',
                      '${Formatters.formatInt(oldItem.targetAmountKg.round())} kg',
                      '${Formatters.formatInt(newItem.targetAmountKg.round())} kg',
                    ),
                    const Divider(color: AppColors.border, height: 12),
                    _buildCompareRow(
                      'Brüt Kâr Marjı',
                      '${Formatters.formatNumber3(oldItem.grossProfitPerKg)} $_currency/kg',
                      '${Formatters.formatNumber3(newItem.grossProfitPerKg)} $_currency/kg',
                    ),
                    const Divider(color: AppColors.border, height: 12),
                    _buildCompareRow(
                      'Birim Satış Fiyatı',
                      Formatters.formatUnitPrice(oldItem.unitPrice, symbol: _currency),
                      Formatters.formatUnitPrice(newItem.unitPrice, symbol: _currency),
                    ),
                    const Divider(color: AppColors.border, height: 12),
                    _buildCompareRow(
                      'Satır Tutarı',
                      Formatters.formatCurrency(oldItem.subtotal, symbol: _currency),
                      Formatters.formatCurrency(newItem.subtotal, symbol: _currency),
                      highlight: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.successGreen,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.check, size: 16),
            label: const Text('Evet, Değişikliği Uygula', style: TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _quoteItems[_editingQuoteItemIndex!] = newItem;
                _editingQuoteItemIndex = null;
                _targetKgCtrl.clear();
                _grossProfitCtrl.clear();
                _productDescCtrl.clear();
                _customMaterialPrices.clear();
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${newItem.displayDescription} kalemi başarıyla güncellendi.'),
                  backgroundColor: AppColors.successGreen,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCompareRow(String label, String oldVal, String newVal, {bool highlight = false}) {
    final changed = oldVal != newVal;
    return Row(
      children: [
        Expanded(
          flex: 4,
          child: Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
        ),
        Expanded(
          flex: 4,
          child: Text(
            oldVal,
            style: TextStyle(
              fontSize: 11,
              color: changed ? AppColors.dangerRed.withOpacity(0.8) : Colors.white70,
              decoration: changed ? TextDecoration.lineThrough : null,
            ),
          ),
        ),
        const Icon(Icons.arrow_forward, size: 12, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Expanded(
          flex: 4,
          child: Text(
            newVal,
            style: TextStyle(
              fontSize: 11,
              fontWeight: highlight || changed ? FontWeight.bold : FontWeight.normal,
              color: highlight
                  ? AppColors.accentCyan
                  : (changed ? AppColors.successGreen : Colors.white),
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  /// Kalem Finansal Değer Analizi Diyaloğu
  void _showItemFinancialDetails(BuildContext context, OrderItemModel it) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Row(
          children: [
            const Icon(Icons.analytics_outlined, color: AppColors.warningOrange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${it.displayDescription} • Finansal Analizi',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDetailInfoTile('Reçete Adı', it.recipeName),
                _buildDetailInfoTile('Talep Miktarı', '${Formatters.formatInt(it.targetAmountKg.round())} kg'),
                const Divider(color: AppColors.border),
                _buildDetailInfoTile('Hammadde Reçete Maliyeti', '${Formatters.formatNumber3(it.rawCostPerKg)} $_currency/kg'),
                _buildDetailInfoTile('Brüt Kâr Marjı', '+${Formatters.formatNumber3(it.grossProfitPerKg)} $_currency/kg'),
                _buildDetailInfoTile('Peşin Birim Fiyatı', Formatters.formatUnitPrice(it.cashUnitPrice, symbol: _currency)),
                const Divider(color: AppColors.border),
                _buildDetailInfoTile('Ödeme Vadesi', '${it.paymentTermDays} Gün (Aylık %${it.monthlyTermRatePct})'),
                _buildDetailInfoTile('Vade Farkı Maliyeti', '+${Formatters.formatUnitPrice(it.termInterestPerKg, symbol: _currency)}'),
                _buildDetailInfoTile('Nihai Vadeli Birim Fiyat', Formatters.formatUnitPrice(it.unitPrice, symbol: _currency), highlight: true),
                const Divider(color: AppColors.border),
                _buildDetailInfoTile('Kalem Toplam Tutarı', Formatters.formatCurrency(it.subtotal, symbol: _currency), highlight: true, isLarge: true),
                if (it.customMaterialPrices != null && it.customMaterialPrices!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Özel Hammadde Fiyat Revizyonları:', style: TextStyle(fontSize: 10, color: AppColors.accentCyan, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        ...it.customMaterialPrices!.entries.map((e) => Text(
                          '• ${e.key}: ${Formatters.formatUnitPrice(e.value, symbol: _currency)}',
                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                        )),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Kapat', style: TextStyle(color: AppColors.textSecondary)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailInfoTile(String label, String value, {bool highlight = false, bool isLarge = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
          Text(
            value,
            style: TextStyle(
              fontSize: isLarge ? 14 : 11,
              fontWeight: highlight ? FontWeight.bold : FontWeight.w500,
              color: highlight ? AppColors.accentCyan : Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  /// Hammadde İhtiyaç Listesi Üretimi ve Önizleme (PDF)
  void _handlePreviewMaterialRequirements(DatabaseService db) {
    List<OrderItemModel> itemsToUse = [];

    if (_selectedItemIndexesForMaterialReq.isNotEmpty) {
      itemsToUse = _selectedItemIndexesForMaterialReq
          .where((i) => i < _quoteItems.length)
          .map((i) => _quoteItems[i])
          .toList();
    } else if (_quoteItems.isNotEmpty) {
      itemsToUse = List<OrderItemModel>.from(_quoteItems);
    } else if (_selectedRecipe != null && (double.tryParse(_targetKgCtrl.text) ?? 0) > 0) {
      final kg = double.tryParse(_targetKgCtrl.text) ?? 0;
      final desc = _productDescCtrl.text.trim().isNotEmpty
          ? _productDescCtrl.text.trim()
          : _selectedRecipe!.name;
      itemsToUse = [
        OrderItemModel(
          recipeId: _selectedRecipe!.recipeId,
          recipeName: _selectedRecipe!.name,
          productDescription: desc,
          targetAmountKg: kg,
          rawCostPerKg: 0,
          grossProfitPerKg: 0,
          cashUnitPrice: 0,
          paymentTermDays: 0,
          monthlyTermRatePct: 0,
          termInterestPerKg: 0,
          unitPrice: 0,
          subtotal: 0,
          customMaterialPrices: Map.from(_customMaterialPrices),
        ),
      ];
    }

    if (itemsToUse.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hammadde ihtiyaç listesi üretmek için lütfen yukarıdan reçete ve miktar girin ya da kalem seçin.'),
          backgroundColor: AppColors.warningOrange,
        ),
      );
      return;
    }

    PdfService.showPdfViewerDialog(
      context,
      title: 'Hammadde_Ihtiyac_Listesi',
      buildPdf: () => PdfService.generateMaterialRequirementsPdf(
        title: 'TEKLİF HAMMADDE İHTİYAÇ LİSTESİ',
        documentNo: 'TEK-İHTİYAÇ-${DateTime.now().year}',
        customerName: _selectedCustomer?.name ?? 'GENEL / MÜŞTERİ SEÇİLMEDİ',
        date: DateTime.now(),
        items: itemsToUse,
        db: db,
      ),
    );
  }

  /// Teklif Olarak Kaydet
  void _handleSaveQuote(
    DatabaseService db,
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
  ) {
    if (_selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen müşteri seçiniz!')),
      );
      return;
    }

    final items = _buildEffectiveItems(rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice);
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen teklif için en az 1 ürün ve miktar belirleyiniz!')),
      );
      return;
    }

    final termDays = int.tryParse(_paymentTermDaysCtrl.text.trim()) ?? 0;
    final totalKg = items.fold(0.0, (s, i) => s + i.targetAmountKg);
    final valDays = int.tryParse(_validityDaysCtrl.text.trim()) ?? 15;
    final delType = _deliveryTypeCtrl.text.trim().isNotEmpty ? _deliveryTypeCtrl.text.trim() : 'Fabrika Teslim (EXW)';
    final delLead = _deliveryLeadTimeCtrl.text.trim().isNotEmpty ? _deliveryLeadTimeCtrl.text.trim() : '3 - 5 İş Günü';

    final newQuote = OrderModel(
      orderId: 'TEK-${DateTime.now().year}-${(db.orders.where((o) => o.status == 'QUOTE').length + 101)}',
      customerId: _selectedCustomer!.customerId,
      customerName: _selectedCustomer!.name,
      recipeId: items.first.recipeId,
      recipeName: items.length == 1 ? items.first.displayDescription : '${items.length} Kalem Ürün',
      targetAmountKg: totalKg,
      rawCostPerKg: items.first.rawCostPerKg,
      grossProfitPerKg: items.first.grossProfitPerKg,
      paymentTermInterestPerKg: items.first.termInterestPerKg,
      unitPrice: items.length == 1 ? items.first.unitPrice : (items.fold(0.0, (s, i) => s + i.subtotal) / (totalKg > 0 ? totalKg : 1)),
      currency: _currency,
      paymentTermDays: termDays,
      taxRatePct: _taxRatePct,
      isExport: _isExport,
      status: 'QUOTE',
      dueDate: DateTime.now().add(Duration(days: termDays > 0 ? termDays : 7)),
      createdAt: DateTime.now(),
      items: items,
      paymentTermsNote: _paymentTermsNoteCtrl.text.trim(),
      selectedBankIds: _selectedBankIds.toList(),
      validityDays: valDays,
      deliveryType: delType,
      deliveryLeadTime: delLead,
      quoteCheques: _quoteCheques.isNotEmpty ? List.from(_quoteCheques) : null,
    );

    db.addOrUpdateOrder(newQuote);

    setState(() {
      _quoteItems.clear();
      _quoteCheques.clear();
      _targetKgCtrl.clear();
      _grossProfitCtrl.clear();
      _productDescCtrl.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${newQuote.orderId} teklif taslağı başarıyla kaydedildi!')),
    );
  }

  /// Doğrudan Siparişe Aç
  void _handleOpenOrder(
    DatabaseService db,
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
  ) {
    if (_selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen müşteri seçiniz!')),
      );
      return;
    }

    final items = _buildEffectiveItems(rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice);
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen sipariş için en az 1 ürün ve miktar belirleyiniz!')),
      );
      return;
    }

    final termDays = int.tryParse(_paymentTermDaysCtrl.text.trim()) ?? 0;
    final totalKg = items.fold(0.0, (s, i) => s + i.targetAmountKg);
    final valDays = int.tryParse(_validityDaysCtrl.text.trim()) ?? 15;
    final delType = _deliveryTypeCtrl.text.trim().isNotEmpty ? _deliveryTypeCtrl.text.trim() : 'Fabrika Teslim (EXW)';
    final delLead = _deliveryLeadTimeCtrl.text.trim().isNotEmpty ? _deliveryLeadTimeCtrl.text.trim() : '3 - 5 İş Günü';

    final newOrder = OrderModel(
      orderId: 'SIP-${DateTime.now().year}-${(db.orders.where((o) => o.status != 'QUOTE').length + 1001)}',
      customerId: _selectedCustomer!.customerId,
      customerName: _selectedCustomer!.name,
      recipeId: items.first.recipeId,
      recipeName: items.length == 1 ? items.first.displayDescription : '${items.length} Kalem Ürün',
      targetAmountKg: totalKg,
      rawCostPerKg: items.first.rawCostPerKg,
      grossProfitPerKg: items.first.grossProfitPerKg,
      paymentTermInterestPerKg: items.first.termInterestPerKg,
      unitPrice: items.length == 1 ? items.first.unitPrice : (items.fold(0.0, (s, i) => s + i.subtotal) / (totalKg > 0 ? totalKg : 1)),
      currency: _currency,
      paymentTermDays: termDays,
      taxRatePct: _taxRatePct,
      isExport: _isExport,
      status: 'PENDING',
      dueDate: DateTime.now().add(Duration(days: termDays > 0 ? termDays : 7)),
      createdAt: DateTime.now(),
      items: items,
      paymentTermsNote: _paymentTermsNoteCtrl.text.trim(),
      selectedBankIds: _selectedBankIds.toList(),
      validityDays: valDays,
      deliveryType: delType,
      deliveryLeadTime: delLead,
      quoteCheques: _quoteCheques.isNotEmpty ? List.from(_quoteCheques) : null,
    );

    if (_quoteCheques.isNotEmpty) {
      _showConfirmProcessChequesDialog(
        context,
        newOrder,
        db,
        onProceed: (processedCheques, shouldPost) {
          _finalizeOpenOrder(
            newOrder.copyWith(quoteCheques: processedCheques),
            db,
            processedCheques: processedCheques,
            shouldPost: shouldPost,
          );
        },
      );
      return;
    }

    _finalizeOpenOrder(newOrder, db);
  }

  void _finalizeOpenOrder(
    OrderModel newOrder,
    DatabaseService db, {
    List<MaturityItem>? processedCheques,
    bool shouldPost = false,
  }) async {
    db.addOrUpdateOrder(newOrder);
    db.reserveRawMaterialsForOrder(newOrder);

    if (shouldPost && processedCheques != null && processedCheques.isNotEmpty) {
      final uRate = _customUsdTry ?? (db.usdTrySell > 0 ? db.usdTrySell : 34.50);
      final eRate = _customEurUsd ?? (db.eurUsd > 0 ? db.eurUsd : 1.085);

      for (int i = 0; i < processedCheques.length; i++) {
        final chqItem = processedCheques[i];
        final rate = chqItem.currency == 'USD'
            ? uRate
            : (chqItem.currency == 'EUR' ? (uRate * eRate) : 1.0);

        final chqModel = ChequeModel(
          id: 'CHK-${DateTime.now().millisecondsSinceEpoch}-$i',
          chequeNumber: chqItem.chequeNumber.trim().isNotEmpty ? chqItem.chequeNumber.trim() : 'BELİRTİLMEDİ',
          type: 'CUSTOMER',
          status: 'PORTFOLIO',
          amount: chqItem.amount,
          currency: chqItem.currency,
          exchangeRate: rate,
          dueDate: chqItem.dueDate,
          issueDate: DateTime.now(),
          bankName: chqItem.bankName.trim().isNotEmpty ? chqItem.bankName.trim() : 'Banka Belirtilmedi',
          drawerName: chqItem.drawerName.trim().isNotEmpty ? chqItem.drawerName.trim() : newOrder.customerName,
          fromCustomerId: newOrder.customerId,
          fromCustomerName: newOrder.customerName,
          notes: chqItem.isMissingInfo
              ? '[Eksik Bilgili Çek] ${chqItem.notes}'.trim()
              : chqItem.notes.trim(),
        );

        await db.executeCustomerCollection(
          customerId: newOrder.customerId,
          collectionMethod: 'CHEQUE',
          amount: chqItem.amount,
          currency: chqItem.currency,
          newCheque: chqModel,
          exchangeRate: rate,
          documentNo: chqModel.chequeNumber,
          description: 'Sipariş (${newOrder.orderId}) Çek Tahsilatı (${chqItem.currency}): ${chqModel.bankName} - ${chqModel.chequeNumber}',
        );
      }
    }

    setState(() {
      _quoteItems.clear();
      _quoteCheques.clear();
      _targetKgCtrl.clear();
      _grossProfitCtrl.clear();
      _productDescCtrl.clear();
    });

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(shouldPost
            ? '${newOrder.orderId} siparişi açıldı ve ${processedCheques?.length ?? 0} adet çek cariye & kasaya işlendi!'
            : '${newOrder.orderId} siparişi başarıyla Üretim Havuzuna aktarıldı!'),
      ),
    );
  }

  /// Proforma PDF Önizleme Modalı
  void _handlePreviewProforma(
    BuildContext context,
    DatabaseService db,
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
  ) {
    if (_selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen müşteri seçiniz!')),
      );
      return;
    }

    final items = _buildEffectiveItems(rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice);
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen teklif için en az bir ürün ve miktar belirleyiniz!')),
      );
      return;
    }

    final termDays = int.tryParse(_paymentTermDaysCtrl.text.trim()) ?? 0;
    final totalKg = items.fold(0.0, (s, i) => s + i.targetAmountKg);
    final valDays = int.tryParse(_validityDaysCtrl.text.trim()) ?? 15;
    final delType = _deliveryTypeCtrl.text.trim().isNotEmpty ? _deliveryTypeCtrl.text.trim() : 'Fabrika Teslim (EXW)';
    final delLead = _deliveryLeadTimeCtrl.text.trim().isNotEmpty ? _deliveryLeadTimeCtrl.text.trim() : '3 - 5 İş Günü';

    final candidateQuote = OrderModel(
      orderId: 'TEK-${DateTime.now().year}-${(db.orders.where((o) => o.status == 'QUOTE').length + 101)}',
      customerId: _selectedCustomer!.customerId,
      customerName: _selectedCustomer!.name,
      recipeId: items.first.recipeId,
      recipeName: items.length == 1 ? items.first.displayDescription : '${items.length} Kalem Ürün',
      targetAmountKg: totalKg,
      rawCostPerKg: items.first.rawCostPerKg,
      grossProfitPerKg: items.first.grossProfitPerKg,
      paymentTermInterestPerKg: items.first.termInterestPerKg,
      unitPrice: items.length == 1 ? items.first.unitPrice : (items.fold(0.0, (s, i) => s + i.subtotal) / (totalKg > 0 ? totalKg : 1)),
      currency: _currency,
      paymentTermDays: termDays,
      taxRatePct: _taxRatePct,
      isExport: _isExport,
      status: 'QUOTE',
      createdAt: DateTime.now(),
      items: items,
      paymentTermsNote: _paymentTermsNoteCtrl.text.trim(),
      selectedBankIds: _selectedBankIds.toList(),
      validityDays: valDays,
      deliveryType: delType,
      deliveryLeadTime: delLead,
    );

    PdfService.showPdfViewerDialog(
      context,
      title: 'Proforma Önizleme - ${candidateQuote.orderId}',
      buildPdf: () => PdfService.generateQuotePdf(candidateQuote),
      saveButtonText: 'Teklif Olarak Kaydet',
      onSave: () => _handleSaveQuote(db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
      convertButtonText: 'Doğrudan Siparişe Aç',
      onConvert: () => _handleOpenOrder(db, rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice),
    );
  }

  List<OrderItemModel> _buildEffectiveItems(
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
  ) {
    if (_quoteItems.isNotEmpty) {
      return List.from(_quoteItems);
    }
    final kg = Formatters.parseDouble(_targetKgCtrl.text, 0.0);
    if (_selectedRecipe != null && kg > 0) {
      final grossProfit = Formatters.parseDouble(_grossProfitCtrl.text, 0.0);
      if (grossProfit > 0) {
        _saveRecipeGrossProfit(_selectedRecipe!.recipeId, grossProfit);
      }
      final termDays = int.tryParse(_paymentTermDaysCtrl.text.trim()) ?? 0;
      final monthlyTermRate = Formatters.parseDouble(_monthlyTermRateCtrl.text, 0.0);
      final desc = _productDescCtrl.text.trim().isNotEmpty
          ? _productDescCtrl.text.trim()
          : _selectedRecipe!.name;

      return [
        OrderItemModel(
          recipeId: _selectedRecipe!.recipeId,
          recipeName: _selectedRecipe!.name,
          productDescription: desc,
          targetAmountKg: kg,
          rawCostPerKg: rawCost,
          grossProfitPerKg: grossProfit,
          cashUnitPrice: cashPrice,
          paymentTermDays: termDays,
          monthlyTermRatePct: monthlyTermRate,
          termInterestPerKg: termInterestPerKg,
          unitPrice: vadeliUnitPrice,
          subtotal: kg * vadeliUnitPrice,
          customMaterialPrices: Map.from(_customMaterialPrices),
        )
      ];
    }
    return [];
  }

  Widget _buildSummaryItem(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
          Text(val, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  /// Sağ Özet Kartında Çek / Ödeme Planı Özeti & Simülasyon Butonu
  Widget _buildChequeSimulationSummaryBox(
    BuildContext context,
    DatabaseService db,
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
    double totalWithTax,
  ) {
    if (_quoteCheques.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated.withOpacity(0.3),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.accentCyan.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.calculate_outlined, size: 16, color: AppColors.accentCyan),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Müşteri Çek / Vade & KG Simülasyonu',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Müşterinin teklif ettiği çekleri girerek ağırlıklı ortalama vadeyi hesaplayabilir ve bu çeklerle kaç kg mal alınabileceğini simüle edebilirsiniz.',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: AppButton(
                text: '+ Çek Ekle & Simülasyonu Başlat',
                icon: Icons.add,
                variant: ButtonVariant.ghost,
                height: 32,
                fontSize: 11,
                onPressed: () => _showChequeSimulationModal(
                  context,
                  db,
                  rawCost,
                  cashPrice,
                  termInterestPerKg,
                  vadeliUnitPrice,
                  totalWithTax,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final activeUsdTry = _customUsdTry ?? db.usdTrySell;
    final activeEurUsd = _customEurUsd ?? db.eurUsd;

    final plan = MaturityPlan(
      id: 'quote_cheques',
      name: 'Teklif Çekleri',
      baseDate: DateTime.now(),
      monthlyRatePct: Formatters.parseDouble(_monthlyTermRateCtrl.text, 0.0),
      items: _quoteCheques,
      targetCurrency: _currency,
      usdTry: activeUsdTry,
      eurUsd: activeEurUsd,
    );
    final chequeTotal = plan.totalAmount;
    final diff = chequeTotal - totalWithTax;
    final avgDays = plan.weightedAverageDays.round();
    final avgDate = plan.weightedAverageDate;

    // Orijinal para birimleri dökümü (Farklı döviz varsa açıkça belirt)
    final Map<String, double> originalSums = {};
    for (final c in _quoteCheques) {
      originalSums[c.currency] = (originalSums[c.currency] ?? 0.0) + c.amount;
    }
    final hasDifferentCurrency = _quoteCheques.any((c) => c.currency != _currency);
    final originalSummaryText = originalSums.entries
        .map((e) => Formatters.formatCurrency(e.value, symbol: e.key))
        .join(' + ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.accentCyan.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.accentCyan.withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.payments_outlined, size: 16, color: AppColors.accentCyan),
                  const SizedBox(width: 6),
                  Text(
                    'Çek Planı (${_quoteCheques.length} Adet)',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 16, color: AppColors.accentCyan),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                tooltip: 'Planı Düzenle & Simülasyonu Aç',
                onPressed: () => _showChequeSimulationModal(
                  context,
                  db,
                  rawCost,
                  cashPrice,
                  termInterestPerKg,
                  vadeliUnitPrice,
                  totalWithTax,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Çekler Toplamı:', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.formatCurrency(chequeTotal, symbol: _currency),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  if (hasDifferentCurrency) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Orijinal: $originalSummaryText',
                      style: const TextStyle(fontSize: 10, color: AppColors.accentCyan, fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Teklif Farkı:', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
              if (diff.abs() < 0.01)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: AppColors.successGreen.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                  child: const Text('Tam Karşılıyor', style: TextStyle(fontSize: 10, color: AppColors.successGreen, fontWeight: FontWeight.bold)),
                )
              else if (diff > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: AppColors.accentCyan.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                  child: Text('+${Formatters.formatCurrency(diff, symbol: _currency)} Fazla',
                      style: const TextStyle(fontSize: 10, color: AppColors.accentCyan, fontWeight: FontWeight.bold)),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: AppColors.dangerRed.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                  child: Text('${Formatters.formatCurrency(diff, symbol: _currency)} Kalan',
                      style: const TextStyle(fontSize: 10, color: AppColors.dangerRed, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Ağırlıklı Ort. Vade:', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
              Text(
                '$avgDays Gün (${DateFormat('dd.MM.yyyy').format(avgDate)})',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  text: 'Vadeyi Aktar ($avgDays Gün)',
                  icon: Icons.sync,
                  variant: ButtonVariant.ghost,
                  height: 30,
                  fontSize: 10,
                  onPressed: () {
                    setState(() {
                      _paymentTermDaysCtrl.text = '$avgDays';
                      _paymentTermsNoteCtrl.text = 'MÜŞTERİ ÇEKİ İLE ÖDEME (AĞIRLIKLI ORT. VADE: $avgDays GÜN - ${DateFormat('dd.MM.yyyy').format(avgDate)})';
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Teklif vadesi $avgDays gün olarak güncellendi!')),
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.dangerRed),
                tooltip: 'Çekleri Temizle',
                onPressed: () => setState(() => _quoteCheques.clear()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Çek Girişi, Ağırlıklı Vade ve 3 Modlu KG Simülatör Modalı
  void _showChequeSimulationModal(
    BuildContext context,
    DatabaseService db,
    double rawCost,
    double cashPrice,
    double termInterestPerKg,
    double vadeliUnitPrice,
    double totalWithTax,
  ) {
    final List<MaturityItem> localCheques = List.from(_quoteCheques);
    int modalTab = 0; // 0: Çekler & Vade Hesabı, 1: Kaç KG Mal Alınabilir?
    int kgEngineMode = 0; // 0: Mod A (Sepet Oranı), 1: Mod B (Kilitli), 2: Mod C (Ayrı Ayrı Kapasite)
    bool includeTaxInKgCalc = _taxRatePct > 0;

    double activeUsdTry = _customUsdTry ?? (db.usdTrySell > 0 ? db.usdTrySell : 34.50);
    double activeEurUsd = _customEurUsd ?? (db.eurUsd > 0 ? db.eurUsd : 1.085);
    final TextEditingController monthlyRateCtrl = TextEditingController(text: _monthlyTermRateCtrl.text);

    // Mod B için kilitli satırlar ve kilitli KG miktarları
    final Map<int, bool> lockedItems = {};
    final Map<int, double> lockedKgs = {};

    showDialog(
      context: context,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final effectiveItems = _buildEffectiveItems(rawCost, cashPrice, termInterestPerKg, vadeliUnitPrice);
            final monthlyRate = Formatters.parseDouble(monthlyRateCtrl.text, 0.0);

            final currentPlan = MaturityPlan(
              id: 'sim_plan',
              name: 'Teklif Çekleri',
              baseDate: DateTime.now(),
              monthlyRatePct: monthlyRate,
              items: localCheques,
              targetCurrency: _currency,
              usdTry: activeUsdTry,
              eurUsd: activeEurUsd,
            );

            final chequeTotal = currentPlan.totalAmount;
            final diff = chequeTotal - totalWithTax;
            final avgDays = currentPlan.weightedAverageDays.round();
            final avgDate = currentPlan.weightedAverageDate;

            final taxMultiplier = includeTaxInKgCalc ? (1.0 + _taxRatePct / 100.0) : 1.0;
            final netChequeBudget = chequeTotal / (taxMultiplier > 0 ? taxMultiplier : 1.0);

            return Dialog(
              backgroundColor: const Color(0xFF0F172A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.border),
              ),
              child: Container(
                width: MediaQuery.of(context).size.width > 1000 ? 1000 : MediaQuery.of(context).size.width * 0.95,
                height: MediaQuery.of(context).size.height > 750 ? 750 : MediaQuery.of(context).size.height * 0.9,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Başlık ve Kapat Butonu
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.accentCyan.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.calculate, color: AppColors.accentCyan, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Müşteri Çek Planı & KG Simülasyon Motoru',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                                Text(
                                  'Müşteri: ${_selectedCustomer?.name ?? "Seçilmedi"} • Teklif Tutarı (KDV Dahil): ${Formatters.formatCurrency(totalWithTax, symbol: _currency)}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                ),
                              ],
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textMuted),
                          onPressed: () => Navigator.pop(dlgCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Sekme Butonları (1. Çekler & Vade Hesabı, 2. Kaç KG Mal Alınabilir?)
                    Row(
                      children: [
                        ChoiceChip(
                          avatar: const Icon(Icons.payment, size: 16),
                          label: Text('1. Çek Girişi & Vade Hesabı (${localCheques.length} Çek)'),
                          selected: modalTab == 0,
                          selectedColor: AppColors.primaryBlue.withOpacity(0.3),
                          onSelected: (val) => setModalState(() => modalTab = 0),
                        ),
                        const SizedBox(width: 10),
                        ChoiceChip(
                          avatar: const Icon(Icons.scale, size: 16),
                          label: Text('2. Bu Çeklerle Kaç KG Mal Alınabilir? (${effectiveItems.length} Ürün)'),
                          selected: modalTab == 1,
                          selectedColor: AppColors.accentCyan.withOpacity(0.3),
                          onSelected: (val) => setModalState(() => modalTab = 1),
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    // Gövde Alanı (Tab 0 veya Tab 1)
                    Expanded(
                      child: modalTab == 0
                          ? _buildModalTabChequeEntry(
                              context,
                              setModalState,
                              localCheques,
                              currentPlan,
                              chequeTotal,
                              totalWithTax,
                              diff,
                              avgDays,
                              avgDate,
                              activeUsdTry,
                              activeEurUsd,
                              monthlyRateCtrl,
                              (newUsd, newEur) {
                                setModalState(() {
                                  activeUsdTry = newUsd;
                                  activeEurUsd = newEur;
                                  _customUsdTry = newUsd;
                                  _customEurUsd = newEur;
                                });
                              },
                              (newRate) {
                                setModalState(() {
                                  _monthlyTermRateCtrl.text = newRate;
                                });
                              },
                            )
                          : _buildModalTabKgEngine(
                              context,
                              setModalState,
                              effectiveItems,
                              chequeTotal,
                              netChequeBudget,
                              taxMultiplier,
                              kgEngineMode,
                              (newMode) => setModalState(() => kgEngineMode = newMode),
                              includeTaxInKgCalc,
                              (val) => setModalState(() => includeTaxInKgCalc = val),
                              lockedItems,
                              lockedKgs,
                              localCheques,
                              dlgCtx,
                            ),
                    ),

                    const Divider(height: 20),

                    // Alt Aksiyon Butonları
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // KDV Notu
                        Row(
                          children: [
                            Checkbox(
                              value: includeTaxInKgCalc,
                              activeColor: AppColors.accentCyan,
                              onChanged: (val) {
                                if (val != null) setModalState(() => includeTaxInKgCalc = val);
                              },
                            ),
                            Text(
                              'Hesaplamalarda KDV (%${_taxRatePct.toInt()}) dahil tutarı esas al',
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),

                        Row(
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(dlgCtx),
                              child: const Text('Vazgeç', style: TextStyle(color: AppColors.textMuted)),
                            ),
                            const SizedBox(width: 10),
                            AppButton(
                              text: 'Çek Planını Kaydet (${localCheques.length} Çek)',
                              icon: Icons.check,
                              variant: ButtonVariant.primary,
                              height: 36,
                              fontSize: 12,
                              onPressed: () {
                                setState(() {
                                  _quoteCheques.clear();
                                  _quoteCheques.addAll(localCheques);
                                });
                                Navigator.pop(dlgCtx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('${localCheques.length} adet çek teklif ödeme planına kaydedildi!')),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Simülasyon Modalı - Sekme 1: Çek Girişi ve Vade Hesabı
  Widget _buildModalTabChequeEntry(
    BuildContext context,
    StateSetter setModalState,
    List<MaturityItem> localCheques,
    MaturityPlan currentPlan,
    double chequeTotal,
    double totalWithTax,
    double diff,
    int avgDays,
    DateTime avgDate,
    double activeUsdTry,
    double activeEurUsd,
    TextEditingController monthlyRateCtrl,
    Function(double usdTry, double eurUsd) onRatesChanged,
    Function(String rate) onMonthlyRateChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Üst Araç Çubuğu
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                AppButton(
                  text: '+ Yeni Çek Satırı Ekle',
                  icon: Icons.add,
                  variant: ButtonVariant.primary,
                  height: 32,
                  fontSize: 11,
                  onPressed: () {
                    setModalState(() {
                      final nextDueDate = DateTime.now().add(Duration(days: 30 * (localCheques.length + 1)));
                      localCheques.add(MaturityItem(
                        id: 'CHQ_${DateTime.now().millisecondsSinceEpoch}_${localCheques.length}',
                        dueDate: nextDueDate,
                        amount: 0.0,
                        currency: _currency,
                        exchangeRate: activeUsdTry,
                        drawerName: _selectedCustomer?.name ?? '',
                      ));
                    });
                  },
                ),
                const SizedBox(width: 8),
                AppButton(
                  text: 'Taksitlendirme Sihirbazı',
                  icon: Icons.auto_mode,
                  variant: ButtonVariant.ghost,
                  height: 32,
                  fontSize: 11,
                  onPressed: () => _showInstallmentWizardDialog(
                    context,
                    setModalState,
                    localCheques,
                    totalWithTax > 0 ? totalWithTax : 100000,
                    activeUsdTry: activeUsdTry,
                    activeEurUsd: activeEurUsd,
                  ),
                ),
              ],
            ),
            if (localCheques.isNotEmpty)
              TextButton.icon(
                icon: const Icon(Icons.delete_sweep, size: 16, color: AppColors.dangerRed),
                label: const Text('Tüm Çekleri Temizle', style: TextStyle(fontSize: 11, color: AppColors.dangerRed)),
                onPressed: () => setModalState(() => localCheques.clear()),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Döviz Kurları ve Vade Farkı Oranı Ayar Barı (Revize 1 & 2)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated.withOpacity(0.6),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.accentCyan.withOpacity(0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.currency_exchange, size: 16, color: AppColors.accentCyan),
              const SizedBox(width: 8),
              // USD/TRY Kuru
              Expanded(
                child: TextFormField(
                  initialValue: activeUsdTry.toStringAsFixed(2),
                  decoration: const InputDecoration(
                    labelText: 'USD / TRY Kuru (₺) *',
                    helperText: 'Dolar kuru',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  onChanged: (val) {
                    final r = Formatters.parseDouble(val, activeUsdTry);
                    if (r > 0) {
                      onRatesChanged(r, activeEurUsd);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              // EUR/USD Paritesi
              Expanded(
                child: TextFormField(
                  initialValue: activeEurUsd.toStringAsFixed(4),
                  decoration: const InputDecoration(
                    labelText: 'EUR / USD Paritesi *',
                    helperText: 'Euro/Dolar paritesi',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  onChanged: (val) {
                    final r = Formatters.parseDouble(val, activeEurUsd);
                    if (r > 0) {
                      onRatesChanged(activeUsdTry, r);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              // EUR/TRY Göstergesi
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('EUR / TRY (Hesaplanan)', style: TextStyle(fontSize: 9, color: AppColors.textMuted)),
                    Text(
                      '${(activeUsdTry * activeEurUsd).toStringAsFixed(2)} ₺',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Aylık Vade Farkı Oranı (%) (Revize 2)
              Expanded(
                child: TextFormField(
                  controller: monthlyRateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Aylık Vade Oranı (%) *',
                    helperText: '30 günlük vade oranı',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.successGreen),
                  onChanged: (val) {
                    onMonthlyRateChanged(val);
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Çek Tablosu
        Expanded(
          child: localCheques.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.payments_outlined, size: 48, color: AppColors.textMuted.withOpacity(0.5)),
                      const SizedBox(height: 12),
                      const Text(
                        'Henüz çek eklenmedi.',
                        style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Yukarıdaki "+ Yeni Çek Satırı Ekle" veya "Taksitlendirme Sihirbazı" butonunu kullanarak çekleri girebilirsiniz.',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                )
              : Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListView.separated(
                    itemCount: localCheques.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: AppColors.border.withOpacity(0.5)),
                    itemBuilder: (ctx, i) {
                      final item = localCheques[i];
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Row(
                          children: [
                            // Sıra No
                            SizedBox(
                              width: 25,
                              child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.textMuted)),
                            ),

                            // Vade Tarihi Seçici
                            SizedBox(
                              width: 110,
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: item.dueDate,
                                    firstDate: DateTime.now().subtract(const Duration(days: 365)),
                                    lastDate: DateTime.now().add(const Duration(days: 3650)),
                                  );
                                  if (picked != null) {
                                    setModalState(() {
                                      localCheques[i] = item.copyWith(dueDate: picked);
                                    });
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.calendar_today, size: 13, color: AppColors.accentCyan),
                                      const SizedBox(width: 4),
                                      Text(DateFormat('dd.MM.yyyy').format(item.dueDate), style: const TextStyle(fontSize: 11)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Para Birimi Dropdown (Revize 1)
                            Container(
                              height: 35,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceElevated,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: item.currency,
                                  dropdownColor: const Color(0xFF1E293B),
                                  icon: const Icon(Icons.arrow_drop_down, size: 16),
                                  items: const [
                                    DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                    DropdownMenuItem(value: 'USD', child: Text('USD (\$)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.successGreen))),
                                    DropdownMenuItem(value: 'EUR', child: Text('EUR (€)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) {
                                      setModalState(() {
                                        localCheques[i] = item.copyWith(currency: val);
                                      });
                                    }
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Tutar Alanı & Eşdeğer Göstergesi
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextFormField(
                                    key: ValueKey('amt_${item.id}'),
                                    initialValue: item.amount > 0 ? item.amount.toStringAsFixed(2) : '',
                                    decoration: InputDecoration(
                                      hintText: 'Tutar (${item.currency}) *',
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                    ),
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                    onChanged: (val) {
                                      final numVal = Formatters.parseDouble(val, 0.0);
                                      localCheques[i] = item.copyWith(amount: numVal);
                                      setModalState(() {});
                                    },
                                  ),
                                  if (item.currency != _currency && item.amount > 0) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '≈ ${Formatters.formatCurrency(item.getEffectiveAmountIn(_currency, usdTry: activeUsdTry, eurUsd: activeEurUsd), symbol: _currency)}',
                                      style: const TextStyle(fontSize: 10, color: AppColors.accentCyan, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Çek Numarası
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                key: ValueKey('no_${item.id}'),
                                initialValue: item.chequeNumber,
                                decoration: const InputDecoration(
                                  hintText: 'Çek No (Opsiyonel)',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                ),
                                style: const TextStyle(fontSize: 11),
                                onChanged: (val) {
                                  localCheques[i] = item.copyWith(chequeNumber: val);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Banka Adı
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                key: ValueKey('bank_${item.id}'),
                                initialValue: item.bankName,
                                decoration: const InputDecoration(
                                  hintText: 'Banka (Opsiyonel)',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                ),
                                style: const TextStyle(fontSize: 11),
                                onChanged: (val) {
                                  localCheques[i] = item.copyWith(bankName: val);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Keşideci
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                key: ValueKey('drw_${item.id}'),
                                initialValue: item.drawerName,
                                decoration: const InputDecoration(
                                  hintText: 'Keşideci (Opsiyonel)',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                ),
                                style: const TextStyle(fontSize: 11),
                                onChanged: (val) {
                                  localCheques[i] = item.copyWith(drawerName: val);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Sil Butonu
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline, size: 18, color: AppColors.dangerRed),
                              tooltip: 'Satırı Sil',
                              onPressed: () {
                                setModalState(() => localCheques.removeAt(i));
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
        const SizedBox(height: 12),

        // Alt Analiz Paneli
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated.withOpacity(0.5),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Çekler Toplamı', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                    Text(
                      Formatters.formatCurrency(chequeTotal, symbol: _currency),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Teklif Tutarı (KDV Dahil)', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                    Text(
                      Formatters.formatCurrency(totalWithTax, symbol: _currency),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Fark Durumu', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                    if (diff.abs() < 0.01)
                      const Text('Tam Karşılıyor', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.successGreen))
                    else if (diff > 0)
                      Text('+${Formatters.formatCurrency(diff, symbol: _currency)} Fazla',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.accentCyan))
                    else
                      Text('${Formatters.formatCurrency(diff, symbol: _currency)} Kalan',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.dangerRed)),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Ağırlıklı Ortalama Vade', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                    Row(
                      children: [
                        Text(
                          '$avgDays Gün (${DateFormat('dd.MM.yyyy').format(avgDate)})',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          text: 'Teklife Aktar',
                          icon: Icons.sync,
                          variant: ButtonVariant.ghost,
                          height: 28,
                          fontSize: 10,
                          onPressed: () {
                            setState(() {
                              _paymentTermDaysCtrl.text = '$avgDays';
                              _paymentTermsNoteCtrl.text = 'MÜŞTERİ ÇEKİ İLE ÖDEME (AĞIRLIKLI ORT. VADE: $avgDays GÜN - ${DateFormat('dd.MM.yyyy').format(avgDate)})';
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Teklif vadesi $avgDays gün olarak güncellendi!')),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Simülasyon Modalı - Sekme 2: Kaç KG Mal Alınabilir? (3 Modlu Motor)
  Widget _buildModalTabKgEngine(
    BuildContext context,
    StateSetter setModalState,
    List<OrderItemModel> effectiveItems,
    double chequeTotal,
    double netChequeBudget,
    double taxMultiplier,
    int kgEngineMode,
    Function(int) onModeChange,
    bool includeTaxInKgCalc,
    Function(bool) onTaxToggle,
    Map<int, bool> lockedItems,
    Map<int, double> lockedKgs,
    List<MaturityItem> localCheques,
    BuildContext dlgCtx,
  ) {
    if (effectiveItems.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined, size: 48, color: AppColors.warningOrange),
            SizedBox(height: 12),
            Text(
              'Teklif sepetinde henüz ürün veya miktar bulunmuyor.',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            SizedBox(height: 6),
            Text(
              'Simülasyon yapabilmek için lütfen önce teklif formundan reçete seçip miktar belirleyin veya "+ Kalem Ekle" ile birden fazla reçete ekleyin.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (chequeTotal <= 0) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.attach_money_outlined, size: 48, color: AppColors.accentCyan),
            SizedBox(height: 12),
            Text(
              'Henüz çek tutarı girilmedi.',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            SizedBox(height: 6),
            Text(
              'Kaç kg mal alınabileceğini hesaplamak için lütfen "1. Çek Girişi & Vade Hesabı" sekmesinden müşteri çeklerini giriniz.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Revize 3: Modları açılır alt bar / dropdown yapalım (yatayda az yer kaplasın)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.accentCyan.withOpacity(0.5)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: kgEngineMode,
                  dropdownColor: const Color(0xFF0F172A),
                  icon: const Icon(Icons.arrow_drop_down, color: AppColors.accentCyan),
                  items: const [
                    DropdownMenuItem(
                      value: 0,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.pie_chart, size: 16, color: AppColors.primaryBlue),
                          SizedBox(width: 8),
                          Text('Mod A: Sepet Oranı (Pro-Rata Dağıtım)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: 1,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock_outline, size: 16, color: AppColors.accentCyan),
                          SizedBox(width: 8),
                          Text('Mod B: Kilitli / Öncelikli Reçete Dağıtımı', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: 2,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.compare_arrows, size: 16, color: AppColors.warningOrange),
                          SizedBox(width: 8),
                          Text('Mod C: Ayrı Ayrı Kapasite Analizi (Alternatifler)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) onModeChange(val);
                  },
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.accentCyan.withOpacity(0.4)),
              ),
              child: Text(
                'Toplam Çek Bütçesi: ${Formatters.formatCurrency(chequeTotal, symbol: _currency)}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Seçili Moda Göre İçerik
        Expanded(
          child: kgEngineMode == 0
              ? _buildKgEngineModeA(
                  effectiveItems,
                  chequeTotal,
                  netChequeBudget,
                  taxMultiplier,
                  localCheques,
                  dlgCtx,
                )
              : kgEngineMode == 1
                  ? _buildKgEngineModeB(
                      setModalState,
                      effectiveItems,
                      chequeTotal,
                      netChequeBudget,
                      taxMultiplier,
                      lockedItems,
                      lockedKgs,
                      localCheques,
                      dlgCtx,
                    )
                  : _buildKgEngineModeC(
                      effectiveItems,
                      chequeTotal,
                      netChequeBudget,
                      taxMultiplier,
                      localCheques,
                      dlgCtx,
                    ),
        ),
      ],
    );
  }

  /// Mod A: Sepet Oranı (Pro-Rata Dağıtım)
  Widget _buildKgEngineModeA(
    List<OrderItemModel> effectiveItems,
    double chequeTotal,
    double netChequeBudget,
    double taxMultiplier,
    List<MaturityItem> localCheques,
    BuildContext dlgCtx,
  ) {
    final currentBasketSubtotal = effectiveItems.fold(0.0, (s, i) => s + i.subtotal);
    final ratio = currentBasketSubtotal > 0 ? (netChequeBudget / currentBasketSubtotal) : 0.0;

    final simulatedItems = effectiveItems.map((it) {
      final newKg = it.targetAmountKg * ratio;
      final newSubtotal = newKg * it.unitPrice;
      final newTotalWithTax = newSubtotal * taxMultiplier;
      return {
        'item': it,
        'newKg': newKg,
        'newSubtotal': newSubtotal,
        'newTotalWithTax': newTotalWithTax,
        'share': currentBasketSubtotal > 0 ? (it.subtotal / currentBasketSubtotal * 100) : 0.0,
      };
    }).toList();

    final totalNewKg = simulatedItems.fold(0.0, (s, i) => s + (i['newKg'] as double));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.primaryBlue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.primaryBlue.withOpacity(0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.pie_chart, size: 16, color: AppColors.primaryBlue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mod A Açıklaması: Teklif sepetindeki reçetelerin oransal payı korunur. Toplam çek tutarına göre her bir reçetenin miktarı (kg) otomatik olarak artırılır veya azaltılır.',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: ListView.separated(
              itemCount: simulatedItems.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: AppColors.border.withOpacity(0.5)),
              itemBuilder: (ctx, i) {
                final row = simulatedItems[i];
                final it = row['item'] as OrderItemModel;
                final newKg = row['newKg'] as double;
                final share = row['share'] as double;
                final newTotal = row['newTotalWithTax'] as double;

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(it.displayDescription, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(
                            'Birim Fiyat: ${Formatters.formatUnitPrice(it.unitPrice, symbol: _currency)} • Sepet Payı: %${share.toStringAsFixed(1)}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Mevcut: ${Formatters.formatInt(it.targetAmountKg.round())} KG',
                                style: const TextStyle(fontSize: 11, color: AppColors.textMuted, decoration: TextDecoration.lineThrough),
                              ),
                              Text(
                                '${Formatters.formatInt(newKg.round())} KG',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.successGreen),
                              ),
                            ],
                          ),
                          const SizedBox(width: 20),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('Tutar', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                              Text(
                                Formatters.formatCurrency(newTotal, symbol: _currency),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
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
        ),
        const SizedBox(height: 12),

        // Alt Toplam ve Uygula Butonu
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Toplam Alınabilecek Miktar (KG)', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                Text(
                  '${Formatters.formatInt(totalNewKg.round())} KG',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                ),
              ],
            ),
            AppButton(
              text: 'Hesaplanan Bu Miktarları Teklife Uygula',
              icon: Icons.check_circle,
              variant: ButtonVariant.success,
              height: 38,
              fontSize: 12,
              onPressed: () {
                setState(() {
                  _quoteCheques.clear();
                  _quoteCheques.addAll(localCheques);

                  if (_quoteItems.isNotEmpty) {
                    for (int i = 0; i < _quoteItems.length; i++) {
                      final nKg = (_quoteItems[i].targetAmountKg * ratio).roundToDouble();
                      _quoteItems[i] = _quoteItems[i].copyWith(
                        targetAmountKg: nKg,
                        subtotal: nKg * _quoteItems[i].unitPrice,
                      );
                    }
                  } else {
                    final nKg = (effectiveItems.first.targetAmountKg * ratio).round();
                    _targetKgCtrl.text = Formatters.formatInt(nKg);
                  }
                });

                Navigator.pop(dlgCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Teklif miktarları verilen çeklere göre orantılı olarak (${Formatters.formatInt(totalNewKg.round())} kg) güncellendi!')),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  /// Mod B: Kilitli / Öncelikli Reçete Dağıtımı
  Widget _buildKgEngineModeB(
    StateSetter setModalState,
    List<OrderItemModel> effectiveItems,
    double chequeTotal,
    double netChequeBudget,
    double taxMultiplier,
    Map<int, bool> lockedItems,
    Map<int, double> lockedKgs,
    List<MaturityItem> localCheques,
    BuildContext dlgCtx,
  ) {
    // 1. Kilitli kalemlerin maliyeti
    double lockedTotalCostWithTax = 0.0;
    for (int i = 0; i < effectiveItems.length; i++) {
      if (lockedItems[i] == true) {
        final kg = lockedKgs[i] ?? effectiveItems[i].targetAmountKg;
        lockedTotalCostWithTax += (kg * effectiveItems[i].unitPrice) * taxMultiplier;
      }
    }

    final remainingChequeWithTax = chequeTotal - lockedTotalCostWithTax;
    final remainingNetBudget = remainingChequeWithTax > 0 ? (remainingChequeWithTax / taxMultiplier) : 0.0;

    // 2. Kilitsiz kalemlerin mevcut toplam tutarı
    double unlockedBaseSubtotal = 0.0;
    for (int i = 0; i < effectiveItems.length; i++) {
      if (lockedItems[i] != true) {
        unlockedBaseSubtotal += effectiveItems[i].subtotal;
      }
    }

    final unlockedRatio = unlockedBaseSubtotal > 0 ? (remainingNetBudget / unlockedBaseSubtotal) : 0.0;

    final simulatedItems = List.generate(effectiveItems.length, (i) {
      final it = effectiveItems[i];
      final isLocked = lockedItems[i] == true;
      final newKg = isLocked
          ? (lockedKgs[i] ?? it.targetAmountKg)
          : (it.targetAmountKg * unlockedRatio);
      final newSubtotal = newKg * it.unitPrice;
      final newTotalWithTax = newSubtotal * taxMultiplier;

      return {
        'index': i,
        'item': it,
        'isLocked': isLocked,
        'newKg': newKg,
        'newTotalWithTax': newTotalWithTax,
      };
    });

    final totalNewKg = simulatedItems.fold(0.0, (s, i) => s + (i['newKg'] as double));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.accentCyan.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.accentCyan.withOpacity(0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_outline, size: 16, color: AppColors.accentCyan),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mod B Açıklaması: Öncelikli ürünlerin miktarını kilitleyebilirsiniz. Kilitli ürünlerin bedeli çek bütçesinden düşülür ve kalan para diğer kilitsiz ürünlere paylaştırılır.',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Kalan Bütçe Göstergesi
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Kilitli Kalemler Maliyeti: ${Formatters.formatCurrency(lockedTotalCostWithTax, symbol: _currency)}',
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              Text(
                'Kilitsiz Ürünler İçin Kalan Bütçe: ${Formatters.formatCurrency(remainingChequeWithTax, symbol: _currency)}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: remainingChequeWithTax >= 0 ? AppColors.successGreen : AppColors.dangerRed,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
            child: ListView.separated(
              itemCount: simulatedItems.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: AppColors.border.withOpacity(0.5)),
              itemBuilder: (ctx, i) {
                final row = simulatedItems[i];
                final it = row['item'] as OrderItemModel;
                final isLocked = row['isLocked'] as bool;
                final newKg = row['newKg'] as double;
                final newTotal = row['newTotalWithTax'] as double;

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      // Kilit Butonu
                      IconButton(
                        icon: Icon(isLocked ? Icons.lock : Icons.lock_open,
                            color: isLocked ? AppColors.accentCyan : AppColors.textMuted, size: 20),
                        tooltip: isLocked ? 'Kilidi Aç' : 'Bu Miktarı Sabitle/Kilitle',
                        onPressed: () {
                          setModalState(() {
                            lockedItems[i] = !isLocked;
                            if (lockedItems[i] == true && !lockedKgs.containsKey(i)) {
                              lockedKgs[i] = it.targetAmountKg;
                            }
                          });
                        },
                      ),
                      const SizedBox(width: 8),

                      Expanded(
                        flex: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(it.displayDescription, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Text(
                              'Birim Fiyat: ${Formatters.formatUnitPrice(it.unitPrice, symbol: _currency)}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),

                      if (isLocked)
                        SizedBox(
                          width: 130,
                          child: TextFormField(
                            key: ValueKey('lock_kg_$i'),
                            initialValue: (lockedKgs[i] ?? it.targetAmountKg).toStringAsFixed(0),
                            decoration: const InputDecoration(
                              labelText: 'Sabit KG *',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            ),
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                            onChanged: (val) {
                              final p = Formatters.parseDouble(val, 0.0);
                              setModalState(() {
                                lockedKgs[i] = p;
                              });
                            },
                          ),
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Mevcut: ${Formatters.formatInt(it.targetAmountKg.round())} KG',
                              style: const TextStyle(fontSize: 10, color: AppColors.textMuted, decoration: TextDecoration.lineThrough),
                            ),
                            Text(
                              '${Formatters.formatInt(newKg.round())} KG',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.successGreen),
                            ),
                          ],
                        ),

                      const SizedBox(width: 20),
                      SizedBox(
                        width: 100,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('Tutar', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                            Text(
                              Formatters.formatCurrency(newTotal, symbol: _currency),
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Alt Toplam ve Uygula Butonu
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Toplam Alınabilecek Miktar (KG)', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                Text(
                  '${Formatters.formatInt(totalNewKg.round())} KG',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                ),
              ],
            ),
            AppButton(
              text: 'Kilitli Dağıtımı Teklife Uygula',
              icon: Icons.check_circle,
              variant: ButtonVariant.success,
              height: 38,
              fontSize: 12,
              onPressed: () {
                setState(() {
                  _quoteCheques.clear();
                  _quoteCheques.addAll(localCheques);

                  if (_quoteItems.isNotEmpty) {
                    for (int i = 0; i < _quoteItems.length; i++) {
                      final isLocked = lockedItems[i] == true;
                      final nKg = isLocked
                          ? (lockedKgs[i] ?? _quoteItems[i].targetAmountKg)
                          : (_quoteItems[i].targetAmountKg * unlockedRatio).roundToDouble();
                      _quoteItems[i] = _quoteItems[i].copyWith(
                        targetAmountKg: nKg,
                        subtotal: nKg * _quoteItems[i].unitPrice,
                      );
                    }
                  } else {
                    final isLocked = lockedItems[0] == true;
                    final nKg = isLocked
                        ? (lockedKgs[0] ?? effectiveItems.first.targetAmountKg).round()
                        : (effectiveItems.first.targetAmountKg * unlockedRatio).round();
                    _targetKgCtrl.text = Formatters.formatInt(nKg);
                  }
                });

                Navigator.pop(dlgCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Teklif miktarları kilitli dağıtıma göre (${Formatters.formatInt(totalNewKg.round())} kg) güncellendi!')),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  /// Mod C: Ayrı Ayrı Kapasite (Bütçenin %100'ü Tek Ürüne)
  Widget _buildKgEngineModeC(
    List<OrderItemModel> effectiveItems,
    double chequeTotal,
    double netChequeBudget,
    double taxMultiplier,
    List<MaturityItem> localCheques,
    BuildContext dlgCtx,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.border),
          ),
          child: const Row(
            children: [
              Icon(Icons.compare_arrows, size: 16, color: AppColors.accentCyan),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mod C Açıklaması: Müşteri elindeki toplam çek tutarının (%100) tamamını sadece tek bir reçeteye yatırsaydı, o üründen kaç kg alabilirdi?',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 450,
              mainAxisExtent: 140,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: effectiveItems.length,
            itemBuilder: (ctx, i) {
              final it = effectiveItems[i];
              final maxKg = it.unitPrice > 0 ? (netChequeBudget / it.unitPrice).round() : 0;
              final grossUnitPrice = it.unitPrice * taxMultiplier;

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.accentCyan.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            it.displayDescription,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.primaryBlue.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
                          child: Text(
                            Formatters.formatUnitPrice(grossUnitPrice, symbol: '$_currency/kg'),
                            style: const TextStyle(fontSize: 10, color: AppColors.primaryBlue, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Alınabilecek Kapasite', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                            Text(
                              '${Formatters.formatInt(maxKg)} KG',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.successGreen),
                            ),
                          ],
                        ),
                        AppButton(
                          text: 'Bu Reçeteyi Seç',
                          icon: Icons.check,
                          variant: ButtonVariant.ghost,
                          height: 30,
                          fontSize: 10,
                          onPressed: () {
                            setState(() {
                              _quoteCheques.clear();
                              _quoteCheques.addAll(localCheques);

                              // Sadece bu ürünü ve miktarını teklife uygula
                              _quoteItems.clear();
                              _targetKgCtrl.text = Formatters.formatInt(maxKg);
                              _productDescCtrl.text = it.productDescription ?? '';
                              _grossProfitCtrl.text = it.grossProfitPerKg > 0 ? it.grossProfitPerKg.toStringAsFixed(3) : '';
                            });

                            Navigator.pop(dlgCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('${it.displayDescription} (${Formatters.formatInt(maxKg)} kg) teklife aktarıldı!')),
                            );
                          },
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

  /// Taksitlendirme Sihirbazı Modalı (Çoklu Para Birimi Destekli)
  void _showInstallmentWizardDialog(
    BuildContext context,
    StateSetter setParentState,
    List<MaturityItem> localCheques,
    double defaultAmount, {
    required double activeUsdTry,
    required double activeEurUsd,
  }) {
    int count = 3;
    int intervalDays = 30;
    int startDays = 30;
    String selectedCurrency = _currency;
    double splitAmount = defaultAmount;
    final amountController = TextEditingController(text: splitAmount > 0 ? splitAmount.toStringAsFixed(2) : '');

    showDialog(
      context: context,
      builder: (wCtx) {
        return StatefulBuilder(
          builder: (context, setWizardState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF0F172A),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: AppColors.border)),
              title: const Row(
                children: [
                  Icon(Icons.auto_mode, color: AppColors.accentCyan, size: 20),
                  SizedBox(width: 8),
                  Text('Hızlı Taksitlendirme Sihirbazı', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        // Para Birimi Seçimi
                        SizedBox(
                          width: 110,
                          child: DropdownButtonFormField<String>(
                            value: selectedCurrency,
                            dropdownColor: AppColors.surfaceElevated,
                            decoration: const InputDecoration(
                              labelText: 'Para Birimi',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
                              DropdownMenuItem(value: 'USD', child: Text('USD (\$)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.successGreen))),
                              DropdownMenuItem(value: 'EUR', child: Text('EUR (€)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                            ],
                            onChanged: (val) {
                              if (val != null && val != selectedCurrency) {
                                setWizardState(() {
                                  // Tutarı yeni seçilen kura çevir
                                  final oldCurr = selectedCurrency;
                                  selectedCurrency = val;
                                  // Eski birimden Teklif para birimine, oradan da yeni birime dönüştür
                                  double amtInQuoteCurr = splitAmount;
                                  if (oldCurr == 'TRY' && _currency == 'USD') {
                                    amtInQuoteCurr = splitAmount / activeUsdTry;
                                  } else if (oldCurr == 'EUR' && _currency == 'USD') {
                                    amtInQuoteCurr = splitAmount * activeEurUsd;
                                  } else if (oldCurr == 'USD' && _currency == 'TRY') {
                                    amtInQuoteCurr = splitAmount * activeUsdTry;
                                  } else if (oldCurr == 'EUR' && _currency == 'TRY') {
                                    amtInQuoteCurr = (splitAmount * activeEurUsd) * activeUsdTry;
                                  }

                                  if (val == _currency) {
                                    splitAmount = amtInQuoteCurr;
                                  } else if (val == 'TRY' && _currency == 'USD') {
                                    splitAmount = amtInQuoteCurr * activeUsdTry;
                                  } else if (val == 'EUR' && _currency == 'USD') {
                                    splitAmount = amtInQuoteCurr / activeEurUsd;
                                  } else if (val == 'USD' && _currency == 'TRY') {
                                    splitAmount = amtInQuoteCurr / activeUsdTry;
                                  } else if (val == 'EUR' && _currency == 'TRY') {
                                    splitAmount = (amtInQuoteCurr / activeUsdTry) / activeEurUsd;
                                  }

                                  amountController.text = splitAmount.toStringAsFixed(2);
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        // Bölünecek Toplam Tutar
                        Expanded(
                          child: TextFormField(
                            controller: amountController,
                            decoration: InputDecoration(
                              labelText: 'Toplam Tutar ($selectedCurrency)',
                              helperText: selectedCurrency != _currency ? 'Teklif: $_currency (Kurdan uyarlandı)' : 'Varsayılan Teklif Tutarı',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (val) {
                              splitAmount = Formatters.parseDouble(val, 0.0);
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
                            initialValue: '$count',
                            decoration: const InputDecoration(labelText: 'Taksit Sayısı (Adet)'),
                            keyboardType: TextInputType.number,
                            onChanged: (val) {
                              count = int.tryParse(val) ?? 3;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            initialValue: '$startDays',
                            decoration: const InputDecoration(labelText: 'İlk Vade (Gün Sonra)'),
                            keyboardType: TextInputType.number,
                            onChanged: (val) {
                              startDays = int.tryParse(val) ?? 30;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: '$intervalDays',
                      decoration: const InputDecoration(
                        labelText: 'Taksitler Arası Gün Farkı',
                        helperText: 'Örn: 30 gün arayla bir sonraki çek',
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (val) {
                        intervalDays = int.tryParse(val) ?? 30;
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(wCtx),
                  child: const Text('İptal', style: TextStyle(color: AppColors.textMuted)),
                ),
                AppButton(
                  text: 'Taksitleri Oluştur',
                  icon: Icons.check,
                  variant: ButtonVariant.primary,
                  height: 34,
                  fontSize: 11,
                  onPressed: () {
                    if (count <= 0 || splitAmount <= 0) return;
                    final perAmount = splitAmount / count;
                    final now = DateTime.now();

                    setParentState(() {
                      localCheques.clear();
                      for (int i = 0; i < count; i++) {
                        final d = now.add(Duration(days: startDays + (i * intervalDays)));
                        localCheques.add(MaturityItem(
                          id: 'CHQ_${DateTime.now().millisecondsSinceEpoch}_$i',
                          dueDate: d,
                          amount: perAmount,
                          currency: selectedCurrency,
                          exchangeRate: activeUsdTry,
                          drawerName: _selectedCustomer?.name ?? '',
                          notes: '${i + 1}/$count Taksit Çeki',
                        ));
                      }
                    });

                    Navigator.pop(wCtx);
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Siparişe Açarken / Dönüştürürken Çekleri İnceleme ve Cariye & Çek Kasasına İşleme Onay Modalı
  void _showConfirmProcessChequesDialog(
    BuildContext context,
    OrderModel order,
    DatabaseService db, {
    required Function(List<MaturityItem> processedCheques, bool shouldPost) onProceed,
  }) {
    final cheques = List<MaturityItem>.from(order.quoteCheques ?? _quoteCheques);
    bool acceptMissingInfo = cheques.any((c) => c.isMissingInfo);

    // Çeklerin düzenlenebilir kopyası
    final List<MaturityItem> editableCheques = List.from(cheques);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (context, setDlgState) {
            final activeUsdTry = _customUsdTry ?? db.usdTrySell;
            final activeEurUsd = _customEurUsd ?? db.eurUsd;
            final totalChequeAmtInOrderCurr = editableCheques.fold(
              0.0,
              (s, c) => s + c.getEffectiveAmountIn(order.currency, usdTry: activeUsdTry, eurUsd: activeEurUsd),
            );
            final hasMissing = editableCheques.any((c) => c.isMissingInfo);

            return AlertDialog(
              backgroundColor: const Color(0xFF0F172A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.border),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: AppColors.accentCyan.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                    child: const Icon(Icons.account_balance_wallet, color: AppColors.accentCyan, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Çekleri Carisine ve Çek Kasasına İşle', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                        Text('Sipariş: ${order.orderId} • Müşteri: ${order.customerName}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 750,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bu siparişe bağlı toplam ${editableCheques.length} adet çek (≈ ${Formatters.formatCurrency(totalChequeAmtInOrderCurr, symbol: order.currency)}) tanımlanmış.',
                      style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Aşağıdaki listeden çek numarası ve banka bilgilerini kontrol edebilir, varsa eksik alanları tamamlayabilirsiniz. Çekler müşterinin carisine tahsilat olarak düşülecek ve Çek Portföyü Kasası\'na kaydedilecektir.',
                      style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 12),

                    // Çekler Düzenleme Tablosu
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: editableCheques.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: AppColors.border.withOpacity(0.5)),
                          itemBuilder: (ctx, i) {
                            final c = editableCheques[i];
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 25,
                                    child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.textMuted)),
                                  ),
                                  // Vade
                                  SizedBox(
                                    width: 85,
                                    child: Text(
                                      DateFormat('dd.MM.yyyy').format(c.dueDate),
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                    ),
                                  ),
                                  // Tutar
                                  SizedBox(
                                    width: 115,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          Formatters.formatCurrency(c.amount, symbol: c.currency),
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                        ),
                                        if (c.currency != order.currency) ...[
                                          const SizedBox(height: 1),
                                          Text(
                                            '≈ ${Formatters.formatCurrency(c.getEffectiveAmountIn(order.currency, usdTry: activeUsdTry, eurUsd: activeEurUsd), symbol: order.currency)}',
                                            style: const TextStyle(fontSize: 10, color: AppColors.accentCyan, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Çek No
                                  Expanded(
                                    child: TextFormField(
                                      initialValue: c.chequeNumber,
                                      decoration: InputDecoration(
                                        hintText: 'Çek No *',
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                        border: OutlineInputBorder(
                                          borderSide: BorderSide(color: c.chequeNumber.trim().isEmpty ? AppColors.warningOrange : AppColors.border),
                                        ),
                                      ),
                                      style: const TextStyle(fontSize: 11),
                                      onChanged: (val) {
                                        editableCheques[i] = c.copyWith(chequeNumber: val);
                                        setDlgState(() {});
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Banka Adı
                                  Expanded(
                                    child: TextFormField(
                                      initialValue: c.bankName,
                                      decoration: InputDecoration(
                                        hintText: 'Banka Adı *',
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                        border: OutlineInputBorder(
                                          borderSide: BorderSide(color: c.bankName.trim().isEmpty ? AppColors.warningOrange : AppColors.border),
                                        ),
                                      ),
                                      style: const TextStyle(fontSize: 11),
                                      onChanged: (val) {
                                        editableCheques[i] = c.copyWith(bankName: val);
                                        setDlgState(() {});
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Keşideci
                                  Expanded(
                                    child: TextFormField(
                                      initialValue: c.drawerName.isNotEmpty ? c.drawerName : order.customerName,
                                      decoration: const InputDecoration(
                                        hintText: 'Keşideci',
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                      ),
                                      style: const TextStyle(fontSize: 11),
                                      onChanged: (val) {
                                        editableCheques[i] = c.copyWith(drawerName: val);
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Eksik Bilgili Çek Onay Kutusu
                    if (hasMissing)
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.warningOrange.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.warningOrange.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: acceptMissingInfo,
                              activeColor: AppColors.warningOrange,
                              onChanged: (val) {
                                if (val != null) setDlgState(() => acceptMissingInfo = val);
                              },
                            ),
                            const Expanded(
                              child: Text(
                                'Çek no veya banka adı boş olan çekleri "[Eksik Bilgili Çek]" olarak kasaya işle (Daha sonra Finans modülünden güncellenebilir).',
                                style: TextStyle(fontSize: 11, color: AppColors.warningOrange, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dlgCtx),
                  child: const Text('İptal', style: TextStyle(color: AppColors.textMuted)),
                ),
                AppButton(
                  text: 'İşlemeden Sadece Siparişi Aç',
                  icon: Icons.check,
                  variant: ButtonVariant.ghost,
                  height: 34,
                  fontSize: 11,
                  onPressed: () {
                    Navigator.pop(dlgCtx);
                    onProceed(editableCheques, false);
                  },
                ),
                AppButton(
                  text: 'Evet, Carisine & Çek Kasasına İşle',
                  icon: Icons.account_balance,
                  variant: ButtonVariant.success,
                  height: 34,
                  fontSize: 11,
                  onPressed: () {
                    if (hasMissing && !acceptMissingInfo) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Lütfen eksik alanları doldurunuz veya "Eksik bilgili işle" seçeneğini işaretleyiniz!')),
                      );
                      return;
                    }
                    Navigator.pop(dlgCtx);
                    onProceed(editableCheques, true);
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  // 1. Hazırlanan Teklifler Sekmesi
  Widget _buildQuotesSection(BuildContext context, DatabaseService db) {
    final quotes = db.orders.where((o) => o.status == 'QUOTE').toList();

    if (quotes.isEmpty) {
      return const DarkCard(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              'Henüz bekleyen teklif taslağı bulunmuyor. Yukarıdaki formdan "Teklif Kaydet" butonuna basarak yeni bir teklif hazırlayabilirsiniz.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: quotes.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) {
        final q = quotes[i];
        final isMobileCard = MediaQuery.of(context).size.width < 900;
        final itemsDesc = q.items.isNotEmpty
            ? '${q.items.length} Kalem Ürün • Toplam ${Formatters.formatInt(q.totalTargetKg.round())} kg'
            : 'Reçete: ${q.recipeName} • ${Formatters.formatInt(q.targetAmountKg.round())} kg';

        return DarkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isMobileCard)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${q.customerName} (${q.orderId})',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.textMuted.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text('TEKLİF TASLAĞI',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$itemsDesc • ${Formatters.formatCurrency(q.totalWithTax, symbol: q.currency)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    if (q.quoteCheques != null && q.quoteCheques!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.payment, size: 13, color: AppColors.accentCyan),
                          const SizedBox(width: 4),
                          Text(
                            '${q.quoteCheques!.length} Çek (${Formatters.formatCurrency(q.quoteCheques!.fold(0.0, (s, c) => s + c.amount), symbol: q.currency)})',
                            style: const TextStyle(fontSize: 11, color: AppColors.accentCyan, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            text: 'Siparişe Dönüştür',
                            icon: Icons.check_circle,
                            variant: ButtonVariant.success,
                            height: 32,
                            fontSize: 11,
                            onPressed: () => _handleConvertToOrder(q, db),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          icon: const Icon(Icons.picture_as_pdf, size: 18, color: AppColors.accentCyan),
                          tooltip: 'Proforma PDF Önizle',
                          onPressed: () => _handlePreviewExistingQuote(context, q, db),
                        ),
                        IconButton(
                          icon: const Icon(Icons.assignment_outlined, size: 18, color: AppColors.accentCyan),
                          tooltip: 'Hammadde İhtiyaç Listesi (PDF)',
                          onPressed: () => _handlePreviewExistingQuoteMaterialReq(context, q, db),
                        ),
                        IconButton(
                          icon: const Icon(Icons.precision_manufacturing_outlined, size: 18, color: AppColors.warningOrange),
                          tooltip: 'İş Emri Formu (PDF)',
                          onPressed: () => _handlePreviewExistingQuoteWorkOrder(context, q, db),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                          onPressed: () {
                            db.deleteOrder(q.orderId);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${q.orderId} silindi.')));
                          },
                        ),
                      ],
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
                        Row(
                          children: [
                            Text('${q.customerName} (${q.orderId})',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.textMuted.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('TEKLİF TASLAĞI',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                            ),
                            if (q.quoteCheques != null && q.quoteCheques!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.accentCyan.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: AppColors.accentCyan.withOpacity(0.4)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.payment, size: 12, color: AppColors.accentCyan),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${q.quoteCheques!.length} Çek (${Formatters.formatCurrency(q.quoteCheques!.fold(0.0, (s, c) => s + c.amount), symbol: q.currency)})',
                                      style: const TextStyle(fontSize: 10, color: AppColors.accentCyan, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$itemsDesc • Vade: ${q.paymentTermDays} Gün • Toplam (KDV Dahil): ${Formatters.formatCurrency(q.totalWithTax, symbol: q.currency)}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        AppButton(
                          text: 'Siparişe Dönüştür',
                          icon: Icons.check_circle,
                          variant: ButtonVariant.success,
                          height: 32,
                          fontSize: 11,
                          onPressed: () => _handleConvertToOrder(q, db),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.picture_as_pdf, size: 18, color: AppColors.accentCyan),
                          tooltip: 'Proforma PDF Önizle',
                          onPressed: () => _handlePreviewExistingQuote(context, q, db),
                        ),
                        IconButton(
                          icon: const Icon(Icons.assignment_outlined, size: 18, color: AppColors.accentCyan),
                          tooltip: 'Hammadde İhtiyaç Listesi (PDF)',
                          onPressed: () => _handlePreviewExistingQuoteMaterialReq(context, q, db),
                        ),
                        IconButton(
                          icon: const Icon(Icons.precision_manufacturing_outlined, size: 18, color: AppColors.warningOrange),
                          tooltip: 'İş Emri Formu (PDF)',
                          onPressed: () => _handlePreviewExistingQuoteWorkOrder(context, q, db),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                          tooltip: 'Teklifi Sil',
                          onPressed: () {
                            db.deleteOrder(q.orderId);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('${q.orderId} silindi.')),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  void _handleConvertToOrder(OrderModel q, DatabaseService db) {
    if (q.quoteCheques != null && q.quoteCheques!.isNotEmpty) {
      _showConfirmProcessChequesDialog(
        context,
        q,
        db,
        onProceed: (processedCheques, shouldPost) {
          _finalizeConvertToOrder(
            q,
            db,
            processedCheques: processedCheques,
            shouldPost: shouldPost,
          );
        },
      );
      return;
    }
    _finalizeConvertToOrder(q, db);
  }

  void _finalizeConvertToOrder(
    OrderModel q,
    DatabaseService db, {
    List<MaturityItem>? processedCheques,
    bool shouldPost = false,
  }) async {
    final promoted = q.copyWith(
      orderId: q.orderId.startsWith('TEK-')
          ? q.orderId.replaceFirst('TEK-', 'SIP-')
          : 'SIP-${DateTime.now().year}-${db.orders.where((o) => o.status != 'QUOTE').length + 1001}',
      status: 'PENDING',
      quoteCheques: processedCheques ?? q.quoteCheques,
    );
    db.deleteOrder(q.orderId);
    db.addOrUpdateOrder(promoted);
    db.reserveRawMaterialsForOrder(promoted);

    if (shouldPost && processedCheques != null && processedCheques.isNotEmpty) {
      final uRate = _customUsdTry ?? (db.usdTrySell > 0 ? db.usdTrySell : 34.50);
      final eRate = _customEurUsd ?? (db.eurUsd > 0 ? db.eurUsd : 1.085);

      for (int i = 0; i < processedCheques.length; i++) {
        final chqItem = processedCheques[i];
        final rate = chqItem.currency == 'USD'
            ? uRate
            : (chqItem.currency == 'EUR' ? (uRate * eRate) : 1.0);

        final chqModel = ChequeModel(
          id: 'CHK-${DateTime.now().millisecondsSinceEpoch}-$i',
          chequeNumber: chqItem.chequeNumber.trim().isNotEmpty ? chqItem.chequeNumber.trim() : 'BELİRTİLMEDİ',
          type: 'CUSTOMER',
          status: 'PORTFOLIO',
          amount: chqItem.amount,
          currency: chqItem.currency,
          exchangeRate: rate,
          dueDate: chqItem.dueDate,
          issueDate: DateTime.now(),
          bankName: chqItem.bankName.trim().isNotEmpty ? chqItem.bankName.trim() : 'Banka Belirtilmedi',
          drawerName: chqItem.drawerName.trim().isNotEmpty ? chqItem.drawerName.trim() : promoted.customerName,
          fromCustomerId: promoted.customerId,
          fromCustomerName: promoted.customerName,
          notes: chqItem.isMissingInfo
              ? '[Eksik Bilgili Çek] ${chqItem.notes}'.trim()
              : chqItem.notes.trim(),
        );

        await db.executeCustomerCollection(
          customerId: promoted.customerId,
          collectionMethod: 'CHEQUE',
          amount: chqItem.amount,
          currency: chqItem.currency,
          newCheque: chqModel,
          exchangeRate: rate,
          documentNo: chqModel.chequeNumber,
          description: 'Sipariş (${promoted.orderId}) Çek Tahsilatı (${chqItem.currency}): ${chqModel.bankName} - ${chqModel.chequeNumber}',
        );
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(shouldPost
            ? '${promoted.orderId} siparişe dönüştürüldü ve ${processedCheques?.length ?? 0} adet çek cariye & kasaya işlendi!'
            : '${promoted.orderId} teklifi başarıyla aktif siparişe dönüştürüldü!'),
      ),
    );
  }

  void _handlePreviewExistingQuote(BuildContext context, OrderModel q, DatabaseService db) {
    PdfService.showPdfViewerDialog(
      context,
      title: 'Proforma - ${q.orderId}',
      buildPdf: () => PdfService.generateQuotePdf(q),
      convertButtonText: 'Siparişe Dönüştür',
      onConvert: () => _handleConvertToOrder(q, db),
    );
  }

  void _handlePreviewExistingQuoteMaterialReq(BuildContext context, OrderModel ord, DatabaseService db) {
    final items = ord.items.isNotEmpty
        ? ord.items
        : [
            OrderItemModel(
              recipeId: ord.recipeId,
              recipeName: ord.recipeName,
              productDescription: ord.recipeName,
              targetAmountKg: ord.targetAmountKg,
              rawCostPerKg: ord.rawCostPerKg,
              grossProfitPerKg: ord.grossProfitPerKg,
              cashUnitPrice: ord.unitPrice,
              paymentTermDays: ord.paymentTermDays,
              monthlyTermRatePct: 0,
              termInterestPerKg: ord.paymentTermInterestPerKg,
              unitPrice: ord.unitPrice,
              subtotal: ord.targetAmountKg * ord.unitPrice,
            )
          ];

    PdfService.showPdfViewerDialog(
      context,
      title: 'Ihtiyac_Listesi_${ord.orderId}',
      buildPdf: () => PdfService.generateMaterialRequirementsPdf(
        title: ord.status == 'QUOTE' ? 'TEKLİF HAMMADDE İHTİYAÇ LİSTESİ' : 'SİPARİŞ HAMMADDE İHTİYAÇ LİSTESİ',
        documentNo: ord.orderId,
        customerName: ord.customerName,
        date: ord.createdAt ?? DateTime.now(),
        items: items,
        db: db,
      ),
    );
  }

  void _handlePreviewExistingQuoteWorkOrder(BuildContext context, OrderModel ord, DatabaseService db) {
    RecipeModel? recipe;
    try {
      recipe = db.recipes.firstWhere((r) => r.recipeId == ord.recipeId);
    } catch (_) {
      recipe = null;
    }

    PdfService.showPdfViewerDialog(
      context,
      title: 'Is_Emri_${ord.orderId}',
      buildPdf: () => PdfService.generateWorkOrderHardCopyPdf(
        order: ord,
        recipe: recipe,
      ),
    );
  }

  // 2. Aktif Siparişler Sekmesi
  Widget _buildActiveOrdersSection(BuildContext context, DatabaseService db) {
    final activeOrders = db.orders.where((o) => o.status != 'QUOTE' && o.status != 'COMPLETED' && o.status != 'CANCELLED').toList();

    final totalTarget = activeOrders.fold(0.0, (s, o) => s + o.totalTargetKg);
    final totalProduced = activeOrders.fold(0.0, (s, o) => s + o.producedAmountKg);
    final totalShipped = activeOrders.fold(0.0, (s, o) => s + o.shippedAmountKg);

    return Column(
      children: [
        OrderStatusCounterBar(
          targetKg: totalTarget,
          producedKg: totalProduced,
          shippedKg: totalShipped,
          statusLabel: '${activeOrders.length} Aktif Sipariş',
        ),
        const SizedBox(height: 12),
        if (activeOrders.isEmpty)
          const DarkCard(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('Aktif üretim havuzunda bekleyen sipariş bulunmuyor.', style: TextStyle(color: AppColors.textMuted)),
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: activeOrders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (ctx, i) {
              final ord = activeOrders[i];
              return DarkCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('${ord.customerName} (${ord.orderId})',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.accentCyan.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(ord.status,
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${ord.items.isNotEmpty ? "${ord.items.length} Kalem Ürün" : ord.recipeName} • Hedef: ${Formatters.formatKg(ord.totalTargetKg)} • Üretilen: ${Formatters.formatKg(ord.producedAmountKg)} • Sevk: ${Formatters.formatKg(ord.shippedAmountKg)}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text('Termin: ${ord.dueDate != null ? Formatters.formatDate(ord.dueDate!) : '-'}',
                            style: const TextStyle(fontSize: 12, color: AppColors.warningOrange)),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.picture_as_pdf, size: 18, color: AppColors.accentCyan),
                          tooltip: 'Proforma PDF Önizle',
                          onPressed: () {
                            PdfService.showPdfViewerDialog(
                              context,
                              title: 'Sipariş_${ord.orderId}',
                              buildPdf: () => PdfService.generateQuotePdf(ord),
                            );
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.assignment_outlined, size: 18, color: AppColors.accentCyan),
                          tooltip: 'Hammadde İhtiyaç Listesi (PDF)',
                          onPressed: () => _handlePreviewExistingQuoteMaterialReq(context, ord, db),
                        ),
                        IconButton(
                          icon: const Icon(Icons.precision_manufacturing_outlined, size: 18, color: AppColors.warningOrange),
                          tooltip: 'İş Emri Formu (PDF)',
                          onPressed: () => _handlePreviewExistingQuoteWorkOrder(context, ord, db),
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert, size: 18),
                          onSelected: (val) {
                            if (val == 'REVERT') {
                              db.revertOrderToQuote(ord.orderId);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('${ord.orderId} siparişi teklif aşamasına geri alındı.')),
                              );
                            } else if (val == 'DELETE') {
                              db.deleteOrder(ord.orderId);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('${ord.orderId} siparişi iptal edildi ve silindi.')),
                              );
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'REVERT',
                              child: Row(
                                children: [
                                  Icon(Icons.undo, size: 16, color: AppColors.warningOrange),
                                  SizedBox(width: 8),
                                  Text('Siparişi Teklife Geri Al', style: TextStyle(fontSize: 12)),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'DELETE',
                              child: Row(
                                children: [
                                  Icon(Icons.delete, size: 16, color: AppColors.dangerRed),
                                  SizedBox(width: 8),
                                  Text('Siparişi İptal Et / Sil', style: TextStyle(fontSize: 12, color: AppColors.dangerRed)),
                                ],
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
      ],
    );
  }

  // 3. Sipariş Arşivi Sekmesi
  Widget _buildOrderArchiveSection(BuildContext context, DatabaseService db) {
    final filtered = db.orders.where((o) {
      final matchesSearch = o.orderId.toLowerCase().contains(_archiveSearch.toLowerCase()) ||
          o.customerName.toLowerCase().contains(_archiveSearch.toLowerCase()) ||
          o.recipeName.toLowerCase().contains(_archiveSearch.toLowerCase());
      final matchesCustomer = _archiveCustomer == 'Tümü' || o.customerName == _archiveCustomer;
      final matchesStatus = _archiveStatus == 'Tümü' || o.status == _archiveStatus;
      return matchesSearch && matchesCustomer && matchesStatus;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DarkCard(
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Sipariş No, Müşteri veya Reçete ile ara...',
                    prefixIcon: Icon(Icons.search, size: 18),
                    isDense: true,
                  ),
                  onChanged: (val) => setState(() => _archiveSearch = val),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _archiveCustomer,
                  decoration: const InputDecoration(labelText: 'Müşteri Filtresi', isDense: true),
                  dropdownColor: AppColors.surfaceElevated,
                  items: ['Tümü', ...db.customers.map((c) => c.name)].map((name) {
                    return DropdownMenuItem(value: name, child: Text(name, style: const TextStyle(fontSize: 12)));
                  }).toList(),
                  onChanged: (val) => setState(() => _archiveCustomer = val ?? 'Tümü'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _archiveStatus,
                  decoration: const InputDecoration(labelText: 'Durum Filtresi', isDense: true),
                  dropdownColor: AppColors.surfaceElevated,
                  items: const [
                    DropdownMenuItem(value: 'Tümü', child: Text('Tümü')),
                    DropdownMenuItem(value: 'QUOTE', child: Text('Teklif Taslağı')),
                    DropdownMenuItem(value: 'PENDING', child: Text('Bekleyen Sipariş')),
                    DropdownMenuItem(value: 'IN_PRODUCTION', child: Text('Üretimde')),
                    DropdownMenuItem(value: 'COMPLETED', child: Text('Tamamlandı')),
                  ],
                  onChanged: (val) => setState(() => _archiveStatus = val ?? 'Tümü'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        DarkCard(
          child: filtered.isEmpty
              ? const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('Arama kriterine uygun sipariş bulunamadı.')))
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('SİPARİŞ NO')),
                      DataColumn(label: Text('TARİH')),
                      DataColumn(label: Text('MÜŞTERİ')),
                      DataColumn(label: Text('REÇETE / KALEM')),
                      DataColumn(label: Text('HEDEF KG')),
                      DataColumn(label: Text('ÜRETİLEN')),
                      DataColumn(label: Text('SEVK EDİLEN')),
                      DataColumn(label: Text('GENEL TUTAR')),
                      DataColumn(label: Text('DURUM')),
                      DataColumn(label: Text('İŞLEM')),
                    ],
                    rows: filtered.map((ord) {
                      Color statusColor;
                      String statusText;
                      switch (ord.status) {
                        case 'QUOTE':
                          statusColor = AppColors.textMuted;
                          statusText = 'TEKLİF';
                          break;
                        case 'PENDING':
                          statusColor = AppColors.warningOrange;
                          statusText = 'BEKLİYOR';
                          break;
                        case 'IN_PRODUCTION':
                          statusColor = AppColors.primaryBlue;
                          statusText = 'ÜRETİMDE';
                          break;
                        case 'COMPLETED':
                          statusColor = AppColors.successGreen;
                          statusText = 'TAMAMLANDI';
                          break;
                        default:
                          statusColor = AppColors.textSecondary;
                          statusText = ord.status;
                      }

                      return DataRow(
                        cells: [
                          DataCell(Text(ord.orderId, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                          DataCell(Text(ord.createdAt != null ? Formatters.formatDate(ord.createdAt!) : '-', style: const TextStyle(fontSize: 11))),
                          DataCell(Text(ord.customerName)),
                          DataCell(Text(ord.items.isNotEmpty ? '${ord.items.length} Kalem Ürün' : ord.recipeName)),
                          DataCell(Text(Formatters.formatKg(ord.totalTargetKg))),
                          DataCell(Text(Formatters.formatKg(ord.producedAmountKg))),
                          DataCell(Text(Formatters.formatKg(ord.shippedAmountKg))),
                          DataCell(Text(Formatters.formatCurrency(ord.totalWithTax, symbol: ord.currency),
                              style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                statusText,
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor),
                              ),
                            ),
                          ),
                          DataCell(
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.picture_as_pdf, size: 16, color: AppColors.accentCyan),
                                  tooltip: 'Proforma PDF Önizle',
                                  onPressed: () {
                                    PdfService.showPdfViewerDialog(
                                      context,
                                      title: '${ord.orderId}_Belge',
                                      buildPdf: () => PdfService.generateQuotePdf(ord),
                                    );
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.assignment_outlined, size: 16, color: AppColors.accentCyan),
                                  tooltip: 'Hammadde İhtiyaç Listesi (PDF)',
                                  onPressed: () => _handlePreviewExistingQuoteMaterialReq(context, ord, db),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.precision_manufacturing_outlined, size: 16, color: AppColors.warningOrange),
                                  tooltip: 'İş Emri Formu (PDF)',
                                  onPressed: () => _handlePreviewExistingQuoteWorkOrder(context, ord, db),
                                ),
                                if (ord.status != 'QUOTE')
                                  IconButton(
                                    icon: const Icon(Icons.undo, size: 16, color: AppColors.warningOrange),
                                    tooltip: 'Teklife Geri Al',
                                    onPressed: () => db.revertOrderToQuote(ord.orderId),
                                  ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.dangerRed),
                                  tooltip: 'Sil',
                                  onPressed: () => db.deleteOrder(ord.orderId),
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
      ],
    );
  }

  // Müşteri (Cari Kartı) Arama Modalı
  void _showCustomerSearchModal(BuildContext context, DatabaseService db) {
    String query = '';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final results = db.customers.where((c) {
            final q = query.toLowerCase();
            return c.name.toLowerCase().contains(q) ||
                c.taxNo.toLowerCase().contains(q) ||
                c.city.toLowerCase().contains(q) ||
                c.customerId.toLowerCase().contains(q);
          }).toList();

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Müşteri (Cari Kartı) Ara ve Seç'),
            content: SizedBox(
              width: 580,
              height: 480,
              child: Column(
                children: [
                  TextField(
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Firma adı, vergi no, şehir veya cari kodu ile ara...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (val) => setModalState(() => query = val),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: results.isEmpty
                        ? const Center(child: Text('Aranan kriterde müşteri bulunamadı.', style: TextStyle(color: AppColors.textMuted)))
                        : ListView.separated(
                            itemCount: results.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (ctx, i) {
                              final c = results[i];
                              final isSelected = _selectedCustomer?.customerId == c.customerId;
                              final customerRecipeCount = db.recipes.where((r) => r.customerName.toLowerCase() == c.name.toLowerCase() || r.name.toLowerCase().contains(c.name.toLowerCase())).length;

                              return ListTile(
                                leading: Icon(Icons.business, color: isSelected ? AppColors.accentCyan : AppColors.textMuted),
                                title: Text(c.name, style: TextStyle(fontWeight: FontWeight.bold, color: isSelected ? AppColors.accentCyan : AppColors.textPrimary)),
                                subtitle: Text(
                                  '${c.city} • Vergi: ${c.taxNo.isNotEmpty ? c.taxNo : "-"} • ${c.countryType == "YURT_DISI" ? "İhracat (%0 KDV)" : "Yurtiçi (%20 KDV)"} • $customerRecipeCount Kayıtlı Reçete',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                                trailing: isSelected ? const Icon(Icons.check, color: AppColors.accentCyan) : null,
                                onTap: () {
                                  setState(() {
                                    _selectedCustomer = c;
                                    _isExport = c.countryType == 'YURT_DISI';
                                    _taxRatePct = _isExport ? 0.0 : 20.0;
                                    _currency = c.defaultCurrency;

                                    // Müşteriye ait reçetelerden ilkini varsa otomatik seç
                                    final custRecipe = db.recipes.where((r) => r.customerName.toLowerCase() == c.name.toLowerCase() || r.name.toLowerCase().contains(c.name.toLowerCase())).firstOrNull;
                                    if (custRecipe != null) {
                                      _selectedRecipe = custRecipe;
                                      _productDescCtrl.text = custRecipe.name;
                                    }
                                  });
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat')),
            ],
          );
        },
      ),
    );
  }

  // Gelişmiş Reçete Arama Modalı (Müşteri Reçeteleri EN ÜSTTE)
  void _showRecipeSearchModal(BuildContext context, DatabaseService db) {
    String modalQuery = '';
    double modalMinShore = 40.0;
    double modalMaxShore = 100.0;
    double modalMinDensity = 1.0;
    double modalMaxDensity = 2.0;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final results = db.recipes.where((r) {
            final matchesText = r.name.toLowerCase().contains(modalQuery.toLowerCase()) ||
                r.customerName.toLowerCase().contains(modalQuery.toLowerCase()) ||
                r.recipeId.toLowerCase().contains(modalQuery.toLowerCase()) ||
                r.properties.toLowerCase().contains(modalQuery.toLowerCase());

            final shoreNum = double.tryParse(r.measuredShore.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 75.0;
            final matchesShore = shoreNum >= modalMinShore && shoreNum <= modalMaxShore;
            final matchesDensity = r.measuredDensity >= modalMinDensity && r.measuredDensity <= modalMaxDensity;

            return matchesText && matchesShore && matchesDensity;
          }).toList();

          // Seçili müşteriye ait reçeteler EN ÜSTTE sıralanır
          results.sort((a, b) {
            final aCustomer = _selectedCustomer != null &&
                (a.customerName.toLowerCase() == _selectedCustomer!.name.toLowerCase() ||
                    a.name.toLowerCase().contains(_selectedCustomer!.name.toLowerCase()));
            final bCustomer = _selectedCustomer != null &&
                (b.customerName.toLowerCase() == _selectedCustomer!.name.toLowerCase() ||
                    b.name.toLowerCase().contains(_selectedCustomer!.name.toLowerCase()));
            if (aCustomer && !bCustomer) return -1;
            if (!aCustomer && bCustomer) return 1;
            return a.name.compareTo(b.name);
          });

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Gelişmiş Reçete Arama & Seçim'),
            content: SizedBox(
              width: 650,
              height: 520,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Reçete adı, müşteri adı, soğuk/yağ dayanımı ile ara...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (val) => setModalState(() => modalQuery = val),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Text('Shore: ${modalMinShore.toInt()} - ${modalMaxShore.toInt()}', style: const TextStyle(fontSize: 11)),
                            Expanded(
                              child: RangeSlider(
                                values: RangeValues(modalMinShore, modalMaxShore),
                                min: 40,
                                max: 100,
                                activeColor: AppColors.primaryBlue,
                                onChanged: (v) => setModalState(() {
                                  modalMinShore = v.start;
                                  modalMaxShore = v.end;
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Row(
                          children: [
                            Text('Yoğ: ${modalMinDensity.toStringAsFixed(1)} - ${modalMaxDensity.toStringAsFixed(1)}', style: const TextStyle(fontSize: 11)),
                            Expanded(
                              child: RangeSlider(
                                values: RangeValues(modalMinDensity, modalMaxDensity),
                                min: 1.0,
                                max: 2.0,
                                activeColor: AppColors.accentCyan,
                                onChanged: (v) => setModalState(() {
                                  modalMinDensity = v.start;
                                  modalMaxDensity = v.end;
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Expanded(
                    child: results.isEmpty
                        ? const Center(child: Text('Kriterlere uygun reçete bulunamadı.', style: TextStyle(color: AppColors.textMuted)))
                        : ListView.separated(
                            itemCount: results.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (ctx, i) {
                              final r = results[i];
                              final isCustomerRecipe = _selectedCustomer != null &&
                                  (r.customerName.toLowerCase() == _selectedCustomer!.name.toLowerCase() ||
                                      r.name.toLowerCase().contains(_selectedCustomer!.name.toLowerCase()));

                              return ListTile(
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(r.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                    ),
                                    if (isCustomerRecipe)
                                      Container(
                                        margin: const EdgeInsets.only(left: 6),
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.accentCyan.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: AppColors.accentCyan),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.star, size: 11, color: AppColors.accentCyan),
                                            SizedBox(width: 3),
                                            Text(
                                              'MÜŞTERİYE ÖZEL',
                                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                subtitle: Text(
                                  'Müşteri: ${r.customerName} • Shore: ${r.measuredShore} • Yoğunluk: ${r.measuredDensity} g/cm³ • ${r.properties}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                ),
                                trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.accentCyan),
                                onTap: () {
                                  setState(() {
                                    _selectedRecipe = r;
                                    _productDescCtrl.text = r.name;
                                    if (_recipeLastGrossProfit.containsKey(r.recipeId)) {
                                      _grossProfitCtrl.text = _recipeLastGrossProfit[r.recipeId]!
                                          .toStringAsFixed(3)
                                          .replaceAll(RegExp(r'0+$'), '')
                                          .replaceAll(RegExp(r'\.$'), '');
                                    } else {
                                      _grossProfitCtrl.clear();
                                    }
                                  });
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat')),
            ],
          );
        },
      ),
    );
  }

  // Banka ve Ödeme Şartı Şablonları Modalı (Şablon ekleme, düzenleme ve çoklu banka seçimi)
  void _showManageBankTemplatesModal(BuildContext context, DatabaseService db) {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final templates = db.proformaBankTemplates;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Proforma Banka & Ödeme Şartı Şablonları'),
            content: SizedBox(
              width: 620,
              height: 520,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PROFORMADA GÖSTERİLECEK BANKA HESAPLARI (ÇOKLU SEÇİM)',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                    ),
                    const SizedBox(height: 6),
                    ...templates.map((b) {
                      final isChecked = _selectedBankIds.contains(b.id);
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: isChecked ? AppColors.accentCyan : AppColors.border),
                        ),
                        child: CheckboxListTile(
                          value: isChecked,
                          title: Text('${b.bankName} (${b.currency})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          subtitle: Text(
                            'Hesap Adı: ${b.accountTitle}\nŞube: ${b.branch} • Hesap No: ${b.accountNumber}\nIBAN: ${b.iban}',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                          ),
                          secondary: IconButton(
                            icon: const Icon(Icons.edit, size: 16, color: AppColors.textMuted),
                            tooltip: 'Düzenle',
                            onPressed: () => _showEditBankTemplateDialog(context, db, b, () => setModalState(() {})),
                          ),
                          onChanged: (val) {
                            setModalState(() {
                              setState(() {
                                if (val == true) {
                                  _selectedBankIds.add(b.id);
                                } else {
                                  if (_selectedBankIds.length > 1) {
                                    _selectedBankIds.remove(b.id);
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('En az 1 banka seçili olmalıdır!')),
                                    );
                                  }
                                }
                              });
                            });
                          },
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('+ Yeni Banka Şablonu Ekle', style: TextStyle(fontSize: 12)),
                      onPressed: () => _showAddBankTemplateDialog(context, db, () => setModalState(() {})),
                    ),
                    const Divider(height: 24),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'HIZLI ÖDEME ŞEKLİ ŞABLONLARI',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.add, size: 14),
                          label: const Text('+ Yeni Şablon Ekle', style: TextStyle(fontSize: 11)),
                          onPressed: () => _showAddPaymentTemplateDialog(context, db, () => setModalState(() {})),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...db.proformaPaymentTemplates.map((p) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    _paymentTermsNoteCtrl.text = p.title;
                                    if (p.title.contains('30')) _paymentTermDaysCtrl.text = '30';
                                    if (p.title.contains('60')) _paymentTermDaysCtrl.text = '60';
                                    if (p.title.contains('90')) _paymentTermDaysCtrl.text = '90';
                                    if (p.title.contains('NAKİT')) _paymentTermDaysCtrl.text = '0';
                                  });
                                  Navigator.pop(ctx);
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.check_circle_outline, size: 14, color: AppColors.accentCyan),
                                        const SizedBox(width: 6),
                                        Text(p.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                      ],
                                    ),
                                    if (p.conditionsNote.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        p.conditionsNote.split('\n').first,
                                        style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit, size: 16, color: AppColors.textMuted),
                              tooltip: 'Şablonu Düzenle',
                              onPressed: () => _showEditPaymentTemplateDialog(context, db, p, () => setModalState(() {})),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.dangerRed),
                              tooltip: 'Şablonu Sil',
                              onPressed: () {
                                final list = List<ProformaPaymentConditionTemplate>.from(db.proformaPaymentTemplates)..removeWhere((x) => x.id == p.id);
                                db.saveProformaPaymentTemplates(list);
                                setModalState(() {});
                              },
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
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat')),
            ],
          );
        },
      ),
    );
  }

  // Yeni Banka Şablonu Ekleme Modalı
  void _showAddBankTemplateDialog(BuildContext context, DatabaseService db, VoidCallback onRefresh) {
    final titleCtrl = TextEditingController(text: 'EKMEN PLASTİK SAN.VE TİC.LTD.ŞTİ.');
    final bankCtrl = TextEditingController();
    final branchCtrl = TextEditingController();
    final accountCtrl = TextEditingController();
    final currencyCtrl = TextEditingController(text: 'TL');
    final ibanCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Yeni Banka Şablonu Ekle'),
        content: SizedBox(
          width: 450,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Hesap Adı')),
                const SizedBox(height: 8),
                TextField(controller: bankCtrl, decoration: const InputDecoration(labelText: 'Banka Adı (Örn: Kuveyt Türk)')),
                const SizedBox(height: 8),
                TextField(controller: branchCtrl, decoration: const InputDecoration(labelText: 'Şube Kodu / Şube')),
                const SizedBox(height: 8),
                TextField(controller: accountCtrl, decoration: const InputDecoration(labelText: 'Hesap No')),
                const SizedBox(height: 8),
                TextField(controller: currencyCtrl, decoration: const InputDecoration(labelText: 'Hesap Cinsi (TL, USD, EUR)')),
                const SizedBox(height: 8),
                TextField(controller: ibanCtrl, decoration: const InputDecoration(labelText: 'IBAN No')),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              if (bankCtrl.text.trim().isEmpty || ibanCtrl.text.trim().isEmpty) return;
              final newTemplate = ProformaBankTemplate(
                id: 'bank-${DateTime.now().millisecondsSinceEpoch}',
                accountTitle: titleCtrl.text.trim(),
                bankName: bankCtrl.text.trim(),
                branch: branchCtrl.text.trim(),
                accountNumber: accountCtrl.text.trim(),
                currency: currencyCtrl.text.trim().toUpperCase(),
                iban: ibanCtrl.text.trim(),
                isSelected: true,
              );
              final list = List<ProformaBankTemplate>.from(db.proformaBankTemplates)..add(newTemplate);
              db.saveProformaBankTemplates(list);
              _selectedBankIds.add(newTemplate.id);
              onRefresh();
              Navigator.pop(ctx);
            },
            child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Banka Şablonu Düzenleme Modalı
  void _showEditBankTemplateDialog(BuildContext context, DatabaseService db, ProformaBankTemplate b, VoidCallback onRefresh) {
    final titleCtrl = TextEditingController(text: b.accountTitle);
    final bankCtrl = TextEditingController(text: b.bankName);
    final branchCtrl = TextEditingController(text: b.branch);
    final accountCtrl = TextEditingController(text: b.accountNumber);
    final currencyCtrl = TextEditingController(text: b.currency);
    final ibanCtrl = TextEditingController(text: b.iban);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('${b.bankName} Düzenle'),
        content: SizedBox(
          width: 450,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Hesap Adı')),
                const SizedBox(height: 8),
                TextField(controller: bankCtrl, decoration: const InputDecoration(labelText: 'Banka Adı')),
                const SizedBox(height: 8),
                TextField(controller: branchCtrl, decoration: const InputDecoration(labelText: 'Şube Kodu / Şube')),
                const SizedBox(height: 8),
                TextField(controller: accountCtrl, decoration: const InputDecoration(labelText: 'Hesap No')),
                const SizedBox(height: 8),
                TextField(controller: currencyCtrl, decoration: const InputDecoration(labelText: 'Hesap Cinsi (TL, USD, EUR)')),
                const SizedBox(height: 8),
                TextField(controller: ibanCtrl, decoration: const InputDecoration(labelText: 'IBAN No')),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              final list = List<ProformaBankTemplate>.from(db.proformaBankTemplates)..removeWhere((x) => x.id == b.id);
              db.saveProformaBankTemplates(list);
              _selectedBankIds.remove(b.id);
              onRefresh();
              Navigator.pop(ctx);
            },
            child: const Text('Sil', style: TextStyle(color: AppColors.dangerRed)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              final updated = b.copyWith(
                accountTitle: titleCtrl.text.trim(),
                bankName: bankCtrl.text.trim(),
                branch: branchCtrl.text.trim(),
                accountNumber: accountCtrl.text.trim(),
                currency: currencyCtrl.text.trim().toUpperCase(),
                iban: ibanCtrl.text.trim(),
              );
              final list = db.proformaBankTemplates.map((x) => x.id == b.id ? updated : x).toList();
              db.saveProformaBankTemplates(list);
              onRefresh();
              Navigator.pop(ctx);
            },
            child: const Text('Güncelle', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Yeni Ödeme Şekli Şablonu Ekleme Modalı
  void _showAddPaymentTemplateDialog(BuildContext context, DatabaseService db, VoidCallback onRefresh) {
    final titleCtrl = TextEditingController();
    final noteCtrl = TextEditingController(
      text: 'TAHSİLAT GÜNÜNDEKİ T.C. MERKEZ BANKASI SAAT 12:00 DÖVİZ SATIŞ KURU BAZ ALINACAKTIR.\nPEŞİNAT ÖDEMESİNDEN SONRA SİPARİŞİNİZİN ÜRETİMİNE BAŞLANACAKTIR.',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Yeni Ödeme Şekli Şablonu Ekle'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ödeme Şekli Başlığı *',
                  hintText: 'Örn: 90 GÜN VADELİ ÇEK veya %50 PEŞİN / %50 VADELİ',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Proforma Şart & Açıklama Notu',
                  hintText: 'Proforma çıktısında yer alacak şart maddeleri...',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty) return;
              final newTemplate = ProformaPaymentConditionTemplate(
                id: 'pay-${DateTime.now().millisecondsSinceEpoch}',
                title: titleCtrl.text.trim(),
                conditionsNote: noteCtrl.text.trim(),
              );
              final list = List<ProformaPaymentConditionTemplate>.from(db.proformaPaymentTemplates)..add(newTemplate);
              db.saveProformaPaymentTemplates(list);
              onRefresh();
              Navigator.pop(ctx);
            },
            child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Ödeme Şekli Şablonu Düzenleme Modalı
  void _showEditPaymentTemplateDialog(BuildContext context, DatabaseService db, ProformaPaymentConditionTemplate p, VoidCallback onRefresh) {
    final titleCtrl = TextEditingController(text: p.title);
    final noteCtrl = TextEditingController(text: p.conditionsNote);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('${p.title} Düzenle'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Ödeme Şekli Başlığı *'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Proforma Şart & Açıklama Notu'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              final list = List<ProformaPaymentConditionTemplate>.from(db.proformaPaymentTemplates)..removeWhere((x) => x.id == p.id);
              db.saveProformaPaymentTemplates(list);
              onRefresh();
              Navigator.pop(ctx);
            },
            child: const Text('Sil', style: TextStyle(color: AppColors.dangerRed)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty) return;
              final updated = p.copyWith(
                title: titleCtrl.text.trim(),
                conditionsNote: noteCtrl.text.trim(),
              );
              final list = db.proformaPaymentTemplates.map((x) => x.id == p.id ? updated : x).toList();
              db.saveProformaPaymentTemplates(list);
              onRefresh();
              Navigator.pop(ctx);
            },
            child: const Text('Güncelle', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Teslimat Şekli Şablonları Yönetim Modalı (Eklenebilir, Düzenlenebilir, Silinebilir, Seçilebilir)
  void _showManageDeliveryTemplatesModal(BuildContext context, DatabaseService db) {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final templates = db.proformaDeliveryTemplates;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Teslimat Şekli Şablonları'),
                TextButton.icon(
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Yeni Ekle', style: TextStyle(fontSize: 12)),
                  onPressed: () => _showAddDeliveryTemplateDialog(context, db, () => setModalState(() {})),
                ),
              ],
            ),
            content: SizedBox(
              width: 520,
              height: 420,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Listeden bir teslimat şekline tıklayarak hızlıca seçebilir, düzenleyebilir veya yeni teslimat şartı ekleyebilirsiniz.',
                    style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: templates.isEmpty
                        ? const Center(child: Text('Kayıtlı teslimat şablonu bulunamadı.', style: TextStyle(color: AppColors.textMuted)))
                        : ListView.separated(
                            itemCount: templates.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (c, idx) {
                              final t = templates[idx];
                              final isSelected = _deliveryTypeCtrl.text.trim().toLowerCase() == t.title.trim().toLowerCase();

                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                leading: Icon(
                                  isSelected ? Icons.check_circle : Icons.local_shipping_outlined,
                                  color: isSelected ? AppColors.accentCyan : AppColors.textMuted,
                                  size: 20,
                                ),
                                title: Text(
                                  t.title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: isSelected ? AppColors.accentCyan : AppColors.textPrimary,
                                  ),
                                ),
                                onTap: () {
                                  setState(() {
                                    _deliveryTypeCtrl.text = t.title;
                                  });
                                  Navigator.pop(ctx);
                                },
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit, size: 16, color: AppColors.textMuted),
                                      tooltip: 'Şablonu Düzenle',
                                      onPressed: () => _showEditDeliveryTemplateDialog(context, db, t, () => setModalState(() {})),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.dangerRed),
                                      tooltip: 'Şablonu Sil',
                                      onPressed: () {
                                        final list = List<ProformaDeliveryTypeTemplate>.from(db.proformaDeliveryTemplates)..removeWhere((x) => x.id == t.id);
                                        db.saveProformaDeliveryTemplates(list);
                                        setModalState(() {});
                                      },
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
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat')),
            ],
          );
        },
      ),
    );
  }

  // Yeni Teslimat Şekli Ekleme Modalı
  void _showAddDeliveryTemplateDialog(BuildContext context, DatabaseService db, VoidCallback onRefresh) {
    final ctrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Yeni Teslimat Şekli Ekle'),
        content: SizedBox(
          width: 440,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Teslimat Şekli (Örn: FOB İstanbul, CPT, EXW vb.) *',
              hintText: 'Şablon adını giriniz',
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              final text = ctrl.text.trim();
              if (text.isEmpty) return;
              final list = List<ProformaDeliveryTypeTemplate>.from(db.proformaDeliveryTemplates);
              list.add(ProformaDeliveryTypeTemplate(
                id: 'del-${DateTime.now().millisecondsSinceEpoch}',
                title: text,
              ));
              db.saveProformaDeliveryTemplates(list);
              setState(() {
                _deliveryTypeCtrl.text = text;
              });
              onRefresh();
              Navigator.pop(ctx);
            },
            child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Teslimat Şekli Düzenleme Modalı
  void _showEditDeliveryTemplateDialog(BuildContext context, DatabaseService db, ProformaDeliveryTypeTemplate template, VoidCallback onRefresh) {
    final ctrl = TextEditingController(text: template.title);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('${template.title} Düzenle'),
        content: SizedBox(
          width: 440,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Teslimat Şekli *',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              final list = List<ProformaDeliveryTypeTemplate>.from(db.proformaDeliveryTemplates)..removeWhere((x) => x.id == template.id);
              db.saveProformaDeliveryTemplates(list);
              onRefresh();
              Navigator.pop(ctx);
            },
            child: const Text('Sil', style: TextStyle(color: AppColors.dangerRed)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              final text = ctrl.text.trim();
              if (text.isEmpty) return;
              final list = List<ProformaDeliveryTypeTemplate>.from(db.proformaDeliveryTemplates);
              final idx = list.indexWhere((x) => x.id == template.id);
              if (idx != -1) {
                list[idx] = template.copyWith(title: text);
                db.saveProformaDeliveryTemplates(list);
                if (_deliveryTypeCtrl.text.trim() == template.title.trim()) {
                  setState(() {
                    _deliveryTypeCtrl.text = text;
                  });
                }
                onRefresh();
              }
              Navigator.pop(ctx);
            },
            child: const Text('Güncelle', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Bu Teklife Özel Hammadde Fiyatlarını Düzenleme Modalı
  void _showCustomMaterialPriceModal(BuildContext context, DatabaseService db, RecipeModel recipe) {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text('${recipe.name} - Teklife Özel Hammadde Fiyatları'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: recipe.items.map((it) {
                    final mat = db.rawMaterials.where((m) => m.materialId == it.materialId).firstOrNull;
                    final currentPrice = _customMaterialPrices[it.materialId] ?? mat?.currentMarketPrice ?? 1.0;
                    final priceCtrl = TextEditingController(text: currentPrice.toStringAsFixed(3));

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(it.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text('${it.amountKg} kg • Piyasa: ${Formatters.formatNumber3(mat?.currentMarketPrice ?? 1.0)} ${mat?.currency ?? "USD"}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                              ],
                            ),
                          ),
                          Expanded(
                            child: TextFormField(
                              controller: priceCtrl,
                              decoration: InputDecoration(
                                labelText: 'Teklif Fiyatı (${mat?.currency ?? "USD"})',
                                isDense: true,
                              ),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (val) {
                                final p = double.tryParse(val);
                                if (p != null) {
                                  _customMaterialPrices[it.materialId] = p;
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() => _customMaterialPrices.clear());
                  Navigator.pop(ctx);
                },
                child: const Text('Varsayılana Dön'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
                onPressed: () {
                  setState(() {});
                  Navigator.pop(ctx);
                },
                child: const Text('Fiyatları Uygula', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }
}
