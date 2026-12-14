import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../models/maturity_calculation_model.dart';

class MaturityCalculatorView extends StatefulWidget {
  const MaturityCalculatorView({super.key});

  @override
  State<MaturityCalculatorView> createState() => _MaturityCalculatorViewState();
}

class _MaturityCalculatorViewState extends State<MaturityCalculatorView> {
  // Kullanıcının oluşturduğu planlar (İlk açılışta tek bir plan ile başlar)
  final List<MaturityPlan> _plans = [];

  @override
  void initState() {
    super.initState();
    _initDefaultPlan();
  }

  void _initDefaultPlan() {
    final now = DateTime.now();
    _plans.add(MaturityPlan(
      id: 'plan-1',
      name: 'Plan 1 (Asıl Plan)',
      baseDate: DateTime(now.year, now.month, now.day),
      monthlyRatePct: 4.5,
      targetCurrency: 'USD',
      usdTry: 35.0,
      eurUsd: 1.08,
      items: [
        MaturityItem(
          id: 'item-1',
          dueDate: now.add(const Duration(days: 30)),
          amount: 15000,
          currency: 'USD',
          notes: '1. Çek (USD)',
        ),
        MaturityItem(
          id: 'item-2',
          dueDate: now.add(const Duration(days: 60)),
          amount: 15000,
          currency: 'USD',
          notes: '2. Çek (USD)',
        ),
        MaturityItem(
          id: 'item-3',
          dueDate: now.add(const Duration(days: 90)),
          amount: 525000,
          currency: 'TRY', // 525.000 TL ≈ 15.000 USD (35 kurundan)
          notes: '3. Çek (TL)',
        ),
      ],
    ));
  }

