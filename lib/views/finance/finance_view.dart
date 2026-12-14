import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../models/finance_account_model.dart';
import '../../models/cheque_model.dart';
import '../../models/expense_model.dart';
import '../../models/finance_transaction_model.dart';
import '../../services/database_service.dart';
import '../../services/pdf_service.dart';

class FinanceView extends StatefulWidget {
  final Function(int)? onNavigate;

  const FinanceView({super.key, this.onNavigate});

  @override
  State<FinanceView> createState() => _FinanceViewState();
}

class _FinanceViewState extends State<FinanceView> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Çek filtreleri
  String _chequeStatusFilter = 'ALL'; // 'ALL', 'PORTFOLIO', 'ENDORSED', 'COLLECTED', 'PAID'
  String _chequeTypeFilter = 'ALL'; // 'ALL', 'CUSTOMER', 'OWN'
  String _chequeSearch = '';

  // Gider filtreleri
  String _expenseCategoryFilter = 'ALL';
  String _expenseStatusFilter = 'ALL'; // 'ALL', 'UNPAID', 'PAID'
  String _expenseSearch = '';
  int _expenseMonthFilter = 0; // 0 = Tüm Aylar
  int _expenseYearFilter = 0; // 0 = Tüm Yıllar

  // Ay sonu analiz filtreleri
  int _analysisYear = DateTime.now().year;
  int _analysisMonth = DateTime.now().month;
  bool _analysisViewUsd = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;
    final isMobile = MediaQuery.of(context).size.width < 900;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        return Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Üst Başlık & Hızlı İstatistik Barı
              _buildHeader(context, db, isMobile),
              const SizedBox(height: 16),

              // Tab Bar
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: TabBar(
                  controller: _tabController,
                  isScrollable: isMobile,
                  tabAlignment: isMobile ? TabAlignment.start : TabAlignment.fill,
                  indicatorColor: AppColors.primaryBlue,
                  labelColor: AppColors.primaryBlue,
                  unselectedLabelColor: AppColors.textSecondary,
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  tabs: const [
                    Tab(icon: Icon(Icons.account_balance_wallet_outlined, size: 18), text: 'Kasa & Bankalar'),
                    Tab(icon: Icon(Icons.confirmation_number_outlined, size: 18), text: 'Çek Portföyü & Ciro'),
                    Tab(icon: Icon(Icons.receipt_long_outlined, size: 18), text: 'Giderler & Masraflar'),
                    Tab(icon: Icon(Icons.calculate_outlined, size: 18), text: 'Ay Sonu Gider / Tonaj Analizi'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Tab İçerikleri
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildAccountsTab(context, db, isMobile),
                    _buildChequesTab(context, db, isMobile),
                    _buildExpensesTab(context, db, isMobile),
                    _buildOverheadAnalysisTab(context, db, isMobile),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // --- ÜST BAŞLIK & LİKİDİTE ÖZET KARTLARI ---
  // ==========================================
  Widget _buildHeader(BuildContext context, DatabaseService db, bool isMobile) {
    // Toplam Kasa & Banka TL ve USD bakiyeleri
    double totalTl = 0;
    double totalUsd = 0;
    for (final acc in db.financeAccounts) {
      if (acc.currency == 'TRY') {
        totalTl += acc.balance;
      } else if (acc.currency == 'USD') {
        totalUsd += acc.balance;
      } else if (acc.currency == 'EUR') {
        totalTl += acc.balance * db.eurTrySell;
      }
    }

    // Portföydeki Çekler
    final portfolioCheques = db.cheques.where((c) => c.status == 'PORTFOLIO' && c.type == 'CUSTOMER');
    double portfolioChequeTl = 0;
    double portfolioChequeUsd = 0;
    for (final ch in portfolioCheques) {
      if (ch.currency == 'TRY') {
        portfolioChequeTl += ch.amount;
      } else if (ch.currency == 'USD') {
        portfolioChequeUsd += ch.amount;
      }
    }

    // Ödenmemiş Giderler (Borçlar)
    final unpaidExpenses = db.expenses.where((e) => e.status == 'UNPAID');
    double unpaidExpTl = 0;
    double unpaidExpUsd = 0;
    for (final ex in unpaidExpenses) {
      unpaidExpTl += ex.amountTry;
      unpaidExpUsd += ex.amountUsd;
    }

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'FİNANS & MUHASEBE',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20, color: AppColors.accentCyan),
                onPressed: () => db.fetchLiveCurrencies(),
                tooltip: 'Kurları Yenile',
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildSummaryChip('Likidite Nakit (TL)', '${Formatters.formatNumber(totalTl)} ₺', AppColors.accentCyan),
                const SizedBox(width: 8),
                _buildSummaryChip('Likidite Nakit (USD)', '\$${Formatters.formatNumber(totalUsd)}', AppColors.successGreen),
                const SizedBox(width: 8),
                _buildSummaryChip('Portföy Çek', '${Formatters.formatNumber(portfolioChequeTl)} ₺ / \$${Formatters.formatNumber(portfolioChequeUsd)}', AppColors.warningOrange),
                const SizedBox(width: 8),
                _buildSummaryChip('Ödenecek Borç', '${Formatters.formatNumber(unpaidExpTl)} ₺', AppColors.dangerRed),
              ],
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'FİNANS VE MUHASEBE YÖNETİMİ',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              'Kasa, Banka, Çek Ciro Takibi, Fabrika Giderleri ve Ay Sonu Maliyet Analizi (Canlı Kur: 1 \$ = ${db.usdTrySell.toStringAsFixed(2)} ₺)',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ),
        const Spacer(),
        _buildStatCard('Nakit Kasa/Banka (TL)', '${Formatters.formatNumber(totalTl)} ₺', AppColors.accentCyan, Icons.wallet),
        const SizedBox(width: 12),
        _buildStatCard('Nakit Kasa/Banka (USD)', '\$${Formatters.formatNumber(totalUsd)}', AppColors.successGreen, Icons.attach_money),
        const SizedBox(width: 12),
        _buildStatCard('Müşteri Çek Portföyü', '${portfolioCheques.length} Adet (${Formatters.formatNumber(portfolioChequeTl)} ₺)', AppColors.warningOrange, Icons.receipt),
        const SizedBox(width: 12),
        _buildStatCard('Ödenmemiş Gider Borcu', '${Formatters.formatNumber(unpaidExpTl)} ₺ (\$${Formatters.formatNumber(unpaidExpUsd)})', AppColors.dangerRed, Icons.trending_down),
      ],
    );
  }

  Widget _buildSummaryChip(String title, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
          Text(val, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, Color color, IconData icon) {
    return DarkCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
              Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // --- TAB 1: KASA & BANKALAR ---
  // ==========================================
  Widget _buildAccountsTab(BuildContext context, DatabaseService db, bool isMobile) {
    final accounts = db.financeAccounts;
    final transactions = db.financeTransactions;

    return Column(
      children: [
        // Aksiyon Butonları
        if (isMobile)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'KASA VE BANKA HESAPLARI (${accounts.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      text: 'Virman',
                      icon: Icons.swap_horiz,
                      variant: ButtonVariant.secondary,
                      height: 36,
                      fontSize: 12,
                      onPressed: () => _showTransferDialog(context, db),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppButton(
                      text: '+ Yeni Hesap',
                      icon: Icons.add,
                      variant: ButtonVariant.primary,
                      height: 36,
                      fontSize: 12,
                      onPressed: () => _showAddAccountDialog(context, db),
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
              Text(
                'KASA VE BANKA HESAPLARI (${accounts.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary),
              ),
              Row(
                children: [
                  AppButton(
                    text: 'Virman / Transfer',
                    icon: Icons.swap_horiz,
                    variant: ButtonVariant.secondary,
                    height: 36,
                    fontSize: 12,
                    onPressed: () => _showTransferDialog(context, db),
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    text: '+ Yeni Hesap/Kasa',
                    icon: Icons.add,
                    variant: ButtonVariant.primary,
                    height: 36,
                    fontSize: 12,
                    onPressed: () => _showAddAccountDialog(context, db),
                  ),
                ],
              ),
            ],
          ),
        const SizedBox(height: 12),

        // Hesap Kartları Listesi
        SizedBox(
          height: isMobile ? 120 : 130,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: accounts.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, idx) {
              final acc = accounts[idx];
              final isCash = acc.type == 'CASH';
              final color = isCash ? AppColors.accentCyan : AppColors.primaryBlue;

              return InkWell(
                onTap: () => _showAccountDetailDialog(context, db, acc),
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: isMobile ? 220 : 260,
                  child: DarkCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(isCash ? Icons.payments_outlined : Icons.account_balance_outlined, color: color, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                acc.name,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert, size: 16, color: AppColors.textMuted),
                              padding: EdgeInsets.zero,
                              onSelected: (val) {
                                if (val == 'DETAIL') {
                                  _showAccountDetailDialog(context, db, acc);
                                } else if (val == 'DELETE') {
                                  db.deleteFinanceAccount(acc.id);
                                }
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(value: 'DETAIL', child: Text('Hesap Hareketleri & PDF', style: TextStyle(color: AppColors.primaryBlue))),
                                const PopupMenuItem(value: 'DELETE', child: Text('Hesabı Sil', style: TextStyle(color: AppColors.dangerRed))),
                              ],
                            ),
                          ],
                        ),
                        if (acc.iban != null && acc.iban!.isNotEmpty)
                          Text(acc.iban!, style: const TextStyle(fontSize: 10, color: AppColors.textMuted), overflow: TextOverflow.ellipsis),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${acc.currency == 'TRY' ? '₺' : (acc.currency == 'USD' ? '\$' : '€')} ${Formatters.formatNumber(acc.balance)}',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                              child: Text(acc.type, style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: color)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),

        // Son Finans Hareketleri Tablosu
        Expanded(
          child: DarkCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SON KASA / BANKA HAREKETLERİ',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: transactions.isEmpty
                      ? const Center(child: Text('Henüz finans hareketi bulunmuyor.', style: TextStyle(color: AppColors.textMuted)))
                      : ListView.separated(
                          itemCount: transactions.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, idx) {
                            final tx = transactions[idx];
                            final isIncome = tx.type == 'INCOME';
                            final isTransfer = tx.type == 'TRANSFER';
                            final color = isTransfer ? AppColors.accentCyan : (isIncome ? AppColors.successGreen : AppColors.dangerRed);

                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                radius: 16,
                                backgroundColor: color.withOpacity(0.15),
                                child: Icon(
                                  isTransfer ? Icons.swap_horiz : (isIncome ? Icons.arrow_downward : Icons.arrow_upward),
                                  color: color,
                                  size: 16,
                                ),
                              ),
                              title: Text(
                                tx.description,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                              ),
                              subtitle: Text(
                                '${Formatters.formatDate(tx.date)} | Hesap: ${tx.accountName}',
                                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${isIncome ? '+' : (isTransfer ? '' : '-')} ${Formatters.formatNumber(tx.amount)} ${tx.currency}',
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                    tooltip: 'Hareketi Sil',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                    onPressed: () => _confirmDeleteFinanceTransaction(context, db, tx),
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
    );
  }

  // ==========================================
  // --- TAB 2: ÇEK PORTFÖYÜ & CİRO TAKİBİ ---
  // ==========================================
  Widget _buildChequesTab(BuildContext context, DatabaseService db, bool isMobile) {
    final filtered = db.cheques.where((c) {
      final matchesSearch = c.chequeNumber.toLowerCase().contains(_chequeSearch.toLowerCase()) ||
          c.bankName.toLowerCase().contains(_chequeSearch.toLowerCase()) ||
          (c.drawerName ?? '').toLowerCase().contains(_chequeSearch.toLowerCase()) ||
          c.fromCustomerName.toLowerCase().contains(_chequeSearch.toLowerCase()) ||
          (c.endorsedToCustomerName ?? '').toLowerCase().contains(_chequeSearch.toLowerCase());

      final matchesStatus = _chequeStatusFilter == 'ALL' || c.status == _chequeStatusFilter;
      final matchesType = _chequeTypeFilter == 'ALL' || c.type == _chequeTypeFilter;

      return matchesSearch && matchesStatus && matchesType;
    }).toList();

    return Column(
      children: [
        // Filtreler & Aksiyon
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: isMobile ? double.infinity : 180,
              child: TextField(
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  hintText: 'Çek no, keşideci, banka...',
                  prefixIcon: const Icon(Icons.search, size: 16),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onChanged: (v) => setState(() => _chequeSearch = v),
              ),
            ),
            DropdownButton<String>(
              value: _chequeStatusFilter,
              dropdownColor: AppColors.surface,
              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('Tüm Durumlar')),
                DropdownMenuItem(value: 'PORTFOLIO', child: Text('Portföyde')),
                DropdownMenuItem(value: 'ENDORSED', child: Text('Cirolandı')),
                DropdownMenuItem(value: 'COLLECTED', child: Text('Tahsil Edildi')),
                DropdownMenuItem(value: 'PAID', child: Text('Ödendi')),
              ],
              onChanged: (v) => setState(() => _chequeStatusFilter = v!),
            ),
            DropdownButton<String>(
              value: _chequeTypeFilter,
              dropdownColor: AppColors.surface,
              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('Tüm Çekler')),
                DropdownMenuItem(value: 'CUSTOMER', child: Text('Müşteri Çekleri')),
                DropdownMenuItem(value: 'OWN', child: Text('Kendi Çeklerimiz')),
              ],
              onChanged: (v) => setState(() => _chequeTypeFilter = v!),
            ),
            const SizedBox(width: 8),
            AppButton(
              text: 'Çekler PDF',
              icon: Icons.picture_as_pdf,
              variant: ButtonVariant.secondary,
              height: 36,
              fontSize: 12,
              onPressed: () {
                PdfService.showPdfPreview(
                  'Cek_Portfoyu_ve_Ciro_Raporu.pdf',
                  () => PdfService.generateChequePortfolioPdf(
                    cheques: filtered,
                    filterTitle: 'Çek Portföyü ve Ciro Raporu (${filtered.length} Adet)',
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
            AppButton(
              text: '+ Çek Girişi',
              icon: Icons.add,
              variant: ButtonVariant.primary,
              height: 36,
              fontSize: 12,
              onPressed: () => _showAddChequeDialog(context, db),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Çekler Tablosu
        Expanded(
          child: DarkCard(
            padding: EdgeInsets.all(isMobile ? 8 : 12),
            child: filtered.isEmpty
                ? const Center(child: Text('Kriterlere uygun çek bulunamadı.', style: TextStyle(color: AppColors.textMuted)))
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final ch = filtered[idx];
                      final isDueSoon = ch.dueDate.difference(DateTime.now()).inDays <= 7 && ch.status == 'PORTFOLIO';

                      Color statusColor = AppColors.textMuted;
                      String statusText = ch.status;
                      if (ch.status == 'PORTFOLIO') {
                        statusColor = AppColors.warningOrange;
                        statusText = 'Portföyde';
                      } else if (ch.status == 'ENDORSED') {
                        statusColor = AppColors.accentCyan;
                        statusText = 'Cirolandı';
                      } else if (ch.status == 'COLLECTED') {
                        statusColor = AppColors.successGreen;
                        statusText = 'Tahsil Edildi';
                      } else if (ch.status == 'PAID') {
                        statusColor = AppColors.primaryBlue;
                        statusText = 'Ödendi';
                      }

                      // Mobil Cihazlar İçin Özel Kart Görünümü (Taşma ve Sıkışma Olmaz)
                      if (isMobile) {
                        return Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: statusColor.withOpacity(0.35)),
                          ),
                          child: InkWell(
                            onTap: () => _showChequeDetailDialog(context, db, ch),
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.confirmation_number_outlined, color: statusColor, size: 16),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          '${ch.bankName} - No: ${ch.chequeNumber}',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                                        child: Text(statusText, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor)),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Vade: ${Formatters.formatDate(ch.dueDate)} | Keşideci: ${ch.drawerName ?? ch.fromCustomerName}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                                  Text(
                                    'Alınan: ${ch.fromCustomerName.isNotEmpty ? ch.fromCustomerName : "Bizim Çek"}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                                  if (ch.status == 'ENDORSED' && ch.endorsedToCustomerName != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      '👉 Cirolanan: ${ch.endorsedToCustomerName} (${Formatters.formatDate(ch.endorsedDate ?? DateTime.now())})',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                    ),
                                  ],
                                  if (isDueSoon) ...[
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: AppColors.dangerRed.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                                      child: const Text('⚠️ Vadesi Yaklaştı (7 gün içinde)!', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.dangerRed)),
                                    ),
                                  ],
                                  const Divider(height: 16),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${Formatters.formatNumber(ch.amount)} ${ch.currency}',
                                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.picture_as_pdf, color: AppColors.accentCyan, size: 20),
                                            tooltip: 'PDF',
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                            onPressed: () {
                                              PdfService.showPdfPreview(
                                                'Cek_${ch.chequeNumber}.pdf',
                                                () => PdfService.generateChequePortfolioPdf(
                                                  cheques: [ch],
                                                  filterTitle: 'Çek Detayı ve Ciro Bilgisi: ${ch.chequeNumber}',
                                                ),
                                              );
                                            },
                                          ),
                                          if (ch.status == 'PORTFOLIO') ...[
                                            IconButton(
                                              icon: const Icon(Icons.forward, color: AppColors.accentCyan, size: 20),
                                              tooltip: 'Cirola',
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                              onPressed: () => _showEndorseDialog(context, db, ch),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.download_done, color: AppColors.successGreen, size: 20),
                                              tooltip: 'Tahsil Et',
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                              onPressed: () => _showCollectChequeDialog(context, db, ch),
                                            ),
                                          ],
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, color: AppColors.dangerRed, size: 20),
                                            tooltip: 'Sil',
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                            onPressed: () => db.deleteCheque(ch.id),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      return ListTile(
                        onTap: () => _showChequeDetailDialog(context, db, ch),
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: statusColor.withOpacity(0.15),
                          child: Icon(Icons.confirmation_number_outlined, color: statusColor, size: 16),
                        ),
                        title: Row(
                          children: [
                            Text(
                              '${ch.bankName} - No: ${ch.chequeNumber}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                              child: Text(statusText, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor)),
                            ),
                            if (ch.isMissingInfo) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.warningOrange.withOpacity(0.18),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: AppColors.warningOrange.withOpacity(0.4)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.warning_amber_rounded, size: 11, color: AppColors.warningOrange),
                                    SizedBox(width: 3),
                                    Text('Eksik Bilgi', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.warningOrange)),
                                  ],
                                ),
                              ),
                            ],
                            if (isDueSoon) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: AppColors.dangerRed.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                                child: const Text('Vadesi Yaklaştı!', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.dangerRed)),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              'Vade: ${Formatters.formatDate(ch.dueDate)} | Keşideci: ${ch.drawerName ?? ch.fromCustomerName} | Alınan: ${ch.fromCustomerName.isNotEmpty ? ch.fromCustomerName : "Bizim Çek"}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                            ),
                            if (ch.status == 'ENDORSED' && ch.endorsedToCustomerName != null)
                              Text(
                                '👉 Cirolanan: ${ch.endorsedToCustomerName} (${Formatters.formatDate(ch.endorsedDate ?? DateTime.now())}) - ${ch.endorsedDescription ?? ""}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${Formatters.formatNumber(ch.amount)} ${ch.currency}',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(Icons.picture_as_pdf, color: AppColors.accentCyan, size: 18),
                              tooltip: 'Çek Detayını PDF Yazdır',
                              onPressed: () {
                                PdfService.showPdfPreview(
                                  'Cek_${ch.chequeNumber}.pdf',
                                  () => PdfService.generateChequePortfolioPdf(
                                    cheques: [ch],
                                    filterTitle: 'Çek Detayı ve Ciro Bilgisi: ${ch.chequeNumber}',
                                  ),
                                );
                              },
                            ),
                            if (ch.status == 'PORTFOLIO') ...[
                              IconButton(
                                icon: const Icon(Icons.forward, color: AppColors.accentCyan, size: 20),
                                tooltip: 'Tedarikçiye / Masrafa Cirola',
                                onPressed: () => _showEndorseDialog(context, db, ch),
                              ),
                              IconButton(
                                icon: const Icon(Icons.download_done, color: AppColors.successGreen, size: 20),
                                tooltip: 'Bankaya / Kasaya Tahsil Et',
                                onPressed: () => _showCollectChequeDialog(context, db, ch),
                              ),
                            ],
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppColors.dangerRed, size: 18),
                              tooltip: 'Çeki Sil',
                              onPressed: () => db.deleteCheque(ch.id),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // --- TAB 3: GİDERLER & MASRAFLAR ---
  // ==========================================
  Widget _buildExpensesTab(BuildContext context, DatabaseService db, bool isMobile) {
    final filtered = db.expenses.where((e) {
      final matchesSearch = e.title.toLowerCase().contains(_expenseSearch.toLowerCase()) ||
          e.documentNo.toLowerCase().contains(_expenseSearch.toLowerCase()) ||
          (e.supplierName ?? '').toLowerCase().contains(_expenseSearch.toLowerCase());
      final matchesCategory = _expenseCategoryFilter == 'ALL' || e.category == _expenseCategoryFilter;
      final matchesStatus = _expenseStatusFilter == 'ALL' || e.status == _expenseStatusFilter;
      final matchesMonth = _expenseMonthFilter == 0 || e.date.month == _expenseMonthFilter;
      final matchesYear = _expenseYearFilter == 0 || e.date.year == _expenseYearFilter;
      return matchesSearch && matchesCategory && matchesStatus && matchesMonth && matchesYear;
    }).toList();

    return Column(
      children: [
        // Filtreler & Aksiyon
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: isMobile ? double.infinity : 170,
              child: TextField(
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  hintText: 'Fatura no, başlık...',
                  prefixIcon: const Icon(Icons.search, size: 16),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onChanged: (v) => setState(() => _expenseSearch = v),
              ),
            ),
            DropdownButton<int>(
              value: _expenseMonthFilter,
              dropdownColor: AppColors.surface,
              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
              items: [
                const DropdownMenuItem(value: 0, child: Text('Tüm Aylar')),
                ...List.generate(12, (i) => i + 1).map((m) {
                  final names = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
                  return DropdownMenuItem(value: m, child: Text(names[m - 1]));
                }),
              ],
              onChanged: (v) => setState(() => _expenseMonthFilter = v!),
            ),
            DropdownButton<int>(
              value: _expenseYearFilter,
              dropdownColor: AppColors.surface,
              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
              items: const [
                DropdownMenuItem(value: 0, child: Text('Tüm Yıllar')),
                DropdownMenuItem(value: 2025, child: Text('2025')),
                DropdownMenuItem(value: 2026, child: Text('2026')),
                DropdownMenuItem(value: 2027, child: Text('2027')),
              ],
              onChanged: (v) => setState(() => _expenseYearFilter = v!),
            ),
            DropdownButton<String>(
              value: _expenseCategoryFilter,
              dropdownColor: AppColors.surface,
              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('Tüm Kategoriler')),
                DropdownMenuItem(value: 'ENERGY', child: Text('Elektrik / Enerji / Su')),
                DropdownMenuItem(value: 'SALARY', child: Text('Maaş & Personel')),
                DropdownMenuItem(value: 'MAINTENANCE', child: Text('Bakım & Makine Ekipman')),
                DropdownMenuItem(value: 'LOGISTICS', child: Text('Lojistik & Nakliye')),
                DropdownMenuItem(value: 'GENERAL', child: Text('Genel İdare & Kira')),
                DropdownMenuItem(value: 'TAX', child: Text('Vergi & SGK')),
              ],
              onChanged: (v) => setState(() => _expenseCategoryFilter = v!),
            ),
            DropdownButton<String>(
              value: _expenseStatusFilter,
              dropdownColor: AppColors.surface,
              style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('Tüm Durumlar')),
                DropdownMenuItem(value: 'UNPAID', child: Text('Ödenmedi (Borç)')),
                DropdownMenuItem(value: 'PAID', child: Text('Ödendi')),
              ],
              onChanged: (v) => setState(() => _expenseStatusFilter = v!),
            ),
            const SizedBox(width: 8),
            AppButton(
              text: 'Giderler PDF',
              icon: Icons.picture_as_pdf,
              variant: ButtonVariant.secondary,
              height: 36,
              fontSize: 12,
              onPressed: () {
                final monthName = _expenseMonthFilter > 0
                    ? ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'][_expenseMonthFilter - 1]
                    : 'Tüm Dönem';
                final yearText = _expenseYearFilter > 0 ? _expenseYearFilter.toString() : '';
                final title = 'Fabrika Gider & Masraf Raporu ($monthName $yearText - ${filtered.length} Kayıt)';
                PdfService.showPdfPreview(
                  'Giderler_Masraflar_Raporu.pdf',
                  () => PdfService.generateExpensesReportPdf(expenses: filtered, filterTitle: title),
                );
              },
            ),
            const SizedBox(width: 8),
            AppButton(
              text: '+ Yeni Gider',
              icon: Icons.add,
              variant: ButtonVariant.primary,
              height: 36,
              fontSize: 12,
              onPressed: () => _showAddExpenseDialog(context, db),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Giderler Listesi
        Expanded(
          child: DarkCard(
            padding: EdgeInsets.all(isMobile ? 8 : 12),
            child: filtered.isEmpty
                ? const Center(child: Text('Kayıtlı masraf / gider faturası bulunamadı.', style: TextStyle(color: AppColors.textMuted)))
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final exp = filtered[idx];
                      final isPaid = exp.status == 'PAID';
                      final color = isPaid ? AppColors.successGreen : AppColors.dangerRed;

                      // Mobil Cihazlar İçin Özel Kart Görünümü (Taşma ve Sıkışma Olmaz)
                      if (isMobile) {
                        return Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: color.withOpacity(0.35)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundColor: color.withOpacity(0.15),
                                      child: Icon(isPaid ? Icons.check_circle_outline : Icons.pending_actions, color: color, size: 14),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        exp.title,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                                      child: Text(isPaid ? 'ÖDENDİ' : 'ÖDENMEDİ', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(color: AppColors.surfaceElevated, borderRadius: BorderRadius.circular(4)),
                                      child: Text(exp.category, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                    ),
                                    Text(
                                      '${Formatters.formatDate(exp.date)} | Belge: ${exp.documentNo}',
                                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                                if (exp.supplierName != null && exp.supplierName!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tedarikçi: ${exp.supplierName}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                                ],
                                const Divider(height: 16),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${Formatters.formatNumber(exp.amountOriginal)} ${exp.currency}',
                                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                        ),
                                        Text(
                                          '(\$${Formatters.formatNumber(exp.amountUsd)})',
                                          style: const TextStyle(fontSize: 11, color: AppColors.successGreen),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (!isPaid) ...[
                                          IconButton(
                                            icon: const Icon(Icons.payment, color: AppColors.accentCyan, size: 20),
                                            tooltip: 'Kasadan / Bankadan Öde',
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                            onPressed: () => _showPayExpenseDialog(context, db, exp),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.confirmation_number_outlined, color: AppColors.warningOrange, size: 20),
                                            tooltip: 'Çekle Öde',
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                            onPressed: () => _showPayExpenseWithChequeDialog(context, db, exp),
                                          ),
                                        ],
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, color: AppColors.dangerRed, size: 20),
                                          tooltip: 'Sil',
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                          onPressed: () => db.deleteExpense(exp.id),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: color.withOpacity(0.15),
                          child: Icon(isPaid ? Icons.check_circle_outline : Icons.pending_actions, color: color, size: 16),
                        ),
                        title: Row(
                          children: [
                            Text(
                              exp.title,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                              child: Text(isPaid ? 'ÖDENDİ' : 'BORÇTA (ÖDENMEDİ)', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: AppColors.surfaceElevated, borderRadius: BorderRadius.circular(4)),
                              child: Text(exp.category, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          'Tarih: ${Formatters.formatDate(exp.date)} | Belge No: ${exp.documentNo} | Tedarikçi: ${exp.supplierName ?? "-"} | Kur: ${exp.exchangeRate.toStringAsFixed(2)} ₺/\$',
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${Formatters.formatNumber(exp.amountOriginal)} ${exp.currency}',
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                ),
                                Text(
                                  '(\$${Formatters.formatNumber(exp.amountUsd)})',
                                  style: const TextStyle(fontSize: 11, color: AppColors.successGreen),
                                ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            if (!isPaid) ...[
                              IconButton(
                                icon: const Icon(Icons.payment, color: AppColors.accentCyan, size: 20),
                                tooltip: 'Kasadan / Bankadan Öde',
                                onPressed: () => _showPayExpenseDialog(context, db, exp),
                              ),
                              IconButton(
                                icon: const Icon(Icons.confirmation_number_outlined, color: AppColors.warningOrange, size: 20),
                                tooltip: 'Çek Cirolayarak Öde',
                                onPressed: () => _showPayExpenseWithChequeDialog(context, db, exp),
                              ),
                            ],
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppColors.dangerRed, size: 18),
                              tooltip: 'Gideri Sil',
                              onPressed: () => db.deleteExpense(exp.id),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // --- TAB 4: AY SONU GİDER / TONAJ ANALİZİ ---
  // ==========================================
  Widget _buildOverheadAnalysisTab(BuildContext context, DatabaseService db, bool isMobile) {
    // Seçilen aydaki giderleri topla
    final monthExpenses = db.expenses.where((e) {
      return e.date.year == _analysisYear && e.date.month == _analysisMonth;
    }).toList();

    double totalExpTry = 0;
    double totalExpUsd = 0;
    final Map<String, double> categoryTotalsUsd = {};

    for (final e in monthExpenses) {
      totalExpTry += e.amountTry;
      totalExpUsd += e.amountUsd;
      categoryTotalsUsd[e.category] = (categoryTotalsUsd[e.category] ?? 0.0) + e.amountUsd;
    }

    // O ay üretilen net granül tonajı (Lots tablosundan)
    final monthLots = db.lots.where((l) {
      return l.createdAt.year == _analysisYear && l.createdAt.month == _analysisMonth;
    }).toList();

    double totalProducedKg = 0;
    for (final l in monthLots) {
      totalProducedKg += l.netWeightKg;
    }

    // Birim maliyete düşen fabrika genel masraf payı ($/kg ve TL/kg)
    final overheadPerKgUsd = totalProducedKg > 0 ? (totalExpUsd / totalProducedKg) : 0.0;
    final overheadPerKgTry = totalProducedKg > 0 ? (totalExpTry / totalProducedKg) : 0.0;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ay Seçimi & USD/TL Butonları & PDF İndirme
          DarkCard(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Dönem: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                    const SizedBox(width: 8),
                    DropdownButton<int>(
                      value: _analysisMonth,
                      dropdownColor: AppColors.surface,
                      style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                      items: List.generate(12, (i) => i + 1).map((m) {
                        final names = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
                        return DropdownMenuItem(value: m, child: Text(names[m - 1]));
                      }).toList(),
                      onChanged: (v) => setState(() => _analysisMonth = v!),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<int>(
                      value: _analysisYear,
                      dropdownColor: AppColors.surface,
                      style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                      items: [2025, 2026, 2027].map((y) {
                        return DropdownMenuItem(value: y, child: Text(y.toString()));
                      }).toList(),
                      onChanged: (v) => setState(() => _analysisYear = v!),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Para Birimi: ', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    const SizedBox(width: 6),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('USD (\$)')),
                        ButtonSegment(value: false, label: Text('TRY (₺)')),
                      ],
                      selected: {_analysisViewUsd},
                      onSelectionChanged: (set) => setState(() => _analysisViewUsd = set.first),
                    ),
                  ],
                ),
                AppButton(
                  text: 'Ay Sonu Analiz Raporu (PDF)',
                  icon: Icons.picture_as_pdf,
                  variant: ButtonVariant.primary,
                  height: 38,
                  fontSize: 12,
                  onPressed: () {
                    PdfService.showPdfPreview(
                      'Ay_Sonu_Gider_Tonaj_Analizi_${_analysisMonth}_$_analysisYear.pdf',
                      () => PdfService.generateMonthlyOverheadAnalysisPdf(
                        year: _analysisYear,
                        month: _analysisMonth,
                        monthExpenses: monthExpenses,
                        totalProducedKg: totalProducedKg,
                        totalLotsCount: monthLots.length,
                        overheadPerKgUsd: overheadPerKgUsd,
                        overheadPerKgTry: overheadPerKgTry,
                        categoryTotalsUsd: categoryTotalsUsd,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Sonuç Kartları (Metrikler)
          if (isMobile) ...[
            _buildMetricBigCard(
              title: 'Dönem Toplam Gider Masrafı',
              value: _analysisViewUsd ? '\$${Formatters.formatNumber(totalExpUsd)}' : '${Formatters.formatNumber(totalExpTry)} ₺',
              subtitle: '${monthExpenses.length} Adet Gider Faturası',
              color: AppColors.dangerRed,
              icon: Icons.receipt_long,
            ),
            const SizedBox(height: 10),
            _buildMetricBigCard(
              title: 'Dönem Üretilen Toplam Tonaj',
              value: '${Formatters.formatNumber(totalProducedKg)} KG',
              subtitle: '${(totalProducedKg / 1000).toStringAsFixed(2)} Ton Granül Üretimi (${monthLots.length} Lot)',
              color: AppColors.primaryBlue,
              icon: Icons.precision_manufacturing,
            ),
            const SizedBox(height: 10),
            _buildMetricBigCard(
              title: 'KG Başına Düşen Genel Masraf Payı',
              value: _analysisViewUsd ? '\$${overheadPerKgUsd.toStringAsFixed(4)} / kg' : '${overheadPerKgTry.toStringAsFixed(4)} ₺ / kg',
              subtitle: 'Overhead Expense Factor',
              color: AppColors.successGreen,
              icon: Icons.calculate,
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: _buildMetricBigCard(
                    title: 'Dönem Toplam Gider Masrafı',
                    value: _analysisViewUsd ? '\$${Formatters.formatNumber(totalExpUsd)}' : '${Formatters.formatNumber(totalExpTry)} ₺',
                    subtitle: '${monthExpenses.length} Adet Gider Faturası',
                    color: AppColors.dangerRed,
                    icon: Icons.receipt_long,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricBigCard(
                    title: 'Dönem Üretilen Toplam Tonaj',
                    value: '${Formatters.formatNumber(totalProducedKg)} KG',
                    subtitle: '${(totalProducedKg / 1000).toStringAsFixed(2)} Ton Granül Üretimi (${monthLots.length} Lot)',
                    color: AppColors.primaryBlue,
                    icon: Icons.precision_manufacturing,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricBigCard(
                    title: 'KG Başına Düşen Genel Masraf Payı',
                    value: _analysisViewUsd ? '\$${overheadPerKgUsd.toStringAsFixed(4)} / kg' : '${overheadPerKgTry.toStringAsFixed(4)} ₺ / kg',
                    subtitle: 'Overhead Expense Factor',
                    color: AppColors.successGreen,
                    icon: Icons.calculate,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),

          // Kategori Dağılımı ve KG / Ton Başına Masraf Payları Tablosu
          DarkCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MASRAF KATEGORİ DAĞILIMI VE BİRİM KG / TON BAŞINA GİDER PAYLARI',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 12),
                if (categoryTotalsUsd.isEmpty)
                  const Text('Bu ay için masraf girişi yapılmamış.', style: TextStyle(color: AppColors.textMuted))
                else ...[
                  // İlerleme Çubukları
                  ...categoryTotalsUsd.entries.map((entry) {
                    final percent = totalExpUsd > 0 ? (entry.value / totalExpUsd) : 0.0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.textPrimary)),
                              Text(
                                '\$${Formatters.formatNumber(entry.value)} (%${(percent * 100).toStringAsFixed(1)})',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.accentCyan),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          LinearProgressIndicator(
                            value: percent,
                            backgroundColor: AppColors.surfaceElevated,
                            valueColor: const AlwaysStoppedAnimation(AppColors.accentCyan),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),

                  // Kategori Başına KG & Ton Maliyet Payı Detay Tablosu
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(AppColors.surfaceElevated),
                      columns: const [
                        DataColumn(label: Text('Gider Kalemi', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Toplam Tutar (USD)', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Kategori Payı', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('KG Başına Pay (\$/kg)', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Ton Başına Pay (\$/Ton)', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      rows: categoryTotalsUsd.entries.map((entry) {
                        final pct = totalExpUsd > 0 ? (entry.value / totalExpUsd) * 100 : 0.0;
                        final perKgUsd = totalProducedKg > 0 ? (entry.value / totalProducedKg) : 0.0;
                        final perTonUsd = perKgUsd * 1000.0;

                        return DataRow(
                          cells: [
                            DataCell(Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w600))),
                            DataCell(Text('\$${Formatters.formatNumber(entry.value)}')),
                            DataCell(Text('%${pct.toStringAsFixed(1)}')),
                            DataCell(Text('\$${perKgUsd.toStringAsFixed(4)} / kg', style: const TextStyle(color: AppColors.successGreen, fontWeight: FontWeight.bold))),
                            DataCell(Text('\$${perTonUsd.toStringAsFixed(2)} / Ton', style: const TextStyle(color: AppColors.accentCyan, fontWeight: FontWeight.bold))),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Döneme Ait Gider Faturaları Listesi
          DarkCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'DÖNEME AİT GİDER FATURALARI LİSTESİ (${monthExpenses.length} Adet)',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary),
                    ),
                    Text(
                      'Toplam: ${Formatters.formatNumber(totalExpTry)} ₺ / \$${Formatters.formatNumber(totalExpUsd)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.accentCyan),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (monthExpenses.isEmpty)
                  const Text('Bu döneme ait kayıtlı fatura bulunmuyor.', style: TextStyle(color: AppColors.textMuted))
                else if (isMobile)
                  ...monthExpenses.map((exp) {
                    final isPaid = exp.status == 'PAID';
                    final color = isPaid ? AppColors.successGreen : AppColors.dangerRed;
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(exp.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                                child: Text(isPaid ? 'ÖDENDİ' : 'BORÇ', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text('${Formatters.formatDate(exp.date)} | ${exp.category} | Belge: ${exp.documentNo.isNotEmpty ? exp.documentNo : "-"}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                          if (exp.supplierName != null && exp.supplierName!.isNotEmpty)
                            Text('Tedarikçi: ${exp.supplierName}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${Formatters.formatNumber(exp.amountTry)} ₺', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                              Text('\$${Formatters.formatNumber(exp.amountUsd)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.successGreen)),
                            ],
                          ),
                        ],
                      ),
                    );
                  })
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(AppColors.surfaceElevated),
                      columns: const [
                        DataColumn(label: Text('Tarih', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Kategori', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Fatura / Gider Başlığı', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Belge No', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Tedarikçi / Kurum', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Tutar (TL)', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Tutar (USD)', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Durum', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      rows: monthExpenses.map((exp) {
                        return DataRow(
                          cells: [
                            DataCell(Text(Formatters.formatDate(exp.date))),
                            DataCell(Text(exp.category)),
                            DataCell(Text(exp.title, style: const TextStyle(fontWeight: FontWeight.w600))),
                            DataCell(Text(exp.documentNo.isNotEmpty ? exp.documentNo : '-')),
                            DataCell(Text(exp.supplierName ?? '-')),
                            DataCell(Text('${Formatters.formatNumber(exp.amountTry)} ₺')),
                            DataCell(Text('\$${Formatters.formatNumber(exp.amountUsd)}', style: const TextStyle(color: AppColors.successGreen, fontWeight: FontWeight.bold))),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (exp.status == 'PAID' ? AppColors.successGreen : AppColors.dangerRed).withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  exp.status == 'PAID' ? 'ÖDENDİ' : 'BORÇ',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: exp.status == 'PAID' ? AppColors.successGreen : AppColors.dangerRed),
                                ),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricBigCard({
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required IconData icon,
  }) {
    return DarkCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, style: const TextStyle(fontSize: 12, color: AppColors.textMuted), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  // ==========================================
  // --- DİYALOGLAR (MODALLAR) ---
  // ==========================================

  // 0.1 Hesap Detay & Ekstre Dialog
  void _showAccountDetailDialog(BuildContext context, DatabaseService db, FinanceAccountModel acc) {
    final accTransactions = db.financeTransactions.where((t) => t.accountId == acc.id).toList();
    final isCash = acc.type == 'CASH';
    final color = isCash ? AppColors.accentCyan : AppColors.primaryBlue;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Icon(isCash ? Icons.payments_outlined : Icons.account_balance_outlined, color: color, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(acc.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary)),
                        Text('${isCash ? "Nakit Kasa" : "Banka Hesabı"} | ${acc.currency}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            AppButton(
              text: 'PDF Ekstre',
              icon: Icons.picture_as_pdf,
              variant: ButtonVariant.secondary,
              height: 32,
              fontSize: 11,
              onPressed: () {
                PdfService.showPdfPreview(
                  '${acc.name}_Ekstre.pdf',
                  () => PdfService.generateAccountStatementPdf(account: acc, transactions: accTransactions),
                );
              },
            ),
          ],
        ),
        content: SizedBox(
          width: MediaQuery.of(context).size.width < 650 ? MediaQuery.of(context).size.width * 0.9 : 620,
          height: 480,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Bakiye ve Özet Kartı
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (acc.iban != null && acc.iban!.isNotEmpty)
                          Text('IBAN: ${acc.iban}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                        Text('Toplam Hareket: ${accTransactions.length} Adet', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Güncel Bakiye', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                        Text(
                          '${acc.currency == "TRY" ? "₺" : (acc.currency == "USD" ? "\$" : "€")} ${Formatters.formatNumber(acc.balance)}',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text('HESAP HAREKETLERİ LİSTESİ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              const SizedBox(height: 8),
              Expanded(
                child: accTransactions.isEmpty
                    ? const Center(child: Text('Bu hesaba ait henüz finans hareketi bulunmuyor.', style: TextStyle(color: AppColors.textMuted)))
                    : ListView.separated(
                        itemCount: accTransactions.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, idx) {
                          final tx = accTransactions[idx];
                          final isIncome = tx.type == 'INCOME';
                          final isTransfer = tx.type == 'TRANSFER';
                          final txColor = isTransfer ? AppColors.accentCyan : (isIncome ? AppColors.successGreen : AppColors.dangerRed);

                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 14,
                              backgroundColor: txColor.withOpacity(0.15),
                              child: Icon(
                                isTransfer ? Icons.swap_horiz : (isIncome ? Icons.arrow_downward : Icons.arrow_upward),
                                color: txColor,
                                size: 14,
                              ),
                            ),
                            title: Text(tx.description, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                            subtitle: Text(
                              '${Formatters.formatDate(tx.date)} | ${tx.subType}${tx.customerName != null ? " • Cari: ${tx.customerName}" : ""}',
                              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                            ),
                            trailing: Text(
                              '${isIncome ? '+' : (isTransfer ? '' : '-')} ${Formatters.formatNumber(tx.amount)} ${tx.currency}',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: txColor),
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
      ),
    );
  }

  // 0.2 Çek Detay & Ciro Bilgisi Dialog
  void _showChequeDetailDialog(BuildContext context, DatabaseService db, ChequeModel ch) {
    Color statusColor = AppColors.textMuted;
    String statusText = ch.status;
    if (ch.status == 'PORTFOLIO') {
      statusColor = AppColors.warningOrange;
      statusText = 'Portföyde';
    } else if (ch.status == 'ENDORSED') {
      statusColor = AppColors.accentCyan;
      statusText = 'Cirolandı';
    } else if (ch.status == 'COLLECTED') {
      statusColor = AppColors.successGreen;
      statusText = 'Tahsil Edildi';
    } else if (ch.status == 'PAID') {
      statusColor = AppColors.primaryBlue;
      statusText = 'Ödendi';
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Icon(Icons.confirmation_number_outlined, color: statusColor, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Çek No: ${ch.chequeNumber}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary)),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: statusColor.withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
              child: Text(statusText, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor)),
            ),
          ],
        ),
        content: SizedBox(
          width: MediaQuery.of(context).size.width < 550 ? MediaQuery.of(context).size.width * 0.9 : 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildChequeDetailItem('Banka Adı:', ch.bankName),
                _buildChequeDetailItem('Keşideci Firma:', ch.drawerName?.isNotEmpty == true ? ch.drawerName! : (ch.fromCustomerName.isNotEmpty ? ch.fromCustomerName : "Kendi Çekimiz")),
                _buildChequeDetailItem('Alınan Müşteri Carisi:', ch.fromCustomerName.isNotEmpty ? ch.fromCustomerName : 'Kendi Çekimiz'),
                _buildChequeDetailItem('Çek Tutarı:', '${Formatters.formatNumber(ch.amount)} ${ch.currency}'),
                _buildChequeDetailItem('Vade Tarihi:', Formatters.formatDate(ch.dueDate)),
                _buildChequeDetailItem('Portföye Giriş Tarihi:', Formatters.formatDate(ch.issueDate)),
                const Divider(height: 20),
                if (ch.status == 'ENDORSED') ...[
                  const Text('CİRO VE DEVİR DETAYLARI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.accentCyan)),
                  const SizedBox(height: 6),
                  _buildChequeDetailItem('Cirolanan Firma / Masraf:', ch.endorsedToCustomerName ?? '-'),
                  _buildChequeDetailItem('Ciro Tarihi:', ch.endorsedDate != null ? Formatters.formatDate(ch.endorsedDate!) : '-'),
                  _buildChequeDetailItem('Ciro Açıklaması:', ch.endorsedDescription ?? '-'),
                ] else if (ch.status == 'PORTFOLIO') ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.warningOrange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.warningOrange.withOpacity(0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: AppColors.warningOrange, size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Bu çek şu anda kasada portföyde bulunmaktadır. Tedarikçiye cirolayabilir ya da bankaya/kasaya tahsil edebilirsiniz.',
                            style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          AppButton(
            text: 'PDF İndir',
            icon: Icons.picture_as_pdf,
            variant: ButtonVariant.secondary,
            height: 32,
            fontSize: 11,
            onPressed: () {
              PdfService.showPdfPreview(
                'Cek_${ch.chequeNumber}.pdf',
                () => PdfService.generateChequePortfolioPdf(
                  cheques: [ch],
                  filterTitle: 'Çek Detayı ve Ciro Bilgisi: ${ch.chequeNumber}',
                ),
              );
            },
          ),
          if (ch.status == 'PORTFOLIO') ...[
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showEndorseDialog(context, db, ch);
              },
              child: const Text('Cirola', style: TextStyle(color: AppColors.accentCyan)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _showCollectChequeDialog(context, db, ch);
              },
              child: const Text('Tahsil Et', style: TextStyle(color: AppColors.successGreen)),
            ),
          ],
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat')),
        ],
      ),
    );
  }

  Widget _buildChequeDetailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 125, child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary))),
        ],
      ),
    );
  }

  // 1. Yeni Hesap Ekle
  void _showAddAccountDialog(BuildContext context, DatabaseService db) {
    final nameCtrl = TextEditingController();
    final ibanCtrl = TextEditingController();
    final balanceCtrl = TextEditingController(text: '0');
    final descCtrl = TextEditingController();
    String type = 'CASH';
    String currency = 'TRY';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Yeni Kasa / Banka Hesabı Ekle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Hesap / Kasa Adı (örn: Merkez TL Kasası)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: type,
                        decoration: const InputDecoration(labelText: 'Hesap Türü'),
                        items: const [
                          DropdownMenuItem(value: 'CASH', child: Text('Nakit Kasa')),
                          DropdownMenuItem(value: 'BANK', child: Text('Banka Hesabı')),
                        ],
                        onChanged: (v) => setDState(() => type = v!),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: currency,
                        decoration: const InputDecoration(labelText: 'Para Birimi'),
                        items: const [
                          DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)')),
                          DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                          DropdownMenuItem(value: 'EUR', child: Text('EUR (€)')),
                        ],
                        onChanged: (v) => setDState(() => currency = v!),
                      ),
                    ),
                  ],
                ),
                if (type == 'BANK') ...[
                  const SizedBox(height: 10),
                  TextField(controller: ibanCtrl, decoration: const InputDecoration(labelText: 'IBAN')),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: balanceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Açılış / Mevcut Bakiye'),
                ),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Açıklama')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final newAcc = FinanceAccountModel(
                  id: 'ACC-${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim(),
                  type: type,
                  currency: currency,
                  balance: Formatters.parseDouble(balanceCtrl.text),
                  iban: ibanCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  createdAt: DateTime.now(),
                );
                await db.addFinanceAccount(newAcc);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  // 2. Virman / Transfer Dialog
  void _showTransferDialog(BuildContext context, DatabaseService db) {
    if (db.financeAccounts.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Virman için en az 2 hesap gereklidir.')));
      return;
    }

    String sourceId = db.financeAccounts.first.id;
    String targetId = db.financeAccounts[1].id;
    final amountCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) {
          final srcAcc = db.financeAccounts.firstWhere((a) => a.id == sourceId);
          final tgtAcc = db.financeAccounts.firstWhere((a) => a.id == targetId);

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text('Hesaplar Arası Virman / Transfer'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: sourceId,
                    decoration: const InputDecoration(labelText: 'Kaynak Hesap (Çıkış)'),
                    items: db.financeAccounts.map((a) {
                      return DropdownMenuItem(value: a.id, child: Text('${a.name} (${Formatters.formatNumber(a.balance)} ${a.currency})'));
                    }).toList(),
                    onChanged: (v) => setDState(() => sourceId = v!),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: targetId,
                    decoration: const InputDecoration(labelText: 'Hedef Hesap (Giriş)'),
                    items: db.financeAccounts.where((a) => a.id != sourceId).map((a) {
                      return DropdownMenuItem(value: a.id, child: Text('${a.name} (${Formatters.formatNumber(a.balance)} ${a.currency})'));
                    }).toList(),
                    onChanged: (v) => setDState(() => targetId = v!),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: 'Transfer Tutarı (${srcAcc.currency})'),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Açıklama')),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
              ElevatedButton(
                onPressed: () async {
                  final amt = Formatters.parseDouble(amountCtrl.text);
                  if (amt <= 0) return;

                  double targetAmt = amt;
                  double rate = 1.0;
                  if (srcAcc.currency != tgtAcc.currency) {
                    if (srcAcc.currency == 'TRY' && tgtAcc.currency == 'USD') {
                      rate = db.usdTrySell;
                      targetAmt = db.usdTrySell > 0 ? amt / db.usdTrySell : 0;
                    } else if (srcAcc.currency == 'USD' && tgtAcc.currency == 'TRY') {
                      rate = db.usdTrySell;
                      targetAmt = amt * db.usdTrySell;
                    }
                  }

                  await db.transferBetweenAccounts(
                    sourceAccountId: sourceId,
                    targetAccountId: targetId,
                    sourceAmount: amt,
                    targetAmount: targetAmt,
                    exchangeRate: rate,
                    description: descCtrl.text.trim(),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Transferi Gerçekleştir'),
              ),
            ],
          );
        },
      ),
    );
  }

  // 3. Yeni Çek Ekle Dialog
  void _showAddChequeDialog(BuildContext context, DatabaseService db) {
    final chequeNumCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final drawerCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String type = 'CUSTOMER';
    String currency = 'TRY';
    DateTime dueDate = DateTime.now().add(const Duration(days: 30));
    String selectedCustomerId = '';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Portföye Çek Girişi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: type,
                        decoration: const InputDecoration(labelText: 'Çek Türü'),
                        items: const [
                          DropdownMenuItem(value: 'CUSTOMER', child: Text('Alınan Müşteri Çeki')),
                          DropdownMenuItem(value: 'OWN', child: Text('Kendi Verilen Çekimiz')),
                        ],
                        onChanged: (v) => setDState(() => type = v!),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: currency,
                        decoration: const InputDecoration(labelText: 'Para Birimi'),
                        items: const [
                          DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)')),
                          DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                        ],
                        onChanged: (v) => setDState(() => currency = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (type == 'CUSTOMER') ...[
                  DropdownButtonFormField<String>(
                    value: selectedCustomerId.isEmpty ? null : selectedCustomerId,
                    decoration: const InputDecoration(labelText: 'Alınan Müşteri Carisi (Opsiyonel)'),
                    items: db.customers.map((c) => DropdownMenuItem(value: c.customerId, child: Text(c.name))).toList(),
                    onChanged: (v) => setDState(() => selectedCustomerId = v ?? ''),
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(controller: chequeNumCtrl, decoration: const InputDecoration(labelText: 'Çek Seri / Numarası')),
                const SizedBox(height: 8),
                TextField(controller: bankCtrl, decoration: const InputDecoration(labelText: 'Banka Adı (örn: Garanti)')),
                const SizedBox(height: 8),
                TextField(controller: drawerCtrl, decoration: const InputDecoration(labelText: 'Keşideci (Düzenleyen Firma)')),
                const SizedBox(height: 8),
                TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Çek Tutarı')),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Vade Tarihi', style: TextStyle(fontSize: 12)),
                  subtitle: Text(Formatters.formatDate(dueDate), style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: const Icon(Icons.calendar_today, size: 18),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: dueDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) setDState(() => dueDate = picked);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              onPressed: () async {
                final amt = Formatters.parseDouble(amountCtrl.text);
                if (chequeNumCtrl.text.trim().isEmpty || amt <= 0) return;

                final cust = db.customers.where((c) => c.customerId == selectedCustomerId).firstOrNull;

                final chq = ChequeModel(
                  id: 'CHK-${DateTime.now().millisecondsSinceEpoch}',
                  chequeNumber: chequeNumCtrl.text.trim(),
                  type: type,
                  status: 'PORTFOLIO',
                  amount: amt,
                  currency: currency,
                  exchangeRate: db.usdTrySell,
                  dueDate: dueDate,
                  issueDate: DateTime.now(),
                  bankName: bankCtrl.text.trim(),
                  drawerName: drawerCtrl.text.trim(),
                  fromCustomerId: cust?.customerId ?? '',
                  fromCustomerName: cust?.name ?? '',
                );

                await db.addCheque(chq);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  // 4. Çek Cirolama Dialog
  void _showEndorseDialog(BuildContext context, DatabaseService db, ChequeModel chq) {
    String? selectedCustId;
    final descCtrl = TextEditingController(text: 'Mal/hizmet bedeline mahsuben cirolandı');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('${chq.chequeNumber} Nolu Çeki Cirola'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tutar: ${Formatters.formatNumber(chq.amount)} ${chq.currency} | Vade: ${Formatters.formatDate(chq.dueDate)}'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedCustId,
                  decoration: const InputDecoration(labelText: 'Cirolanacak Tedarikçi / Cari Firma'),
                  items: db.customers.map((c) => DropdownMenuItem(value: c.customerId, child: Text('${c.name} (${c.type})'))).toList(),
                  onChanged: (v) => setDState(() => selectedCustId = v),
                ),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Ciro Açıklaması')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              onPressed: () async {
                if (selectedCustId == null) return;
                final cust = db.customers.firstWhere((c) => c.customerId == selectedCustId);

                await db.endorseCheque(
                  chequeId: chq.id,
                  endorsedToCustomerId: cust.customerId,
                  endorsedToCustomerName: cust.name,
                  endorsedDescription: descCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Çeki Cirola ve Cariyi Borçlandır'),
            ),
          ],
        ),
      ),
    );
  }

  // 5. Çek Tahsil Et Dialog
  void _showCollectChequeDialog(BuildContext context, DatabaseService db, ChequeModel chq) {
    if (db.financeAccounts.isEmpty) return;
    String selectedAccId = db.financeAccounts.first.id;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Çek Tahsilat Girişi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Tahsil edilecek çek: ${chq.bankName} - ${Formatters.formatNumber(chq.amount)} ${chq.currency}'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedAccId,
                decoration: const InputDecoration(labelText: 'Paranın Giriş Yapacağı Kasa / Banka Hesabı'),
                items: db.financeAccounts.map((a) => DropdownMenuItem(value: a.id, child: Text('${a.name} (${a.currency})'))).toList(),
                onChanged: (v) => setDState(() => selectedAccId = v!),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              onPressed: () async {
                await db.collectCheque(chequeId: chq.id, targetAccountId: selectedAccId);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Tahsilatı Onayla'),
            ),
          ],
        ),
      ),
    );
  }

  // 6. Yeni Gider Faturası Ekle Dialog
  void _showAddExpenseDialog(BuildContext context, DatabaseService db) {
    final titleCtrl = TextEditingController();
    final docNoCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String category = 'ENERGY';
    String currency = 'TRY';
    DateTime date = DateTime.now();
    String? selectedSupplierId;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Yeni Fabrika Gider / Fatura Girişi'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Gider Başlığı (örn: Ekim 2026 Elektrik Faturası)')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: const [
                    DropdownMenuItem(value: 'ENERGY', child: Text('Elektrik / Enerji / Su')),
                    DropdownMenuItem(value: 'SALARY', child: Text('Maaş & Personel')),
                    DropdownMenuItem(value: 'MAINTENANCE', child: Text('Bakım & Makine Ekipman')),
                    DropdownMenuItem(value: 'LOGISTICS', child: Text('Lojistik & Nakliye')),
                    DropdownMenuItem(value: 'GENERAL', child: Text('Genel İdare & Kira')),
                    DropdownMenuItem(value: 'TAX', child: Text('Vergi & SGK')),
                  ],
                  onChanged: (v) => setDState(() => category = v!),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(controller: amountCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tutar')),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: currency,
                        decoration: const InputDecoration(labelText: 'Para Birimi'),
                        items: const [
                          DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)')),
                          DropdownMenuItem(value: 'USD', child: Text('USD (\$)')),
                        ],
                        onChanged: (v) => setDState(() => currency = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: docNoCtrl, decoration: const InputDecoration(labelText: 'Fatura / Makbuz No')),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: selectedSupplierId,
                  decoration: const InputDecoration(labelText: 'İlgili Kurum / Tedarikçi Carisi (Opsiyonel)'),
                  items: db.customers.map((c) => DropdownMenuItem(value: c.customerId, child: Text(c.name))).toList(),
                  onChanged: (v) => setDState(() => selectedSupplierId = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              onPressed: () async {
                final amt = Formatters.parseDouble(amountCtrl.text);
                if (titleCtrl.text.trim().isEmpty || amt <= 0) return;

                final cust = db.customers.where((c) => c.customerId == selectedSupplierId).firstOrNull;
                final rate = db.usdTrySell;
                final amtTry = currency == 'TRY' ? amt : amt * rate;
                final amtUsd = currency == 'USD' ? amt : (rate > 0 ? amt / rate : 0.0);

                final exp = ExpenseModel(
                  id: 'GDR-${DateTime.now().millisecondsSinceEpoch}',
                  title: titleCtrl.text.trim(),
                  category: category,
                  documentNo: docNoCtrl.text.trim(),
                  date: date,
                  amountOriginal: amt,
                  currency: currency,
                  exchangeRate: rate,
                  amountUsd: amtUsd,
                  amountTry: amtTry,
                  status: 'UNPAID',
                  supplierCustomerId: cust?.customerId,
                  supplierName: cust?.name,
                );

                await db.addExpense(exp);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Borç Olarak Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  // 7. Gideri Kasadan / Bankadan Öde Dialog
  void _showPayExpenseDialog(BuildContext context, DatabaseService db, ExpenseModel exp) {
    if (db.financeAccounts.isEmpty) return;
    String selectedAccId = db.financeAccounts.first.id;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('${exp.title} Masrafını Öde'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Ödenecek Tutar: ${Formatters.formatNumber(exp.amountOriginal)} ${exp.currency} (\$${Formatters.formatNumber(exp.amountUsd)})'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedAccId,
                decoration: const InputDecoration(labelText: 'Ödemenin Yapılacağı Kasa / Banka'),
                items: db.financeAccounts.map((a) => DropdownMenuItem(value: a.id, child: Text('${a.name} (${Formatters.formatNumber(a.balance)} ${a.currency})'))).toList(),
                onChanged: (v) => setDState(() => selectedAccId = v!),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              onPressed: () async {
                await db.payExpenseWithAccount(
                  expenseId: exp.id,
                  accountId: selectedAccId,
                  paidAmount: exp.amountOriginal,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Ödemeyi Gerçekleştir'),
            ),
          ],
        ),
      ),
    );
  }

  // 8. Gideri Çek Cirolayarak Öde Dialog
  void _showPayExpenseWithChequeDialog(BuildContext context, DatabaseService db, ExpenseModel exp) {
    final portfolioCheques = db.cheques.where((c) => c.status == 'PORTFOLIO').toList();
    if (portfolioCheques.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Portföyde cirolanabilecek çek bulunamadı.')));
      return;
    }

    String selectedChequeId = portfolioCheques.first.id;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Gideri Çekle Öde (Ciro)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Gider Tutarı: ${Formatters.formatNumber(exp.amountOriginal)} ${exp.currency}'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedChequeId,
                decoration: const InputDecoration(labelText: 'Portföyden Verilecek Çek'),
                items: portfolioCheques.map((ch) {
                  return DropdownMenuItem(
                    value: ch.id,
                    child: Text('${ch.bankName} - ${Formatters.formatNumber(ch.amount)} ${ch.currency} (Vade: ${Formatters.formatDate(ch.dueDate)})'),
                  );
                }).toList(),
                onChanged: (v) => setDState(() => selectedChequeId = v!),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
            ElevatedButton(
              onPressed: () async {
                await db.payExpenseWithCheque(expenseId: exp.id, chequeId: selectedChequeId);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Çeki Masrafa Cirola'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteFinanceTransaction(BuildContext context, DatabaseService db, FinanceTransactionModel tx) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.delete_forever, color: AppColors.dangerRed),
            SizedBox(width: 8),
            Text('Kasa/Banka Hareketini Sil'),
          ],
        ),
        content: Text(
          '${tx.description} (${Formatters.formatNumber(tx.amount)} ${tx.currency}) hareket kaydı kalıcı olarak silinecektir.\n\nOnaylıyor musunuz?',
          style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () {
              db.deleteFinanceTransaction(tx.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Kasa/banka hareketi başarıyla silindi.')),
              );
            },
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