  void _addNewPlan() {
    if (_plans.length >= 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('En fazla 3 planı aynı anda karşılaştırabilirsiniz.')),
      );
      return;
    }

    final newIndex = _plans.length + 1;
    final basePlan = _plans.first;
    setState(() {
      _plans.add(MaturityPlan(
        id: 'plan-$newIndex-${DateTime.now().millisecondsSinceEpoch}',
        name: 'Plan $newIndex (Alternatif)',
        baseDate: basePlan.baseDate,
        monthlyRatePct: basePlan.monthlyRatePct,
        targetCurrency: basePlan.targetCurrency,
        usdTry: basePlan.usdTry,
        eurUsd: basePlan.eurUsd,
        items: basePlan.items.map((it) => it.copyWith(id: '${it.id}-copy-$newIndex')).toList(),
      ));
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.successGreen,
        content: Text('Plan $newIndex eklendi. Planlar arası farklar altta otomatik analiz ediliyor.'),
      ),
    );
  }

  void _removePlan(int planIndex) {
    if (_plans.length <= 1) return;
    setState(() {
      _plans.removeAt(planIndex);
    });
  }

  void _updatePlan(int planIndex, MaturityPlan updated) {
    setState(() {
      _plans[planIndex] = updated;
    });
  }

  void _addItemToPlan(int planIndex) {
    final plan = _plans[planIndex];
    final lastDueDate = plan.items.isNotEmpty ? plan.items.last.dueDate : plan.baseDate;
    final nextDate = lastDueDate.add(const Duration(days: 30));

    final newItems = List<MaturityItem>.from(plan.items)
      ..add(MaturityItem(
        id: 'item-${DateTime.now().millisecondsSinceEpoch}',
        dueDate: nextDate,
        amount: 0.0,
        currency: plan.targetCurrency,
        exchangeRate: plan.usdTry,
      ));

    _updatePlan(planIndex, plan.copyWith(items: newItems));
  }

  void _removeItemFromPlan(int planIndex, int itemIndex) {
    final plan = _plans[planIndex];
    final newItems = List<MaturityItem>.from(plan.items)..removeAt(itemIndex);
    _updatePlan(planIndex, plan.copyWith(items: newItems));
  }

  void _clearPlanItems(int planIndex) {
    final plan = _plans[planIndex];
    _updatePlan(planIndex, plan.copyWith(items: []));
  }

  Future<void> _showInstallmentDialog(int planIndex) async {
    final plan = _plans[planIndex];
    String installmentCurrency = plan.targetCurrency;
    final amountCtrl = TextEditingController(text: plan.totalAmount > 0 ? plan.totalAmount.toStringAsFixed(0) : '30000');
    int count = 3;
    int intervalDays = 30;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDState) {
          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Row(
              children: [
                Icon(Icons.auto_awesome, color: AppColors.accentCyan, size: 20),
                SizedBox(width: 8),
                Text('Eşit Vadeli Taksitlendirici', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Toplam tutarı seçtiğiniz eşit vadeli parçalara otomatik böler.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      SizedBox(
                        width: 100,
                        child: DropdownButtonFormField<String>(
                          value: installmentCurrency,
                          dropdownColor: AppColors.surfaceElevated,
                          decoration: const InputDecoration(labelText: 'Birim', isDense: true),
                          items: const [
                            DropdownMenuItem(value: 'USD', child: Text('USD (\$)', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.successGreen))),
                            DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)', style: TextStyle(fontWeight: FontWeight.bold))),
                            DropdownMenuItem(value: 'EUR', child: Text('EUR (€)', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                          ],
                          onChanged: (v) {
                            if (v != null) setDState(() => installmentCurrency = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: amountCtrl,
                          decoration: InputDecoration(
                            labelText: 'Bölünecek Toplam Tutar ($installmentCurrency)',
                            isDense: true,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: count,
                          decoration: const InputDecoration(labelText: 'Taksit Sayısı'),
                          dropdownColor: AppColors.surfaceElevated,
                          items: [2, 3, 4, 5, 6, 8, 10, 12]
                              .map((c) => DropdownMenuItem(value: c, child: Text('$c Taksit')))
                              .toList(),
                          onChanged: (v) => setDState(() => count = v ?? 3),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: intervalDays,
                          decoration: const InputDecoration(labelText: 'Aralık'),
                          dropdownColor: AppColors.surfaceElevated,
                          items: const [
                            DropdownMenuItem(value: 15, child: Text('15 Günde Bir')),
                            DropdownMenuItem(value: 30, child: Text('Aylık (30 Gün)')),
                            DropdownMenuItem(value: 45, child: Text('45 Günde Bir')),
                            DropdownMenuItem(value: 60, child: Text('2 Ayda Bir')),
                          ],
                          onChanged: (v) => setDState(() => intervalDays = v ?? 30),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('İptal', style: TextStyle(color: AppColors.textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
                onPressed: () {
                  final total = Formatters.parseDouble(amountCtrl.text, 0.0);
                  if (total <= 0 || count <= 0) return;

                  final partAmount = (total / count).roundToDouble();
                  final newItems = <MaturityItem>[];

                  for (int i = 1; i <= count; i++) {
                    final d = plan.baseDate.add(Duration(days: intervalDays * i));
                    newItems.add(MaturityItem(
                      id: 'inst-$i-${DateTime.now().millisecondsSinceEpoch}',
                      dueDate: d,
                      amount: i == count ? (total - (partAmount * (count - 1))) : partAmount,
                      currency: installmentCurrency,
                      exchangeRate: plan.usdTry,
                      notes: '$i. Taksit ($count)',
                    ));
                  }

                  _updatePlan(planIndex, plan.copyWith(items: newItems));
                  Navigator.pop(ctx);
                },
                child: const Text('Taksitleri Oluştur', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 900;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Üst Başlık & Aksiyon Barı
          _buildHeaderBar(context, isMobile),
          const SizedBox(height: 16),

          // 2. Planlar (Yan Yana veya Dikey)
          if (_plans.length == 1)
            _buildPlanCard(0, _plans[0], isExpanded: true)
          else if (!isMobile)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(_plans.length, (idx) {
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: idx < _plans.length - 1 ? 14 : 0),
                    child: _buildPlanCard(idx, _plans[idx]),
                  ),
                );
              }),
            )
          else
            Column(
              children: List.generate(_plans.length, (idx) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: _buildPlanCard(idx, _plans[idx]),
                );
              }),
            ),

          const SizedBox(height: 20),

          // 3. Planlar Arası Karşılaştırma & Fark Analizi Kartı (Birden fazla plan varsa açılır)
          if (_plans.length > 1) _buildComparisonAnalysisCard(isMobile),
        ],
      ),
    );
  }

  Widget _buildHeaderBar(BuildContext context, bool isMobile) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.calculate_rounded, color: AppColors.accentCyan, size: 28),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'VADE & ÇEK HESAPLAMA SİHİRBAZI',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                ),
                Text(
                  'Ağırlıklı Ortalama Vade Tarihi, Gün Hesabı, Vade Farkı Maliyeti & Çoklu Plan Karşılaştırma',
                  style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (_plans.length < 3)
            AppButton(
              text: isMobile ? '+ Plan Ekle' : '+ Yeni Karşılaştırma Planı Ekle',
              icon: Icons.add_chart_rounded,
              variant: ButtonVariant.success,
              height: 38,
              fontSize: 12,
              onPressed: _addNewPlan,
            ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(int index, MaturityPlan plan, {bool isExpanded = false}) {
    final avgDate = plan.weightedAverageDate;
    final avgDays = plan.weightedAverageDays.round();

    return DarkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Plan Başlık Barı
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: index == 0 ? AppColors.primaryBlue.withOpacity(0.2) : AppColors.accentCyan.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'PLAN ${index + 1}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: index == 0 ? AppColors.primaryBlue : AppColors.accentCyan,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  initialValue: plan.name,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  onChanged: (val) => _updatePlan(index, plan.copyWith(name: val)),
                ),
              ),
              if (_plans.length > 1)
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                  tooltip: 'Planı Kaldır',
                  onPressed: () => _removePlan(index),
                ),
            ],
          ),
          const Divider(height: 16),

          // Plan Parametreleri: İşlem Tarihi, Vade Farkı Oranı & Para Birimi
          Row(
            children: [
              Expanded(
                flex: 2,
                child: InkWell(
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: plan.baseDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (d != null) {
                      _updatePlan(index, plan.copyWith(baseDate: d));
                    }
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'İşlem / Başlangıç Tarihi',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      prefixIcon: Icon(Icons.calendar_today, size: 14),
                    ),
                    child: Text(
                      Formatters.formatDate(plan.baseDate),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextFormField(
                  initialValue: plan.monthlyRatePct > 0 ? plan.monthlyRatePct.toString() : '0',
                  decoration: const InputDecoration(
                    labelText: 'Aylık Vade Oranı (%)',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    suffixText: '%',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (v) {
                    final r = Formatters.parseDouble(v, 0.0);
                    _updatePlan(index, plan.copyWith(monthlyRatePct: r));
                  },
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 105,
                child: DropdownButtonFormField<String>(
                  value: plan.targetCurrency,
                  dropdownColor: AppColors.surfaceElevated,
                  decoration: const InputDecoration(
                    labelText: 'Hedef Birim',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'USD', child: Text('USD (\$)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.successGreen))),
                    DropdownMenuItem(value: 'TRY', child: Text('TRY (₺)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                    DropdownMenuItem(value: 'EUR', child: Text('EUR (€)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      _updatePlan(index, plan.copyWith(targetCurrency: val));
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Döviz Kurları Ayar Barı
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated.withOpacity(0.5),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.accentCyan.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                const Icon(Icons.currency_exchange, size: 14, color: AppColors.accentCyan),
                const SizedBox(width: 6),
                Expanded(
                  child: TextFormField(
                    initialValue: plan.usdTry.toStringAsFixed(2),
                    decoration: const InputDecoration(
                      labelText: 'USD / TRY (₺)',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    onChanged: (val) {
                      final r = Formatters.parseDouble(val, plan.usdTry);
                      if (r > 0) _updatePlan(index, plan.copyWith(usdTry: r));
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    initialValue: plan.eurUsd.toStringAsFixed(4),
                    decoration: const InputDecoration(
                      labelText: 'EUR / USD',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    onChanged: (val) {
                      final r = Formatters.parseDouble(val, plan.eurUsd);
                      if (r > 0) _updatePlan(index, plan.copyWith(eurUsd: r));
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('EUR / TRY', style: TextStyle(fontSize: 9, color: AppColors.textMuted)),
                    Text(
                      '${(plan.usdTry * plan.eurUsd).toStringAsFixed(2)} ₺',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Özet İstatistik Çubuğu
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Toplam Tutar (${plan.targetCurrency}):', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Text(
                      Formatters.formatCurrency(plan.totalAmount, symbol: plan.targetCurrency),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Ortalama Vade Tarihi:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Text(
                      plan.totalAmount > 0 ? Formatters.formatDate(avgDate) : '-',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Ortalama Vade Gün Sayısı:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: avgDays > 0 ? AppColors.warningOrange.withOpacity(0.2) : AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        plan.totalAmount > 0 ? '$avgDays GÜN' : '-',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.warningOrange),
                      ),
                    ),
                  ],
                ),
                if (plan.monthlyRatePct > 0 && plan.totalTermInterest > 0) ...[
                  const Divider(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Vade Farkı Maliyeti (%${plan.monthlyRatePct}):', style: const TextStyle(fontSize: 11, color: AppColors.dangerRed)),
                      Text(
                        '+${Formatters.formatCurrency(plan.totalTermInterest, symbol: plan.targetCurrency)}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.dangerRed),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Vade Farklı Genel Toplam:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      Text(
                        Formatters.formatCurrency(plan.totalWithTermInterest, symbol: plan.targetCurrency),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.successGreen),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Hızlı Butonlar
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add, size: 14),
                  label: const Text('Satır Ekle', style: TextStyle(fontSize: 11)),
                  onPressed: () => _addItemToPlan(index),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.auto_awesome, size: 14, color: AppColors.accentCyan),
                  label: const Text('Eşit Taksit', style: TextStyle(fontSize: 11, color: AppColors.accentCyan)),
                  onPressed: () => _showInstallmentDialog(index),
                ),
              ),
              if (plan.items.isNotEmpty) ...[
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.delete_sweep, size: 18, color: AppColors.textMuted),
                  tooltip: 'Tüm Satırları Temizle',
                  onPressed: () => _clearPlanItems(index),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),

          // Satırlar Listesi
          if (plan.items.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              child: const Text('Henüz satır eklenmedi. Yukarıdaki butonlarla çek veya taksit ekleyin.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: plan.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (ctx, itIdx) {
                final item = plan.items[itIdx];
                final diff = item.dueDate.difference(plan.baseDate).inDays;

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      // Sıra No
                      Container(
                        width: 22,
                        alignment: Alignment.center,
                        child: Text('${itIdx + 1}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 6),

                      // Vade Tarihi
                      InkWell(
                        onTap: () async {
                          final d = await showDatePicker(
                            context: context,
                            initialDate: item.dueDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (d != null) {
                            final newItems = List<MaturityItem>.from(plan.items);
                            newItems[itIdx] = item.copyWith(dueDate: d);
                            _updatePlan(index, plan.copyWith(items: newItems));
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.event, size: 14, color: AppColors.accentCyan),
                              const SizedBox(width: 4),
                              Text(Formatters.formatDate(item.dueDate), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Para Birimi Dropdown
                      SizedBox(
                        width: 78,
                        child: DropdownButtonFormField<String>(
                          value: item.currency,
                          dropdownColor: AppColors.surfaceElevated,
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'USD', child: Text('USD', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.successGreen))),
                            DropdownMenuItem(value: 'TRY', child: Text('TRY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                            DropdownMenuItem(value: 'EUR', child: Text('EUR', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              final newItems = List<MaturityItem>.from(plan.items);
                              newItems[itIdx] = item.copyWith(currency: val);
                              _updatePlan(index, plan.copyWith(items: newItems));
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Tutar & Karşılık
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextFormField(
                              initialValue: item.amount > 0 ? item.amount.toStringAsFixed(0) : '',
                              decoration: InputDecoration(
                                hintText: 'Tutar',
                                prefixText: item.currency == 'TRY' ? '₺ ' : (item.currency == 'USD' ? '\$ ' : '€ '),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                              ),
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              keyboardType: TextInputType.number,
                              onChanged: (val) {
                                final amt = Formatters.parseDouble(val, 0.0);
                                final newItems = List<MaturityItem>.from(plan.items);
                                newItems[itIdx] = item.copyWith(amount: amt);
                                _updatePlan(index, plan.copyWith(items: newItems));
                              },
                            ),
                            if (item.currency != plan.targetCurrency && item.amount > 0) ...[
                              const SizedBox(height: 2),
                              Text(
                                '≈ ${Formatters.formatCurrency(item.getEffectiveAmountIn(plan.targetCurrency, usdTry: plan.usdTry, eurUsd: plan.eurUsd), symbol: plan.targetCurrency)}',
                                style: const TextStyle(fontSize: 10, color: AppColors.accentCyan, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Gün Çıktısı (Badge)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '$diff gün',
                          style: TextStyle(
                            fontSize: 10,
                            color: diff >= 0 ? AppColors.textPrimary : AppColors.dangerRed,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Not / Çek No
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          initialValue: item.notes,
                          decoration: const InputDecoration(
                            hintText: 'Çek No / Açıklama',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                          ),
                          style: const TextStyle(fontSize: 11),
                          onChanged: (val) {
                            final newItems = List<MaturityItem>.from(plan.items);
                            newItems[itIdx] = item.copyWith(notes: val);
                            _updatePlan(index, plan.copyWith(items: newItems));
                          },
                        ),
                      ),

                      // Sil Butonu
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline, size: 18, color: AppColors.dangerRed),
                        onPressed: () => _removeItemFromPlan(index, itIdx),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  /// Birden fazla plan olduğunda aralarındaki farkları otomatik analiz eden kart
  Widget _buildComparisonAnalysisCard(bool isMobile) {
    final p1 = _plans[0];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accentCyan.withOpacity(0.4), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.compare_arrows_rounded, color: AppColors.accentCyan, size: 22),
              const SizedBox(width: 8),
              const Text(
                'PLANLAR ARASI KARŞILAŞTIRMA VE FARK ANALİZİ',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
              ),
              const Spacer(),
              Text(
                '${_plans.length} Plan Karşılaştırılıyor',
                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
          const Divider(height: 20),

          // Karşılaştırma Tablosu
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(AppColors.surface),
              columns: const [
                DataColumn(label: Text('PLAN ADI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('TOPLAM TUTAR', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('ORTALAMA VADE', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('VADE GÜNÜ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('PLAN 1\'E GÖRE GÜN FARKI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                DataColumn(label: Text('VADE FARKI YÜKÜ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
              ],
              rows: List.generate(_plans.length, (idx) {
                final p = _plans[idx];
                final pDays = p.weightedAverageDays.round();
                final p1Days = p1.weightedAverageDays.round();
                final diffDays = pDays - p1Days;

                return DataRow(
                  cells: [
                    DataCell(Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(Formatters.formatCurrency(p.totalAmount, symbol: p.targetCurrency), style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(p.totalAmount > 0 ? Formatters.formatDate(p.weightedAverageDate) : '-')),
                    DataCell(Text(p.totalAmount > 0 ? '$pDays Gün' : '-')),
                    DataCell(
                      idx == 0
                          ? const Text('BAZ PLAN', style: TextStyle(color: AppColors.primaryBlue, fontWeight: FontWeight.bold, fontSize: 11))
                          : Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: diffDays > 0 ? AppColors.dangerRed.withOpacity(0.2) : AppColors.successGreen.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                diffDays > 0 ? '+$diffDays Gün Daha Uzun' : (diffDays < 0 ? '$diffDays Gün Daha Erken' : 'Aynı Vade'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: diffDays > 0 ? AppColors.dangerRed : (diffDays < 0 ? AppColors.successGreen : Colors.white),
                                ),
                              ),
                            ),
                    ),
                    DataCell(
                      Text(
                        p.totalTermInterest > 0 ? Formatters.formatCurrency(p.totalTermInterest, symbol: p.targetCurrency) : '-',
                        style: TextStyle(
                          color: p.totalTermInterest > 0 ? AppColors.warningOrange : AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: 12),

          // Ticari Yorumlama Özeti
          if (_plans.length >= 2) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Finansal Değerlendirme & Özet:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 6),
                  ...List.generate(_plans.length - 1, (i) {
                    final altPlan = _plans[i + 1];
                    final diffDays = altPlan.weightedAverageDays.round() - p1.weightedAverageDays.round();
                    final interestDiff = altPlan.totalTermInterest - p1.totalTermInterest;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• ${altPlan.name}, ${p1.name}\'e göre ${diffDays.abs()} gün ${diffDays >= 0 ? "daha geç tahsil edilmektedir." : "daha erken tahsil edilmektedir."}'
                        '${interestDiff != 0 ? " Bu vadeli gecikmenin finansman farkı maliyeti: ${Formatters.formatCurrency(interestDiff.abs(), symbol: altPlan.targetCurrency)}." : ""}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
