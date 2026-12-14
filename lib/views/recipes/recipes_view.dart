import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../models/recipe_model.dart';
import '../../services/database_service.dart';
import '../../services/cost_calculator_service.dart';
import '../../services/pdf_service.dart';
import '../../models/tds_templates_model.dart';

class RecipesView extends StatefulWidget {
  const RecipesView({super.key});

  @override
  State<RecipesView> createState() => _RecipesViewState();
}

class _RecipesViewState extends State<RecipesView> {
  RecipeModel? _selectedRecipe;

  // Filtreler
  String _searchQuery = '';
  String _customerFilter = 'Tümü';
  String _shoreMinInput = '';
  String _shoreMaxInput = '';
  String _densityMinInput = '';
  String _densityMaxInput = '';

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;

    return ListenableBuilder(
      listenable: db,
      builder: (context, _) {
        final filteredRecipes = db.recipes.where((r) {
          // Arama
          final matchesSearch = r.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              r.recipeId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              r.properties.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              r.customerName.toLowerCase().contains(_searchQuery.toLowerCase());

          // Müşteri
          final matchesCustomer = _customerFilter == 'Tümü' || r.customerName.toLowerCase() == _customerFilter.toLowerCase();

          // Shore aralığı (El ile yazılan)
          final shoreNum = Formatters.parseDouble(r.measuredShore.replaceAll(RegExp(r'[^0-9.,]'), ''));
          final minS = _shoreMinInput.isNotEmpty ? Formatters.parseDouble(_shoreMinInput) : 0.0;
          final maxS = _shoreMaxInput.isNotEmpty ? Formatters.parseDouble(_shoreMaxInput) : 999.0;
          final matchesShore = (_shoreMinInput.isEmpty && _shoreMaxInput.isEmpty) || (shoreNum >= minS && shoreNum <= maxS);

          // Yoğunluk aralığı (El ile yazılan)
          final densNum = r.measuredDensity;
          final minD = _densityMinInput.isNotEmpty ? Formatters.parseDouble(_densityMinInput) : 0.0;
          final maxD = _densityMaxInput.isNotEmpty ? Formatters.parseDouble(_densityMaxInput) : 999.0;
          final matchesDensity = (_densityMinInput.isEmpty && _densityMaxInput.isEmpty) || (densNum >= minD && densNum <= maxD);

          return matchesSearch && matchesCustomer && matchesShore && matchesDensity;
        }).toList();

        final isMobile = MediaQuery.of(context).size.width < 900;
        final currentRecipe = _selectedRecipe ?? (!isMobile && filteredRecipes.isNotEmpty ? filteredRecipes.first : null);

        // Canlı Maliyet Hesabı
        final unitCost = currentRecipe != null
            ? CostCalculatorService.calculateRecipeUnitCost(
                recipe: currentRecipe,
                materials: db.rawMaterials,
              )
            : 0.0;

        return Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header & Action
              if (isMobile)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'REÇETE VE FORMÜLASYON',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        AppButton(
                          text: '+ Yeni Reçete',
                          icon: Icons.science,
                          variant: ButtonVariant.primary,
                          onPressed: () => _showRecipeFormDialog(context, db),
                        ),
                      ],
                    ),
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
                          'REÇETE VE FORMÜLASYON KATALOĞU',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Müşteri Reçeteleri, Özellikler (Yağ/Soğuk Dayanımı), El ile Shore & Yoğunluk, TDS ve Hammadde Bileşenleri',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        AppButton(
                          text: '⚙️ Özellik Şablonları',
                          icon: Icons.tune,
                          variant: ButtonVariant.ghost,
                          onPressed: () => _showManagePropertyTemplatesDialog(context, db),
                        ),
                        const SizedBox(width: 8),
                        AppButton(
                          text: '+ Yeni Reçete Oluştur',
                          icon: Icons.science,
                          variant: ButtonVariant.primary,
                          onPressed: () => _showRecipeFormDialog(context, db),
                        ),
                      ],
                    ),
                  ],
                ),
              const SizedBox(height: 14),

              // Gelişmiş Arama & Filtre Paneli
              DarkCard(
                padding: const EdgeInsets.all(12),
                child: isMobile
                    ? Column(
                        children: [
                          TextField(
                            decoration: const InputDecoration(
                              hintText: 'Reçete adı, özellik, kod ara...',
                              prefixIcon: Icon(Icons.search, size: 18),
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                            onChanged: (val) => setState(() => _searchQuery = val),
                          ),
                          const SizedBox(height: 8),
                          _buildCustomerSelectorButton(context, db),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  decoration: const InputDecoration(
                                    hintText: 'Min Shore',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                  ),
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  onChanged: (val) => setState(() => _shoreMinInput = val),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  decoration: const InputDecoration(
                                    hintText: 'Max Shore',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                  ),
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  onChanged: (val) => setState(() => _shoreMaxInput = val),
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  decoration: const InputDecoration(
                                    hintText: 'Reçete adı, özellik (örn: Yağ dayanımı, soğuk), kod ara...',
                                    prefixIcon: Icon(Icons.search, size: 18),
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  ),
                                  onChanged: (val) => setState(() => _searchQuery = val),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Müşteri Arama ve Filtresi
                              Expanded(
                                child: _buildCustomerSelectorButton(context, db),
                              ),
                              const SizedBox(width: 10),
                              // Shore El İle Arama
                              SizedBox(
                                width: 170,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        decoration: const InputDecoration(
                                          hintText: 'Min Shore',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                        ),
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        onChanged: (val) => setState(() => _shoreMinInput = val),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: TextField(
                                        decoration: const InputDecoration(
                                          hintText: 'Max Shore',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                        ),
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        onChanged: (val) => setState(() => _shoreMaxInput = val),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              // Yoğunluk El İle Arama
                              SizedBox(
                                width: 170,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        decoration: const InputDecoration(
                                          hintText: 'Min Yoğ',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                        ),
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        onChanged: (val) => setState(() => _densityMinInput = val),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: TextField(
                                        decoration: const InputDecoration(
                                          hintText: 'Max Yoğ',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                        ),
                                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                        onChanged: (val) => setState(() => _densityMaxInput = val),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 8),

              // Reçete Kataloğu Alt Bilgi & Filtre Barı
              _buildBottomStatusBar(db, filteredRecipes.length, db.recipes.length),
              const SizedBox(height: 10),

              Expanded(
                child: isMobile
                    ? (currentRecipe != null
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  TextButton.icon(
                                    icon: const Icon(Icons.arrow_back, size: 16),
                                    label: const Text('← Reçete Listesine Dön', style: TextStyle(fontSize: 12, color: AppColors.accentCyan)),
                                    onPressed: () => setState(() => _selectedRecipe = null),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Expanded(
                                child: _buildRecipeDetailView(currentRecipe, unitCost, db, isMobile: true),
                              ),
                            ],
                          )
                        : DarkCard(
                            padding: EdgeInsets.zero,
                            child: filteredRecipes.isEmpty
                                ? const Center(
                                    child: Padding(
                                      padding: EdgeInsets.all(24),
                                      child: Text('Kriterlere uygun reçete bulunamadı.', style: TextStyle(color: AppColors.textMuted)),
                                    ),
                                  )
                                : ListView.separated(
                                    itemCount: filteredRecipes.length,
                                    separatorBuilder: (_, __) => const Divider(height: 1),
                                    itemBuilder: (ctx, i) {
                                      final r = filteredRecipes[i];
                                      final cost = CostCalculatorService.calculateRecipeUnitCost(
                                        recipe: r,
                                        materials: db.rawMaterials,
                                      );

                                      return ListTile(
                                        onTap: () => setState(() => _selectedRecipe = r),
                                        title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        subtitle: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Müşteri: ${r.customerName} • ${r.measuredShore}',
                                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                            ),
                                            if (r.properties.isNotEmpty)
                                              Text(
                                                r.properties,
                                                style: const TextStyle(fontSize: 10, color: AppColors.accentCyan),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                          ],
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              crossAxisAlignment: CrossAxisAlignment.end,
                                              children: [
                                                Text(
                                                  Formatters.formatCurrency(cost, symbol: 'USD/kg'),
                                                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan, fontSize: 12),
                                                ),
                                                const Text('Maliyet', style: TextStyle(fontSize: 9, color: AppColors.textMuted)),
                                              ],
                                            ),
                                            const SizedBox(width: 6),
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
                          // Sol Liste
                          Expanded(
                            flex: 3,
                            child: DarkCard(
                              padding: EdgeInsets.zero,
                              child: filteredRecipes.isEmpty
                                  ? const Center(
                                      child: Padding(
                                        padding: EdgeInsets.all(24),
                                        child: Text('Kriterlere uygun reçete bulunamadı.', style: TextStyle(color: AppColors.textMuted)),
                                      ),
                                    )
                                  : ListView.separated(
                                      itemCount: filteredRecipes.length,
                                      separatorBuilder: (_, __) => const Divider(height: 1),
                                      itemBuilder: (ctx, i) {
                                        final r = filteredRecipes[i];
                                        final isSelected = currentRecipe?.recipeId == r.recipeId;
                                        final cost = CostCalculatorService.calculateRecipeUnitCost(
                                          recipe: r,
                                          materials: db.rawMaterials,
                                        );

                                        return ListTile(
                                          selected: isSelected,
                                          selectedTileColor: AppColors.primaryBlue.withOpacity(0.12),
                                          onTap: () => setState(() => _selectedRecipe = r),
                                          title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                          subtitle: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Müşteri: ${r.customerName} • ${r.measuredShore} • ${r.measuredDensity} g/cm³',
                                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                              ),
                                              if (r.properties.isNotEmpty)
                                                Text(
                                                  'Özellik: ${r.properties}',
                                                  style: const TextStyle(fontSize: 10, color: AppColors.accentCyan),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                            ],
                                          ),
                                          trailing: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Text(
                                                Formatters.formatCurrency(cost, symbol: 'USD/kg'),
                                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan, fontSize: 12),
                                              ),
                                              const Text('Birim Maliyet', style: TextStyle(fontSize: 9, color: AppColors.textMuted)),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ),
                          const SizedBox(width: 16),

                          // Sağ Kolon: Detay, Hammaddeler ve TDS
                          Expanded(
                            flex: 5,
                            child: currentRecipe == null
                                ? const DarkCard(
                                    child: Center(
                                      child: Text('Reçete detayını görüntülemek için soldan bir reçete seçin.',
                                          style: TextStyle(color: AppColors.textMuted)),
                                    ),
                                  )
                                : _buildRecipeDetailView(currentRecipe, unitCost, db, isMobile: false),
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

  Widget _buildRecipeDetailView(RecipeModel r, double unitCost, DatabaseService db, {bool isMobile = false}) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Reçete Künyesi
          DarkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isMobile)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(
                        'Müşteri: ${r.customerName} • Kod: ${r.recipeId}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                      if (r.properties.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.accentCyan.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppColors.accentCyan.withOpacity(0.4)),
                          ),
                          child: Text(
                            'Özellikler: ${r.properties}',
                            style: const TextStyle(fontSize: 11, color: AppColors.accentCyan, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          AppButton(
                            text: 'Düzenle',
                            icon: Icons.edit,
                            variant: ButtonVariant.ghost,
                            height: 32,
                            fontSize: 11,
                            onPressed: () => _showRecipeFormDialog(context, db, existingRecipe: r),
                          ),
                          AppButton(
                            text: 'TDS Belgesi',
                            icon: Icons.picture_as_pdf,
                            variant: ButtonVariant.secondary,
                            height: 32,
                            fontSize: 11,
                            onPressed: () => _showTdsCustomizerDialog(context, db, r),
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
                          Text(r.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          Text(
                            'Müşteri: ${r.customerName} • Kod: ${r.recipeId} • Renk: ${r.color}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          if (r.properties.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.accentCyan.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppColors.accentCyan.withOpacity(0.4)),
                              ),
                              child: Text(
                                'Özellikler: ${r.properties}',
                                style: const TextStyle(fontSize: 11, color: AppColors.accentCyan, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Row(
                        children: [
                          AppButton(
                            text: 'Düzenle',
                            icon: Icons.edit,
                            variant: ButtonVariant.ghost,
                            height: 34,
                            fontSize: 11,
                            onPressed: () => _showRecipeFormDialog(context, db, existingRecipe: r),
                          ),
                          const SizedBox(width: 8),
                          AppButton(
                            text: 'TDS Belgesi Bas',
                            icon: Icons.picture_as_pdf,
                            variant: ButtonVariant.secondary,
                            height: 34,
                            fontSize: 11,
                            onPressed: () => _showTdsCustomizerDialog(context, db, r),
                          ),
                          const SizedBox(width: 8),
                          AppButton(
                            text: 'Reçeteyi Sil',
                            icon: Icons.delete_outline,
                            variant: ButtonVariant.danger,
                            height: 34,
                            fontSize: 11,
                            onPressed: () => _showDeleteRecipeDialog(context, db, r),
                          ),
                        ],
                      ),
                    ],
                  ),
                const Divider(height: 20),

                // Parametre Kartları
                if (isMobile)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildParamPill('Ölçülen Shore', r.measuredShore, AppColors.primaryBlue),
                      _buildParamPill('Ölçülen Yoğunluk', '${r.measuredDensity} g/cm³', AppColors.accentCyan),
                      _buildParamPill('Toplam Reçete KG', '${r.totalBatchKg} kg', AppColors.textPrimary),
                      _buildParamPill('Hammadde Maliyeti', Formatters.formatCurrency(unitCost, symbol: 'USD/kg'), AppColors.successGreen),
                    ],
                  )
                else
                  Row(
                    children: [
                      _buildParamPill('Ölçülen Shore', r.measuredShore, AppColors.primaryBlue),
                      const SizedBox(width: 10),
                      _buildParamPill('Ölçülen Yoğunluk', '${r.measuredDensity} g/cm³', AppColors.accentCyan),
                      const SizedBox(width: 10),
                      _buildParamPill('Toplam Reçete KG', '${r.totalBatchKg} kg', AppColors.textPrimary),
                      const SizedBox(width: 10),
                      _buildParamPill('Hammadde Maliyeti', Formatters.formatCurrency(unitCost, symbol: 'USD/kg'), AppColors.successGreen),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Hammadde Bileşenleri Tablosu
          DarkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('FORMÜLASYON BİLEŞENLERİ & KG ORANLARI',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                    Text('1 Batch / Parti Formülü', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                  ],
                ),
                const Divider(height: 16),
                if (r.items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Bu reçeteye henüz hammadde bileşeni eklenmemiş.', style: TextStyle(color: AppColors.textMuted)),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                    columns: const [
                      DataColumn(label: Text('HAMMADDE')),
                      DataColumn(label: Text('KOD')),
                      DataColumn(label: Text('MİKTAR (KG)')),
                      DataColumn(label: Text('ORAN (%)')),
                    ],
                    rows: r.items.map((it) {
                      final pct = r.totalBatchKg > 0 ? (it.amountKg / r.totalBatchKg) * 100.0 : 0.0;
                      return DataRow(
                        cells: [
                          DataCell(Text(it.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(Text(it.materialId, style: const TextStyle(color: AppColors.textMuted))),
                          DataCell(Text(Formatters.formatRecipeAmount(it.amountKg), style: const TextStyle(fontWeight: FontWeight.w600))),
                          DataCell(Text(Formatters.formatPercent(pct), style: const TextStyle(color: AppColors.accentCyan))),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // TDS Teknik Spekt Değerleri (El ile girilen)
          DarkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.verified, size: 16, color: AppColors.successGreen),
                    SizedBox(width: 8),
                    Text('TEKNİK BİLGİ FORMU (TDS) DEĞERLERİ',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  ],
                ),
                const Divider(height: 16),
                if (isMobile)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildParamPill('Çekme Mukavemeti', '${r.tdsSpecs.tensileStrengthMpa} MPa', AppColors.textPrimary),
                      _buildParamPill('Kopma Uzaması', '%${r.tdsSpecs.elongationAtBreakPct}', AppColors.textPrimary),
                      _buildParamPill('Shore Sertliği', r.tdsSpecs.shoreHardness, AppColors.textPrimary),
                      _buildParamPill('Yoğunluk', '${r.tdsSpecs.density} g/cm³', AppColors.textPrimary),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(child: _buildParamPill('Çekme Mukavemeti', '${r.tdsSpecs.tensileStrengthMpa} MPa', AppColors.textPrimary)),
                      const SizedBox(width: 10),
                      Expanded(child: _buildParamPill('Kopma Uzaması', '%${r.tdsSpecs.elongationAtBreakPct}', AppColors.textPrimary)),
                      const SizedBox(width: 10),
                      Expanded(child: _buildParamPill('Shore Sertliği', r.tdsSpecs.shoreHardness, AppColors.textPrimary)),
                      const SizedBox(width: 10),
                      Expanded(child: _buildParamPill('Yoğunluk', '${r.tdsSpecs.density} g/cm³', AppColors.textPrimary)),
                    ],
                  ),
                if (r.tdsSpecs.notes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('TDS Notları: ${r.tdsSpecs.notes}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildParamPill(String title, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF131D2E),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
          const SizedBox(height: 2),
          Text(val, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  // Reçetedeki Hammadde KG Miktarını Doğrudan Düzenleme Modalı
  void _showEditIngredientAmountDialog(BuildContext context, RecipeItem it, Function(double newAmount) onSave) {
    final ctrl = TextEditingController(text: it.amountKg.toString().replaceAll(RegExp(r'\.0$'), ''));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('${it.name} Miktarını Düzenle'),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Yeni KG miktarını giriniz (örn: 0.002 veya 25.5):',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 12),
              TextFormField(
                controller: ctrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Miktar (KG) *',
                  suffixText: 'KG',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onFieldSubmitted: (val) {
                  final newAmt = Formatters.parseDouble(val, -1.0);
                  if (newAmt >= 0) {
                    onSave(newAmt);
                    Navigator.pop(ctx);
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () {
              final newAmt = Formatters.parseDouble(ctrl.text, -1.0);
              if (newAmt >= 0) {
                onSave(newAmt);
                Navigator.pop(ctx);
              }
            },
            child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Yeni Reçete Oluşturma ve Düzenleme Modalı (Dinamik Hammadde ve Manuel TDS Girişli)
  void _showRecipeFormDialog(BuildContext context, DatabaseService db, {RecipeModel? existingRecipe}) {
    final formKey = GlobalKey<FormState>();
    final isEditing = existingRecipe != null;

    final idCtrl = TextEditingController(
      text: existingRecipe?.recipeId ?? 'REC-${(db.recipes.length + 1).toString().padLeft(3, "0")}',
    );
    final nameCtrl = TextEditingController(text: existingRecipe?.name ?? '');
    final customerCtrl = TextEditingController(text: existingRecipe?.customerName ?? '');
    final propertiesCtrl = TextEditingController(text: existingRecipe?.properties ?? '');
    final shoreCtrl = TextEditingController(text: existingRecipe?.measuredShore ?? '');
    final densityCtrl = TextEditingController(text: existingRecipe != null ? existingRecipe.measuredDensity.toString() : '');
    final colorCtrl = TextEditingController(text: existingRecipe?.color ?? '');

    // TDS Değerleri (Yeni reçetede boş başlar)
    final tensileCtrl = TextEditingController(text: existingRecipe != null ? existingRecipe.tdsSpecs.tensileStrengthMpa.toString() : '');
    final elongationCtrl = TextEditingController(text: existingRecipe != null ? existingRecipe.tdsSpecs.elongationAtBreakPct.toString() : '');
    final tdsNotesCtrl = TextEditingController(text: existingRecipe?.tdsSpecs.notes ?? '');

    // Formülasyon Hammadde Kalemleri (Dinamik)
    final itemsList = List<RecipeItem>.from(existingRecipe?.items ?? []);

    // Şablon Özellik Havuzu (db.recipePropertyTemplates)

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isMobile = MediaQuery.of(context).size.width < 750;
          final totalKg = itemsList.fold<double>(0.0, (sum, it) => sum + it.amountKg);

          return AlertDialog(
            backgroundColor: AppColors.surface,
            insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 40, vertical: 20),
            title: Text(isEditing ? '${existingRecipe.name} Reçetesini Düzenle' : 'Yeni Reçete Formülasyonu Tanımla'),
            content: SizedBox(
              width: isMobile ? MediaQuery.of(context).size.width : 740,
              height: 640,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Temel Bilgiler
                      if (isMobile) ...[
                        TextFormField(
                          controller: idCtrl,
                          decoration: const InputDecoration(labelText: 'Reçete Kodu * (Otomatik)'),
                          validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(labelText: 'Reçete / Ürün Adı *'),
                          validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: customerCtrl,
                          decoration: InputDecoration(
                            labelText: 'Müşteri İsmi / Özel Cari',
                            hintText: 'Genel / Standart veya Carilerden Seçin',
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.people_outline, color: AppColors.accentCyan),
                              tooltip: 'Carilerden 1 veya Daha Fazla Seç',
                              onPressed: () {
                                _showCustomerMultiSelectDialog(context, db, customerCtrl.text, (selected) {
                                  setDialogState(() {
                                    customerCtrl.text = selected;
                                  });
                                });
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: colorCtrl,
                          decoration: const InputDecoration(labelText: 'Renk / RAL Kodu'),
                        ),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: idCtrl,
                                decoration: const InputDecoration(labelText: 'Reçete Kodu * (Otomatik)'),
                                validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: nameCtrl,
                                decoration: const InputDecoration(labelText: 'Reçete / Ürün Adı *'),
                                validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: customerCtrl,
                                decoration: InputDecoration(
                                  labelText: 'Müşteri İsmi / Özel Cari',
                                  hintText: 'Genel / Standart veya Carilerden Seçin',
                                  suffixIcon: IconButton(
                                    icon: const Icon(Icons.people_outline, color: AppColors.accentCyan),
                                    tooltip: 'Carilerden 1 veya Daha Fazla Seç',
                                    onPressed: () {
                                      _showCustomerMultiSelectDialog(context, db, customerCtrl.text, (selected) {
                                        setDialogState(() {
                                          customerCtrl.text = selected;
                                        });
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: colorCtrl,
                                decoration: const InputDecoration(labelText: 'Renk / RAL Kodu'),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),

                      // Reçete Özellikleri ve Şablon Seçici
                      TextFormField(
                        controller: propertiesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Reçete Özellikleri (Yağ dayanımı, soğuk dayanımı, UV vb.)',
                          hintText: 'Şablonlardan seçin veya serbestçe yazın',
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          ...db.recipePropertyTemplates.map((tpl) {
                            final isIncluded = propertiesCtrl.text.toLowerCase().contains(tpl.toLowerCase());
                            return ActionChip(
                              label: Text(
                                tpl,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isIncluded ? AppColors.accentCyan : AppColors.textSecondary,
                                  fontWeight: isIncluded ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                              backgroundColor: isIncluded ? AppColors.primaryBlue.withOpacity(0.25) : AppColors.surfaceElevated,
                              side: BorderSide(
                                color: isIncluded ? AppColors.primaryBlue : AppColors.border,
                                width: 1,
                              ),
                              onPressed: () {
                                setDialogState(() {
                                  if (isIncluded) {
                                    // Çıkar
                                    final parts = propertiesCtrl.text.split(',').map((s) => s.trim()).where((s) => s.toLowerCase() != tpl.toLowerCase()).toList();
                                    propertiesCtrl.text = parts.join(', ');
                                  } else {
                                    // Ekle
                                    final current = propertiesCtrl.text.trim();
                                    if (current.isEmpty) {
                                      propertiesCtrl.text = tpl;
                                    } else {
                                      propertiesCtrl.text = '$current, $tpl';
                                    }
                                  }
                                });
                              },
                            );
                          }),
                          ActionChip(
                            avatar: const Icon(Icons.tune, size: 13, color: AppColors.accentCyan),
                            label: const Text('Şablonları Yönet', style: TextStyle(fontSize: 11, color: AppColors.accentCyan)),
                            backgroundColor: AppColors.surfaceElevated,
                            side: const BorderSide(color: AppColors.accentCyan, width: 0.8),
                            onPressed: () async {
                              await _showManagePropertyTemplatesDialog(context, db);
                              setDialogState(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (isMobile) ...[
                        TextFormField(
                          controller: shoreCtrl,
                          decoration: const InputDecoration(labelText: 'Shore Sertlik (El ile örn: 75A, 55D) *'),
                          validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: densityCtrl,
                          decoration: const InputDecoration(labelText: 'Yoğunluk (g/cm³ - El ile örn: 1.42) *'),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                        ),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: shoreCtrl,
                                decoration: const InputDecoration(labelText: 'Shore Sertlik (El ile örn: 75A, 55D) *'),
                                validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: densityCtrl,
                                decoration: const InputDecoration(labelText: 'Yoğunluk (g/cm³ - El ile örn: 1.42) *'),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Divider(height: 24),

                      // Dinamik Hammadde Bileşenleri Ekleme Tablosu
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text('HAMMADDE VE KG BİLEŞENLERİ (Toplam: ${Formatters.formatRecipeAmount(totalKg)})',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                          ),
                          AppButton(
                            text: '+ Hammadde Ekle',
                            icon: Icons.add,
                            variant: ButtonVariant.ghost,
                            height: 30,
                            fontSize: 11,
                            onPressed: () {
                              if (db.rawMaterials.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Önce Hammadde Stok sayfasından hammadde kartı açınız.')),
                                );
                                return;
                              }
                              _showAddIngredientModal(context, db, (newItem) {
                                setDialogState(() => itemsList.add(newItem));
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (itemsList.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131D2E),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Center(
                            child: Text(
                              'Henüz hammadde bileşeni eklenmedi. Yukarıdaki "+ Hammadde Ekle" butonuna basarak reçeteye hammadde ve kg ekleyin.',
                              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: itemsList.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 4),
                          itemBuilder: (ctx, idx) {
                            final it = itemsList[idx];
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF131D2E),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(it.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                        Text('Kod: ${it.materialId}', style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
                                      ],
                                    ),
                                  ),
                                  // Doğrudan KG Düzenleme Butonu / Kutusu
                                  InkWell(
                                    onTap: () => _showEditIngredientAmountDialog(context, it, (newAmt) {
                                      setDialogState(() {
                                        itemsList[idx] = it.copyWith(amountKg: newAmt);
                                      });
                                    }),
                                    borderRadius: BorderRadius.circular(4),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceElevated,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: AppColors.accentCyan.withOpacity(0.5)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            Formatters.formatRecipeAmount(it.amountKg),
                                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan, fontSize: 12),
                                          ),
                                          const SizedBox(width: 6),
                                          const Icon(Icons.edit, size: 14, color: AppColors.accentCyan),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.dangerRed),
                                    tooltip: 'Bileşeni Çıkar',
                                    onPressed: () => setDialogState(() => itemsList.removeAt(idx)),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      const Divider(height: 24),

                      // Manuel TDS Değerleri Girişi
                      const Text('TDS (TEKNİK BİLGİ FORMU) EL İLE GİRİŞİ',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.successGreen)),
                      const SizedBox(height: 8),
                      if (isMobile) ...[
                        TextFormField(
                          controller: tensileCtrl,
                          decoration: const InputDecoration(labelText: 'Çekme Mukavemeti (MPa)'),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: elongationCtrl,
                          decoration: const InputDecoration(labelText: 'Kopma Uzaması (%)'),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: tensileCtrl,
                                decoration: const InputDecoration(labelText: 'Çekme Mukavemeti (MPa)'),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: elongationCtrl,
                                decoration: const InputDecoration(labelText: 'Kopma Uzaması (%)'),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: tdsNotesCtrl,
                        decoration: const InputDecoration(labelText: 'TDS Açıklama ve Notları'),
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
                    final custText = customerCtrl.text.trim();
                    final finalCustomer = custText.isNotEmpty ? custText : 'Genel / Standart';

                    final newRecipe = RecipeModel(
                      recipeId: idCtrl.text.trim(),
                      name: nameCtrl.text.trim(),
                      customerName: finalCustomer,
                      properties: propertiesCtrl.text.trim(),
                      color: colorCtrl.text.trim(),
                      measuredShore: shoreCtrl.text.trim(),
                      measuredDensity: Formatters.parseDouble(densityCtrl.text.trim(), 1.40),
                      totalBatchKg: totalKg > 0 ? totalKg : 100.0,
                      items: itemsList,
                      tdsSpecs: TdsSpecs(
                        tensileStrengthMpa: Formatters.parseDouble(tensileCtrl.text.trim(), 16.0),
                        elongationAtBreakPct: Formatters.parseDouble(elongationCtrl.text.trim(), 300.0),
                        shoreHardness: shoreCtrl.text.trim(),
                        density: Formatters.parseDouble(densityCtrl.text.trim(), 1.40),
                        notes: tdsNotesCtrl.text.trim(),
                      ),
                    );

                    db.addRecipe(newRecipe);
                    setState(() => _selectedRecipe = newRecipe);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${newRecipe.name} reçetesi başarıyla kaydedildi!')),
                    );
                  }
                },
                child: const Text('Reçeteyi Kaydet', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  // Müşteri Çoklu Seçim Penceresi (Genel/Standart veya Birden Fazla Cari Seçimi)
  void _showCustomerMultiSelectDialog(
    BuildContext context,
    DatabaseService db,
    String currentVal,
    Function(String) onSelected,
  ) {
    String search = '';
    final currentSelected = currentVal.split(',').map((s) => s.trim().toLowerCase()).toSet();
    final selectedSet = <String>{};

    for (final c in db.customers) {
      if (currentSelected.contains(c.name.toLowerCase())) {
        selectedSet.add(c.name);
      }
    }
    bool isGeneral = currentVal.trim().isEmpty || currentVal.toLowerCase() == 'genel / standart';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          final filtered = db.customers.where((c) {
            return c.name.toLowerCase().contains(search.toLowerCase()) ||
                c.customerId.toLowerCase().contains(search.toLowerCase());
          }).toList();

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Row(
              children: [
                Icon(Icons.people_alt, color: AppColors.accentCyan),
                SizedBox(width: 8),
                Text('Reçete Müşteri / Cari Seçimi'),
              ],
            ),
            content: SizedBox(
              width: 480,
              height: 480,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Genel / Standart Seçeneği
                  CheckboxListTile(
                    title: const Text('Genel / Standart (Tüm Müşteriler İçin)', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Herhangi bir cariye özel kısıtlama olmaz', style: TextStyle(fontSize: 11)),
                    value: isGeneral,
                    activeColor: AppColors.accentCyan,
                    onChanged: (val) {
                      setDlgState(() {
                        isGeneral = val ?? false;
                        if (isGeneral) selectedSet.clear();
                      });
                    },
                  ),
                  const Divider(height: 16),

                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Cari ara...',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                    onChanged: (val) => setDlgState(() => search = val),
                  ),
                  const SizedBox(height: 8),

                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('Kayıtlı cari bulunamadı.', style: TextStyle(color: AppColors.textMuted)))
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (ctx, i) {
                              final c = filtered[i];
                              final isChecked = selectedSet.contains(c.name);
                              return CheckboxListTile(
                                title: Text(c.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                subtitle: Text('${c.customerId} • ${c.countryType == "YURT_DISI" ? "İhracat" : "Yurt İçi"}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                                value: isChecked,
                                activeColor: AppColors.primaryBlue,
                                onChanged: (val) {
                                  setDlgState(() {
                                    if (val == true) {
                                      selectedSet.add(c.name);
                                      isGeneral = false;
                                    } else {
                                      selectedSet.remove(c.name);
                                    }
                                  });
                                },
                              );
                            },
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
                  if (isGeneral || selectedSet.isEmpty) {
                    onSelected('Genel / Standart');
                  } else {
                    onSelected(selectedSet.join(', '));
                  }
                  Navigator.pop(ctx);
                },
                child: const Text('Seçimi Uygula', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  // Kapsamlı Hammadde Ekleme Modalı (Arama, Kategori Filtresi, Menşei & Özellikler)
  void _showAddIngredientModal(BuildContext context, DatabaseService db, Function(RecipeItem) onAdd) {
    String selectedMatId = db.rawMaterials.first.materialId;
    final amountCtrl = TextEditingController(text: '50,0');
    String searchFilter = '';
    String selectedCategory = 'ALL';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final filteredMaterials = db.rawMaterials.where((m) {
            final matchesCat = selectedCategory == 'ALL' || m.category == selectedCategory;
            final matchesSearch = m.name.toLowerCase().contains(searchFilter.toLowerCase()) ||
                m.materialId.toLowerCase().contains(searchFilter.toLowerCase()) ||
                m.brand.toLowerCase().contains(searchFilter.toLowerCase());
            return matchesCat && matchesSearch;
          }).toList();

          final selectedMat = db.rawMaterials.firstWhere(
            (m) => m.materialId == selectedMatId,
            orElse: () => db.rawMaterials.first,
          );

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Row(
              children: [
                Icon(Icons.science, color: AppColors.accentCyan),
                SizedBox(width: 8),
                Text('Reçeteye Hammadde Ekle'),
              ],
            ),
            content: SizedBox(
              width: 680,
              height: 540,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Arama ve Kategori Filtresi
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: const InputDecoration(
                            hintText: 'Hammadde adı, kod veya menşei ara...',
                            prefixIcon: Icon(Icons.search, size: 18),
                            isDense: true,
                          ),
                          onChanged: (val) => setDialogState(() => searchFilter = val),
                        ),
                      ),
                      const SizedBox(width: 10),
                      DropdownButton<String>(
                        value: selectedCategory,
                        dropdownColor: AppColors.surfaceElevated,
                        items: const [
                          DropdownMenuItem(value: 'ALL', child: Text('Tüm Kategoriler', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'PVC_RESIN', child: Text('PVC Reçine', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'PLASTICIZER', child: Text('Plastifiyan (DOTP/DOP)', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'STABILIZER', child: Text('Stabilizatör', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'FILLER', child: Text('Dolgu (Kalsit)', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'PIGMENT', child: Text('Boya / Masterbatch', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'ADDITIVE', child: Text('Katkı / Yağlayıcı', style: TextStyle(fontSize: 12))),
                        ],
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedCategory = val);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Hammadde Listesi
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: filteredMaterials.isEmpty
                          ? const Center(child: Text('Kriterlere uygun hammadde bulunamadı.', style: TextStyle(color: AppColors.textMuted)))
                          : ListView.separated(
                              itemCount: filteredMaterials.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (ctx, i) {
                                final mat = filteredMaterials[i];
                                final isSelected = mat.materialId == selectedMatId;

                                return ListTile(
                                  selected: isSelected,
                                  selectedTileColor: AppColors.primaryBlue.withOpacity(0.15),
                                  onTap: () => setDialogState(() => selectedMatId = mat.materialId),
                                  leading: CircleAvatar(
                                    backgroundColor: isSelected ? AppColors.accentCyan : AppColors.surfaceElevated,
                                    child: Icon(Icons.biotech, size: 16, color: isSelected ? Colors.black : AppColors.textSecondary),
                                  ),
                                  title: Text(mat.name, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, fontSize: 13)),
                                  subtitle: Text(
                                    '${mat.materialId} • Menşei/Marka: ${mat.brand.isNotEmpty ? mat.brand : "Standart"} • Kategori: ${mat.category}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${mat.currentMarketPrice.toStringAsFixed(2)} ${mat.currency}/kg',
                                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accentCyan, fontSize: 12),
                                      ),
                                      Text('Stok: ${Formatters.formatKg(mat.stock.physicalKg)}',
                                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Seçilen Hammaddenin Detay Bilgi Kartı
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.primaryBlue.withOpacity(0.4)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Seçili Hammadde: ${selectedMat.name} (${selectedMat.materialId})',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textPrimary)),
                              const SizedBox(height: 2),
                              Text('Menşei: ${selectedMat.brand.isNotEmpty ? selectedMat.brand : "Belirtilmemiş"} • Yoğunluk: ${selectedMat.density} g/cm³ • Fiyat: ${selectedMat.currentMarketPrice} ${selectedMat.currency}/kg',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 140,
                          child: TextField(
                            controller: amountCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Miktar (KG) *',
                              hintText: 'örn: 50,0 veya 0,002',
                              isDense: true,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('İptal')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.successGreen),
                onPressed: () {
                  final kg = Formatters.parseDouble(amountCtrl.text.trim());
                  if (kg > 0) {
                    onAdd(RecipeItem(materialId: selectedMat.materialId, name: selectedMat.name, amountKg: kg));
                    Navigator.pop(ctx);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Lütfen 0 dan büyük geçerli bir miktar (kg) giriniz.')),
                    );
                  }
                },
                child: const Text('Reçeteye Ekle', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCustomerSelectorButton(BuildContext context, DatabaseService db) {
    final isFiltered = _customerFilter != 'Tümü';
    return InkWell(
      onTap: () => _showCustomerSelectDialog(context, db),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isFiltered ? AppColors.accentCyan : AppColors.border,
            width: isFiltered ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.business, size: 16, color: isFiltered ? AppColors.accentCyan : AppColors.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isFiltered ? _customerFilter : 'Müşteri Filtrele (Tümü)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isFiltered ? FontWeight.bold : FontWeight.normal,
                  color: isFiltered ? Colors.white : AppColors.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isFiltered)
              GestureDetector(
                onTap: () => setState(() => _customerFilter = 'Tümü'),
                child: const Padding(
                  padding: EdgeInsets.all(4.0),
                  child: Icon(Icons.close, size: 14, color: AppColors.textMuted),
                ),
              )
            else
              const Icon(Icons.arrow_drop_down, size: 18, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  void _showCustomerSelectDialog(BuildContext context, DatabaseService db) {
    showDialog(
      context: context,
      builder: (ctx) {
        String query = '';
        final customerRecipeCounts = <String, int>{};
        for (final r in db.recipes) {
          customerRecipeCounts[r.customerName] = (customerRecipeCounts[r.customerName] ?? 0) + 1;
        }

        final allCustomerNames = {'Tümü', ...db.customers.map((c) => c.name), ...db.recipes.map((r) => r.customerName)}
            .toList()
          ..sort((a, b) {
            if (a == 'Tümü') return -1;
            if (b == 'Tümü') return 1;
            return a.compareTo(b);
          });

        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final filteredList = allCustomerNames.where((c) {
              if (query.isEmpty) return true;
              return c.toLowerCase().contains(query.toLowerCase());
            }).toList();

            return AlertDialog(
              backgroundColor: const Color(0xFF1E293B),
              title: Row(
                children: [
                  const Icon(Icons.business, color: AppColors.accentCyan, size: 22),
                  const SizedBox(width: 8),
                  const Text('Müşteri / Cari Seçimi', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20, color: AppColors.textMuted),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              content: SizedBox(
                width: 450,
                height: 480,
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: 'Müşteri / Cari adında ara (${allCustomerNames.length - 1} kayıt)...',
                        prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.accentCyan),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () => setDialogState(() => query = ''),
                              )
                            : null,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      onChanged: (val) => setDialogState(() => query = val),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filteredList.isEmpty
                          ? const Center(
                              child: Text('Aranan kritere uygun müşteri bulunamadı.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                            )
                          : ListView.separated(
                              itemCount: filteredList.length,
                              separatorBuilder: (_, __) => const Divider(color: Color(0xFF334155), height: 1),
                              itemBuilder: (cCtx, i) {
                                final name = filteredList[i];
                                final isSelected = _customerFilter.toLowerCase() == name.toLowerCase();
                                final count = name == 'Tümü' ? db.recipes.length : (customerRecipeCounts[name] ?? 0);

                                return ListTile(
                                  dense: true,
                                  selected: isSelected,
                                  selectedTileColor: AppColors.primaryBlue.withOpacity(0.18),
                                  onTap: () {
                                    setState(() => _customerFilter = name);
                                    Navigator.pop(ctx);
                                  },
                                  leading: Icon(
                                    name == 'Tümü' ? Icons.apps : Icons.business_center,
                                    size: 18,
                                    color: isSelected ? AppColors.accentCyan : AppColors.textMuted,
                                  ),
                                  title: Text(
                                    name == 'Tümü' ? 'Tüm Müşteriler (Filtresiz)' : name,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      color: isSelected ? AppColors.accentCyan : Colors.white,
                                    ),
                                  ),
                                  trailing: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isSelected ? AppColors.accentCyan.withOpacity(0.2) : const Color(0xFF0F172A),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: isSelected ? AppColors.accentCyan : const Color(0xFF334155)),
                                    ),
                                    child: Text(
                                      '$count Reçete',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: isSelected ? AppColors.accentCyan : AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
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

  Widget _buildBottomStatusBar(DatabaseService db, int filteredCount, int totalCount) {
    final hasAnyFilter = _customerFilter != 'Tümü' ||
        _searchQuery.isNotEmpty ||
        _shoreMinInput.isNotEmpty ||
        _shoreMaxInput.isNotEmpty ||
        _densityMinInput.isNotEmpty ||
        _densityMaxInput.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withOpacity(0.6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withOpacity(0.2),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.primaryBlue.withOpacity(0.5)),
            ),
            child: Text(
              '$filteredCount / $totalCount Reçete Listeleniyor',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
            ),
          ),
          if (_customerFilter != 'Tümü')
            Chip(
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.surfaceElevated,
              side: const BorderSide(color: AppColors.accentCyan),
              avatar: const Icon(Icons.business, size: 12, color: AppColors.accentCyan),
              label: Text('Müşteri: $_customerFilter', style: const TextStyle(fontSize: 11, color: Colors.white)),
              deleteIcon: const Icon(Icons.close, size: 12, color: AppColors.textMuted),
              onDeleted: () => setState(() => _customerFilter = 'Tümü'),
            ),
          if (_searchQuery.isNotEmpty)
            Chip(
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.surfaceElevated,
              side: const BorderSide(color: AppColors.primaryBlue),
              avatar: const Icon(Icons.search, size: 12, color: AppColors.primaryBlue),
              label: Text('Arama: "$_searchQuery"', style: const TextStyle(fontSize: 11, color: Colors.white)),
              deleteIcon: const Icon(Icons.close, size: 12, color: AppColors.textMuted),
              onDeleted: () => setState(() => _searchQuery = ''),
            ),
          if (_shoreMinInput.isNotEmpty || _shoreMaxInput.isNotEmpty)
            Chip(
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.surfaceElevated,
              side: const BorderSide(color: AppColors.warningOrange),
              label: Text('Shore: ${_shoreMinInput.isEmpty ? "0" : _shoreMinInput} - ${_shoreMaxInput.isEmpty ? "∞" : _shoreMaxInput}', style: const TextStyle(fontSize: 11, color: Colors.white)),
              deleteIcon: const Icon(Icons.close, size: 12, color: AppColors.textMuted),
              onDeleted: () => setState(() {
                _shoreMinInput = '';
                _shoreMaxInput = '';
              }),
            ),
          if (_densityMinInput.isNotEmpty || _densityMaxInput.isNotEmpty)
            Chip(
              visualDensity: VisualDensity.compact,
              backgroundColor: AppColors.surfaceElevated,
              side: const BorderSide(color: AppColors.warningOrange),
              label: Text('Yoğunluk: ${_densityMinInput.isEmpty ? "0" : _densityMinInput} - ${_densityMaxInput.isEmpty ? "∞" : _densityMaxInput}', style: const TextStyle(fontSize: 11, color: Colors.white)),
              deleteIcon: const Icon(Icons.close, size: 12, color: AppColors.textMuted),
              onDeleted: () => setState(() {
                _densityMinInput = '';
                _densityMaxInput = '';
              }),
            ),
          if (hasAnyFilter)
            TextButton.icon(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 8)),
              icon: const Icon(Icons.filter_alt_off, size: 13, color: AppColors.dangerRed),
              label: const Text('Filtreleri Temizle', style: TextStyle(fontSize: 11, color: AppColors.dangerRed)),
              onPressed: () => setState(() {
                _customerFilter = 'Tümü';
                _searchQuery = '';
                _shoreMinInput = '';
                _shoreMaxInput = '';
                _densityMinInput = '';
                _densityMaxInput = '';
              }),
            ),
        ],
      ),
    );
  }

  // Reçete Silme Dialogu (Aktif Sipariş Kontrolü İle)
  void _showDeleteRecipeDialog(BuildContext context, DatabaseService db, RecipeModel recipe) {
    final activeOrders = db.orders.where((o) {
      final isSameRecipe = o.recipeId == recipe.recipeId || o.recipeName.toLowerCase() == recipe.name.toLowerCase();
      final isActive = o.status == 'PENDING' || o.status == 'IN_PRODUCTION' || o.status == 'PARTIAL_PRODUCED';
      return isSameRecipe && isActive;
    }).toList();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.dangerRed),
            SizedBox(width: 8),
            Text('Reçeteyi Sil'),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${recipe.name} (${recipe.recipeId}) reçetesini sistemden silmek istediğinize emin misiniz?',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 12),
              if (activeOrders.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: AppColors.dangerRed.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.dangerRed),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '⚠️ DİKKAT: Bu reçeteye bağlı ${activeOrders.length} adet devam eden/aktif üretim siparişi bulunmaktadır!',
                        style: const TextStyle(color: AppColors.dangerRed, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'İlgili siparişler: ${activeOrders.map((o) => '${o.orderId} (${o.customerName})').join(', ')}',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              Text(
                'Reçetedeki ${recipe.items.length} hammadde bileşeni ve formül bilgisi kalıcı olarak silinecektir.',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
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
              db.deleteRecipe(recipe.recipeId);
              setState(() {
                if (_selectedRecipe?.recipeId == recipe.recipeId) {
                  _selectedRecipe = null;
                }
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.dangerRed,
                  content: Text('${recipe.name} reçetesi başarıyla silindi.'),
                ),
              );
            },
            child: const Text('Evet, Reçeteyi Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Reçete Özellik Şablonları Yönetimi & Kaskad Düzenleme Dialogu
  Future<void> _showManagePropertyTemplatesDialog(BuildContext context, DatabaseService db) async {
    final addCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final templates = db.recipePropertyTemplates;

          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Row(
              children: [
                Icon(Icons.tune, color: AppColors.accentCyan),
                SizedBox(width: 8),
                Text('Reçete Özellik Şablonları Yönetimi'),
              ],
            ),
            content: SizedBox(
              width: 520,
              height: 460,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Reçetelere hızlıca atanabilecek özellik etiketlerini buradan yönetebilirsiniz. Şablon ismini değiştirdiğinizde, mevcut tüm reçetelerdeki kayıtlar otomatik olarak güncellenir.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),

                  // Yeni Şablon Ekleme
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: addCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Yeni Özellik Şablonu (Örn: Gıdaya Uygun, Halojensiz)...',
                            isDense: true,
                          ),
                          onSubmitted: (val) async {
                            final clean = val.trim();
                            if (clean.isNotEmpty) {
                              await db.addRecipePropertyTemplate(clean);
                              addCtrl.clear();
                              setDialogState(() {});
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Ekle'),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
                        onPressed: () async {
                          final clean = addCtrl.text.trim();
                          if (clean.isNotEmpty) {
                            await db.addRecipePropertyTemplate(clean);
                            addCtrl.clear();
                            setDialogState(() {});
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Liste
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: templates.isEmpty
                          ? const Center(
                              child: Text('Tanımlı özellik şablonu bulunmuyor.', style: TextStyle(color: AppColors.textMuted)),
                            )
                          : ListView.separated(
                              itemCount: templates.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (ctx, idx) {
                                final tpl = templates[idx];
                                return ListTile(
                                  dense: true,
                                  title: Text(tpl, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Düzenle & Kaskad Güncelle
                                      IconButton(
                                        icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.accentCyan),
                                        tooltip: 'Şablonu Düzenle (Mevcut Reçetelere Uygulanır)',
                                        onPressed: () => _showEditTemplateDialog(context, db, tpl, () {
                                          setDialogState(() {});
                                        }),
                                      ),
                                      // Sil
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                        tooltip: 'Şablonu Sil',
                                        onPressed: () async {
                                          await db.deleteRecipePropertyTemplate(tpl);
                                          setDialogState(() {});
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('"$tpl" şablonu silindi.')),
                                            );
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Kapat'),
              ),
            ],
          );
        },
      ),
    );
  }

  // Tekil Şablon Düzenleme Dialogu (Kaskad Güncelleme)
  void _showEditTemplateDialog(BuildContext context, DatabaseService db, String currentTemplate, VoidCallback onUpdated) {
    final editCtrl = TextEditingController(text: currentTemplate);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Özellik Şablonunu Düzenle'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bu şablonu değiştirdiğinizde, sistemdeki mevcut tüm reçetelerdeki karşılığı otomatik olarak güncellenecektir.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: editCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Yeni Şablon İsmi'),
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
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () async {
              final newName = editCtrl.text.trim();
              if (newName.isNotEmpty && newName != currentTemplate) {
                Navigator.pop(ctx);
                final updatedCount = await db.updateRecipePropertyTemplate(
                  currentTemplate,
                  newName,
                );
                onUpdated();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.successGreen,
                      content: Text('"$currentTemplate" şablonu "$newName" olarak güncellendi ($updatedCount reçete yenilendi).'),
                    ),
                  );
                }
              }
            },
            child: const Text('Kaydet ve Reçetelere Uygula', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  /// TDS (Teknik Bilgi Formu) Özelleştirme ve Önizleme Dialogu
  void _showTdsCustomizerDialog(BuildContext context, DatabaseService db, RecipeModel recipe) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _TdsCustomizerDialog(recipe: recipe, db: db),
    );
  }
}

/// TDS Hazırlama, Çoklu Dil, Dinamik Test Standartları ve Önizleme Modalı
class _TdsCustomizerDialog extends StatefulWidget {
  final RecipeModel recipe;
  final DatabaseService db;

  const _TdsCustomizerDialog({
    required this.recipe,
    required this.db,
  });

  @override
  State<_TdsCustomizerDialog> createState() => _TdsCustomizerDialogState();
}

class _TdsRowControllers {
  final TextEditingController propertyCtrl;
  final TextEditingController unitCtrl;
  final TextEditingController valueCtrl;
  final TextEditingController toleranceCtrl;
  final TextEditingController testMethodCtrl;

  _TdsRowControllers({
    required String property,
    required String unit,
    required String value,
    String tolerance = '',
    required String testMethod,
  })  : propertyCtrl = TextEditingController(text: property),
        unitCtrl = TextEditingController(text: unit),
        valueCtrl = TextEditingController(text: value),
        toleranceCtrl = TextEditingController(text: tolerance),
        testMethodCtrl = TextEditingController(text: testMethod);

  void dispose() {
    propertyCtrl.dispose();
    unitCtrl.dispose();
    valueCtrl.dispose();
    toleranceCtrl.dispose();
    testMethodCtrl.dispose();
  }
}

class _TdsCustomizerDialogState extends State<_TdsCustomizerDialog> {
  late String _language;
  late TextEditingController _gradeCtrl;
  late TextEditingController _formCtrl;
  late TextEditingController _colorCtrl;
  late TextEditingController _revCtrl;
  late TextEditingController _overviewCtrl;
  late TextEditingController _complianceCtrl;
  final List<_TdsRowControllers> _rows = [];

  @override
  void initState() {
    super.initState();
    final tds = widget.recipe.tdsSpecs;
    _language = tds.language.isNotEmpty ? tds.language : 'TR_EN';

    _gradeCtrl = TextEditingController(
      text: tds.productGrade.isNotEmpty ? tds.productGrade : 'MEDICAL GRADE PVC',
    );
    _formCtrl = TextEditingController(
      text: tds.physicalForm.isNotEmpty
          ? tds.physicalForm
          : (_language == 'TR' ? 'Granül' : 'Granule'),
    );
    _colorCtrl = TextEditingController(
      text: tds.color.isNotEmpty
          ? tds.color
          : (widget.recipe.color.isNotEmpty ? widget.recipe.color : 'Blue'),
    );
    _revCtrl = TextEditingController(
      text: tds.revision.isNotEmpty ? tds.revision : '01',
    );

    // Başlangıç Ürün Tanımı
    String initOverview = tds.overview;
    if (initOverview.isEmpty) {
      final code = widget.recipe.name.isNotEmpty ? widget.recipe.name : widget.recipe.recipeId;
      if (_language == 'TR') {
        initOverview = '$code, granül formda, ekstrüzyon ve enjeksiyon uygulamaları için özel olarak geliştirilmiş medikal seviye PVC compound ürünüdür. Orijinal teknik bilgi formunda belirtildiği üzere RoHS ve REACH direktiflerine tam uyumludur.';
      } else {
        initOverview = '$code is a medical grade PVC compound in granule form, designed for extrusion and injection applications. RoHS and REACH compliance is stated in the original product technical data sheet.';
      }
    }
    _overviewCtrl = TextEditingController(text: initOverview);

    // Başlangıç Uygunluk ve Notlar
    String initCompliance = tds.complianceNotes;
    if (initCompliance.isEmpty) {
      final code = widget.recipe.name.isNotEmpty ? widget.recipe.name : widget.recipe.recipeId;
      if (_language == 'TR') {
        initCompliance = 'Orijinal $code TDS belgesinde belirtildiği üzere RoHS ve REACH uyumludur.\nİşleme sıcaklıkları ve ek test değerleri müşteri proses şartlarına göre optimize edilebilir.\nBelirtilen değerler ürünün tipik veri değerleridir; nihai uygulama için uygunluk teyit edilmelidir.';
      } else {
        initCompliance = 'RoHS and REACH compliant, as declared in the original $code TDS.\nProcessing temperatures and additional test values are not specified in the source.\nValues shown are product data; suitability for the final application should be verified.';
      }
    }
    _complianceCtrl = TextEditingController(text: initCompliance);

    // Tablo Satırları
    final items = tds.characteristics.isNotEmpty
        ? tds.characteristics
        : TdsSpecs.createDefaultCharacteristics(
            density: widget.recipe.measuredDensity > 0
                ? widget.recipe.measuredDensity
                : widget.recipe.tdsSpecs.density,
            shore: widget.recipe.measuredShore.isNotEmpty
                ? widget.recipe.measuredShore
                : widget.recipe.tdsSpecs.shoreHardness,
            tensileStrength: widget.recipe.tdsSpecs.tensileStrengthMpa,
            elongation: widget.recipe.tdsSpecs.elongationAtBreakPct,
            lang: _language,
          );

    for (final it in items) {
      String val = it.value.trim();
      String tol = '';
      if (val.contains('+/-')) {
        final p = val.split('+/-');
        val = p[0].trim();
        tol = p.length > 1 ? p[1].trim() : '';
      } else if (val.contains('±')) {
        final p = val.split('±');
        val = p[0].trim();
        tol = p.length > 1 ? p[1].trim() : '';
      }
      _rows.add(_TdsRowControllers(
        property: it.property,
        unit: it.unit,
        value: val,
        tolerance: tol,
        testMethod: it.testMethod,
      ));
    }
  }

  @override
  void dispose() {
    _gradeCtrl.dispose();
    _formCtrl.dispose();
    _colorCtrl.dispose();
    _revCtrl.dispose();
    _overviewCtrl.dispose();
    _complianceCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _addRow({
    String property = '',
    String unit = '',
    String value = '',
    String tolerance = '',
    String testMethod = '',
  }) {
    String val = value.trim();
    String tol = tolerance.trim();
    if (tol.isEmpty) {
      if (val.contains('+/-')) {
        final p = val.split('+/-');
        val = p[0].trim();
        tol = p.length > 1 ? p[1].trim() : '';
      } else if (val.contains('±')) {
        final p = val.split('±');
        val = p[0].trim();
        tol = p.length > 1 ? p[1].trim() : '';
      }
    }
    setState(() {
      _rows.add(_TdsRowControllers(
        property: property,
        unit: unit,
        value: val,
        tolerance: tol,
        testMethod: testMethod,
      ));
    });
  }

  void _removeRow(int index) {
    if (index >= 0 && index < _rows.length) {
      setState(() {
        final removed = _rows.removeAt(index);
        removed.dispose();
      });
    }
  }

  List<TdsPropertyItem> _collectPropertyItems() {
    return _rows
        .map((r) {
          final p = r.propertyCtrl.text.trim();
          final u = r.unitCtrl.text.trim();
          final v = r.valueCtrl.text.trim();
          final t = r.toleranceCtrl.text.trim().replaceAll('±', '').replaceAll('+/-', '').trim();
          final m = r.testMethodCtrl.text.trim();

          String finalVal = v;
          if (t.isNotEmpty) {
            if (!v.contains('+/-') && !v.contains('±')) {
              finalVal = '$v +/- $t';
            }
          }
          return TdsPropertyItem(
            property: p,
            unit: u,
            value: finalVal,
            testMethod: m,
          );
        })
        .where((r) => r.property.isNotEmpty)
        .toList();
  }

  TdsSpecs _buildCurrentTdsSpecs() {
    return widget.recipe.tdsSpecs.copyWith(
      productGrade: _gradeCtrl.text.trim(),
      overview: _overviewCtrl.text.trim(),
      physicalForm: _formCtrl.text.trim(),
      color: _colorCtrl.text.trim(),
      characteristics: _collectPropertyItems(),
      complianceNotes: _complianceCtrl.text.trim(),
      revision: _revCtrl.text.trim(),
      language: _language,
    );
  }

  void _saveToRecipe() {
    final updatedTds = _buildCurrentTdsSpecs();
    final updatedRecipe = widget.recipe.copyWith(tdsSpecs: updatedTds);
    widget.db.updateRecipe(updatedRecipe);
  }

  Future<void> _openTemplateSelector(String category, {required bool multiSelect}) async {
    final title = category == 'grade'
        ? 'Ürün Sınıfı Şablonları'
        : (category == 'overview' ? 'Ürün Tanımı (Overview) Şablonları' : 'Uygunluk & Notlar Şablonları');

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _TdsTemplateManagerDialog(
        db: widget.db,
        category: category,
        title: title,
        multiSelect: multiSelect,
        currentLanguage: _language,
        recipeName: widget.recipe.name.isNotEmpty ? widget.recipe.name : widget.recipe.recipeId,
        onApply: (selected) {
          if (selected.isEmpty) return;
          setState(() {
            final productCode = widget.recipe.name.isNotEmpty ? widget.recipe.name : widget.recipe.recipeId;
            if (category == 'grade') {
              _gradeCtrl.text = selected.first.title;
            } else if (category == 'overview') {
              final texts = selected.map((t) {
                var content = t.getContent(_language);
                content = content.replaceAll('{PRODUCT}', productCode).replaceAll('{CODE}', productCode);
                return content;
              }).join('\n\n');
              _overviewCtrl.text = texts;
            } else if (category == 'compliance') {
              final currentText = _complianceCtrl.text.trim();
              final buffer = StringBuffer(currentText);
              for (final item in selected) {
                var note = item.getContent(_language);
                note = note.replaceAll('{PRODUCT}', productCode).replaceAll('{CODE}', productCode);
                if (buffer.isEmpty) {
                  buffer.write(note);
                } else if (!buffer.toString().contains(note)) {
                  buffer.write('\n$note');
                }
              }
              _complianceCtrl.text = buffer.toString();
            }
          });
        },
      ),
    );
  }

  Future<void> _openPdfPreview() async {
    final chars = _collectPropertyItems();
    final pGrade = _gradeCtrl.text.trim();
    final pOverview = _overviewCtrl.text.trim();
    final pForm = _formCtrl.text.trim();
    final pColor = _colorCtrl.text.trim();
    final pCompliance = _complianceCtrl.text.trim();
    final pRev = _revCtrl.text.trim();
    final pLang = _language;

    await PdfService.showPdfViewerDialog(
      context,
      title: 'TDS Belgesi - ${widget.recipe.name}',
      buildPdf: () => PdfService.generateTdsPdf(
        widget.recipe,
        language: pLang,
        productGrade: pGrade,
        overview: pOverview,
        physicalForm: pForm,
        color: pColor,
        characteristics: chars,
        complianceNotes: pCompliance,
        revision: pRev,
      ),
      saveButtonText: 'Reçeteye Kalıcı Kaydet',
      onSave: () {
        _saveToRecipe();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.successGreen,
              content: Text('TDS ayarları reçete kartına başarıyla kaydedildi.'),
            ),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 900;

    return Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: EdgeInsets.all(isMobile ? 8 : 24),
      child: Container(
        width: isMobile ? double.infinity : 980,
        height: isMobile ? double.infinity : 860,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            // 1. Üst Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: const BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.picture_as_pdf, color: AppColors.accentCyan, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TDS (Teknik Bilgi Formu) Hazırlama & Önizleme',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        Text(
                          'Reçete: ${widget.recipe.name} (${widget.recipe.recipeId}) • Müşteri: ${widget.recipe.customerName}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textSecondary),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // 2. Form İçeriği (Kaydırılabilir)
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A. Dil Seçimi & Ürün Bilgileri Kartı
                    DarkCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.language, size: 18, color: AppColors.primaryBlue),
                              const SizedBox(width: 8),
                              const Text(
                                'Çıktı Dili Seçimi:',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              const Spacer(),
                              SegmentedButton<String>(
                                segments: const [
                                  ButtonSegment(
                                    value: 'TR_EN',
                                    label: Text('TR / EN (İki Dilli)', style: TextStyle(fontSize: 11)),
                                  ),
                                  ButtonSegment(
                                    value: 'EN',
                                    label: Text('English (EN)', style: TextStyle(fontSize: 11)),
                                  ),
                                  ButtonSegment(
                                    value: 'TR',
                                    label: Text('Türkçe (TR)', style: TextStyle(fontSize: 11)),
                                  ),
                                ],
                                selected: {_language},
                                onSelectionChanged: (set) {
                                  setState(() {
                                    _language = set.first;
                                    if (_formCtrl.text == 'Granule' && _language == 'TR') {
                                      _formCtrl.text = 'Granül';
                                    } else if (_formCtrl.text == 'Granül' && _language != 'TR') {
                                      _formCtrl.text = 'Granule';
                                    }
                                  });
                                },
                                style: const ButtonStyle(
                                  visualDensity: VisualDensity.compact,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 20),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: _gradeCtrl,
                                  decoration: InputDecoration(
                                    labelText: 'Ürün Sınıfı / Product Grade',
                                    hintText: 'Örn: MEDICAL GRADE PVC',
                                    isDense: true,
                                    suffixIcon: IconButton(
                                      icon: const Icon(Icons.tune, size: 18, color: AppColors.accentCyan),
                                      tooltip: 'Sınıf Şablonlarını Seç & Yönet',
                                      onPressed: () => _openTemplateSelector('grade', multiSelect: false),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: _formCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Fiziksel Form / Form',
                                    hintText: 'Granule / Granül',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: _colorCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Renk / Color',
                                    hintText: 'Blue / Mavi / Natural',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 1,
                                child: TextField(
                                  controller: _revCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Rev. No',
                                    hintText: '01',
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Hızlı Grade Şablon Açma Butonu
                          Row(
                            children: [
                              const Text('Ürün Sınıfı:', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () => _openTemplateSelector('grade', multiSelect: false),
                                borderRadius: BorderRadius.circular(4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: AppColors.accentCyan.withOpacity(0.5)),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.tune, size: 13, color: AppColors.accentCyan),
                                      SizedBox(width: 5),
                                      Text('Şablon Seç & Yönet', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // B. Ürün Tanımı (Product Overview)
                    DarkCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'PRODUCT OVERVIEW / ÜRÜN TANIMI',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.dangerRed),
                              ),
                              AppButton(
                                text: 'Şablon Seç & Yönet',
                                icon: Icons.tune,
                                height: 28,
                                fontSize: 11,
                                variant: ButtonVariant.secondary,
                                onPressed: () => _openTemplateSelector('overview', multiSelect: true),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _overviewCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              hintText: 'Ürünün genel tanımı, kullanım alanları ve sertifikasyon özeti...',
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // C. Teknik Özellikler ve Test Standartları Tablosu
                    DarkCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'TECHNICAL CHARACTERISTICS / TEKNİK ÖZELLİKLER & STANDARTLAR',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.dangerRed),
                              ),
                              Text(
                                '${_rows.length} Test / Parametre',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Tablo Başlık Barı (Tolerans Sütunu Eklendi)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Row(
                              children: [
                                Expanded(flex: 4, child: Text('ÖZELLİK / PROPERTY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                SizedBox(width: 8),
                                Expanded(flex: 2, child: Text('BİRİM / UNIT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                SizedBox(width: 8),
                                Expanded(flex: 2, child: Text('DEĞER / VALUE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                SizedBox(width: 8),
                                Expanded(flex: 2, child: Text('TOLERANS (±)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan))),
                                SizedBox(width: 8),
                                Expanded(flex: 3, child: Text('TEST STANDARDI / METHOD', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                SizedBox(width: 36, child: Center(child: Text('SİL', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.dangerRed)))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),

                          // Tablo Satırları (Her satırda bağımsız ± tolerans kutusu)
                          ...List.generate(_rows.length, (idx) {
                            final row = _rows[idx];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: TextField(
                                      controller: row.propertyCtrl,
                                      decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: TextField(
                                      controller: row.unitCtrl,
                                      decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: TextField(
                                      controller: row.valueCtrl,
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        hintText: 'Örn: 80 / 15',
                                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                      ),
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: TextField(
                                      controller: row.toleranceCtrl,
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        prefixText: '± ',
                                        prefixStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                        hintText: '3',
                                        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                      ),
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 3,
                                    child: TextField(
                                      controller: row.testMethodCtrl,
                                      decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8)),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 36,
                                    child: IconButton(
                                      icon: const Icon(Icons.remove_circle_outline, color: AppColors.dangerRed, size: 20),
                                      onPressed: () => _removeRow(idx),
                                      tooltip: 'Bu satırı kaldır',
                                      padding: EdgeInsets.zero,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                          const SizedBox(height: 10),

                          // Hızlı Ek Özellik Çipleri & Satır Ekle
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const Text('Hızlı Ek Test Ekle:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                              ActionChip(
                                avatar: const Icon(Icons.add, size: 14),
                                label: const Text('Yağ Dayanımı (ASTM D471)', style: TextStyle(fontSize: 11)),
                                onPressed: () => _addRow(
                                  property: _language == 'TR' ? 'Yağ Dayanımı' : (_language == 'EN' ? 'Oil Resistance' : 'Oil Resistance / Yağ Dayanımı'),
                                  unit: 'Class / Rating',
                                  value: 'Good / Uygun',
                                  tolerance: '',
                                  testMethod: 'ASTM D471',
                                ),
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.add, size: 14),
                                label: const Text('Alev Geciktirici LOI (ASTM D2863)', style: TextStyle(fontSize: 11)),
                                onPressed: () => _addRow(
                                  property: _language == 'TR' ? 'Oksijen İndeksi (LOI)' : (_language == 'EN' ? 'Limiting Oxygen Index (LOI)' : 'Limiting Oxygen Index (LOI)'),
                                  unit: '%',
                                  value: '>= 28',
                                  tolerance: '',
                                  testMethod: 'ASTM D2863',
                                ),
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.add, size: 14),
                                label: const Text('Soğuk Bükülme -25°C (ASTM D746)', style: TextStyle(fontSize: 11)),
                                onPressed: () => _addRow(
                                  property: _language == 'TR' ? 'Soğuk Kırılganlık Sıcaklığı' : (_language == 'EN' ? 'Cold Brittleness' : 'Cold Brittleness / Soğuk Kırılganlık'),
                                  unit: '°C',
                                  value: '-25°C Geçti',
                                  tolerance: '',
                                  testMethod: 'ASTM D746',
                                ),
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.add, size: 14),
                                label: const Text('Termal Kararlılık 200°C (ISO 182-1)', style: TextStyle(fontSize: 11)),
                                onPressed: () => _addRow(
                                  property: _language == 'TR' ? 'Termal Kararlılık 200°C' : (_language == 'EN' ? 'Thermal Stability 200°C' : 'Thermal Stability 200°C'),
                                  unit: 'Dakika / Min',
                                  value: '>= 60',
                                  tolerance: '',
                                  testMethod: 'ISO 182-1',
                                ),
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.add, size: 14),
                                label: const Text('Sertlik Shore D (ASTM D2240)', style: TextStyle(fontSize: 11)),
                                onPressed: () => _addRow(
                                  property: _language == 'TR' ? 'Sertlik (Shore D)' : (_language == 'EN' ? 'Durometer Hardness (Shore D)' : 'Durometer Hardness (Shore D)'),
                                  unit: 'Shore D',
                                  value: '55',
                                  tolerance: '2',
                                  testMethod: 'ASTM D2240-15',
                                ),
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.add_circle, color: AppColors.accentCyan, size: 14),
                                label: const Text('+ Özel Boş Satır', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentCyan)),
                                onPressed: () => _addRow(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // D. Uygunluk ve Notlar (Compliance & Notes)
                    DarkCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'COMPLIANCE & NOTES / UYGUNLUK VE NOTLAR',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.dangerRed),
                              ),
                              AppButton(
                                text: 'Şablon Seç & Yönet (Çoklu Seçim)',
                                icon: Icons.tune,
                                height: 28,
                                fontSize: 11,
                                variant: ButtonVariant.secondary,
                                onPressed: () => _openTemplateSelector('compliance', multiSelect: true),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _complianceCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              hintText: 'Uygunluk beyanları, proses tavsiyeleri ve feragat notları...',
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 3. Alt Aksiyon Barı
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
              ),
              child: Row(
                children: [
                  AppButton(
                    text: 'Reçeteye Kalıcı Kaydet',
                    icon: Icons.save_outlined,
                    variant: ButtonVariant.secondary,
                    onPressed: () {
                      _saveToRecipe();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: AppColors.successGreen,
                          content: Text('TDS ayarları bu reçeteye kalıcı olarak kaydedildi.'),
                        ),
                      );
                    },
                  ),
                  const Spacer(),
                  AppButton(
                    text: 'Kapat',
                    variant: ButtonVariant.ghost,
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    text: 'Canlı PDF Önizle & Yazdır',
                    icon: Icons.picture_as_pdf,
                    variant: ButtonVariant.primary,
                    onPressed: _openPdfPreview,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// TDS Şablon Seçim, Ekleme, Düzenleme ve Silme Modalı (Çoklu / Tekli Seçim Destekli)
class _TdsTemplateManagerDialog extends StatefulWidget {
  final DatabaseService db;
  final String category; // 'grade', 'overview', 'compliance'
  final String title;
  final bool multiSelect;
  final String currentLanguage;
  final String recipeName;
  final ValueChanged<List<TdsSnippetTemplate>> onApply;

  const _TdsTemplateManagerDialog({
    required this.db,
    required this.category,
    required this.title,
    required this.multiSelect,
    required this.currentLanguage,
    required this.recipeName,
    required this.onApply,
  });

  @override
  State<_TdsTemplateManagerDialog> createState() => _TdsTemplateManagerDialogState();
}

class _TdsTemplateManagerDialogState extends State<_TdsTemplateManagerDialog> {
  final Set<String> _selectedIds = {};
  String _search = '';

  List<TdsSnippetTemplate> _getFilteredTemplates() {
    final all = widget.db.getTdsTemplatesByCategory(widget.category);
    if (_search.trim().isEmpty) return all;
    final q = _search.toLowerCase().trim();
    return all.where((t) {
      return t.title.toLowerCase().contains(q) ||
          t.contentTr.toLowerCase().contains(q) ||
          t.contentEn.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _showEditTemplateModal([TdsSnippetTemplate? template]) async {
    final isNew = template == null;
    final titleCtrl = TextEditingController(text: template?.title ?? '');
    final trCtrl = TextEditingController(text: template?.contentTr ?? '');
    final enCtrl = TextEditingController(text: template?.contentEn ?? '');

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Row(
          children: [
            Icon(isNew ? Icons.add_circle_outline : Icons.edit_note, color: AppColors.accentCyan, size: 20),
            const SizedBox(width: 8),
            Text(isNew ? 'Yeni Şablon Ekle' : 'Şablonu Düzenle', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Şablon Başlığı / Tanımı',
                    hintText: 'Örn: Medikal Seviye Standart',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: trCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Türkçe Metin (TR)',
                    hintText: '{PRODUCT} reçetesi...',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: enCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'İngilizce Metin (EN)',
                    hintText: '{PRODUCT} is a medical grade...',
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
            onPressed: () async {
              final tText = titleCtrl.text.trim();
              if (tText.isEmpty) return;

              final all = List<TdsSnippetTemplate>.from(widget.db.tdsTemplates);
              if (isNew) {
                final newId = 'tds-${widget.category}-${DateTime.now().millisecondsSinceEpoch}';
                all.add(TdsSnippetTemplate(
                  id: newId,
                  category: widget.category,
                  title: tText,
                  contentTr: trCtrl.text.trim().isNotEmpty ? trCtrl.text.trim() : tText,
                  contentEn: enCtrl.text.trim().isNotEmpty ? enCtrl.text.trim() : tText,
                ));
              } else {
                final idx = all.indexWhere((x) => x.id == template.id);
                if (idx != -1) {
                  all[idx] = template.copyWith(
                    title: tText,
                    contentTr: trCtrl.text.trim(),
                    contentEn: enCtrl.text.trim(),
                  );
                }
              }

              await widget.db.saveTdsTemplates(all);
              if (ctx.mounted) Navigator.pop(ctx);
              setState(() {});
            },
            child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteTemplate(TdsSnippetTemplate template) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Şablon Silinsin mi?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text('"${template.title}" şablonunu kalıcı olarak silmek istediğinizden emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final all = List<TdsSnippetTemplate>.from(widget.db.tdsTemplates);
      all.removeWhere((x) => x.id == template.id);
      await widget.db.saveTdsTemplates(all);
      setState(() {
        _selectedIds.remove(template.id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final templates = _getFilteredTemplates();
    final isMobile = MediaQuery.of(context).size.width < 700;

    return Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: EdgeInsets.all(isMobile ? 12 : 24),
      child: Container(
        width: isMobile ? double.infinity : 680,
        height: isMobile ? double.infinity : 620,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            // Üst Başlık
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.tune, color: AppColors.accentCyan, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Arama & Yeni Ekle Barı
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Şablonlarda ara...',
                        prefixIcon: Icon(Icons.search, size: 18),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      ),
                      onChanged: (val) => setState(() => _search = val),
                    ),
                  ),
                  const SizedBox(width: 10),
                  AppButton(
                    text: 'Yeni Şablon Ekle',
                    icon: Icons.add,
                    variant: ButtonVariant.success,
                    height: 36,
                    fontSize: 12,
                    onPressed: () => _showEditTemplateModal(),
                  ),
                ],
              ),
            ),

            // Şablon Listesi
            Expanded(
              child: templates.isEmpty
                  ? Center(
                      child: Text(
                        _search.isNotEmpty ? 'Aramaya uygun şablon bulunamadı.' : 'Henüz kayıtlı şablon bulunmuyor.',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      itemCount: templates.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (ctx, idx) {
                        final item = templates[idx];
                        final isSelected = _selectedIds.contains(item.id);
                        final preview = item.getContent(widget.currentLanguage);

                        return Container(
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primaryBlue.withOpacity(0.12) : AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected ? AppColors.primaryBlue : AppColors.border,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              setState(() {
                                if (widget.multiSelect) {
                                  if (isSelected) {
                                    _selectedIds.remove(item.id);
                                  } else {
                                    _selectedIds.add(item.id);
                                  }
                                } else {
                                  _selectedIds.clear();
                                  _selectedIds.add(item.id);
                                }
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: widget.multiSelect
                                        ? Checkbox(
                                            value: isSelected,
                                            activeColor: AppColors.primaryBlue,
                                            visualDensity: VisualDensity.compact,
                                            onChanged: (_) {
                                              setState(() {
                                                if (isSelected) {
                                                  _selectedIds.remove(item.id);
                                                } else {
                                                  _selectedIds.add(item.id);
                                                }
                                              });
                                            },
                                          )
                                        : Radio<String>(
                                            value: item.id,
                                            groupValue: _selectedIds.isEmpty ? null : _selectedIds.first,
                                            activeColor: AppColors.primaryBlue,
                                            visualDensity: VisualDensity.compact,
                                            onChanged: (_) {
                                              setState(() {
                                                _selectedIds.clear();
                                                _selectedIds.add(item.id);
                                              });
                                            },
                                          ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.title,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isSelected ? AppColors.accentCyan : AppColors.textPrimary,
                                          ),
                                        ),
                                        if (preview.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            preview,
                                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.accentCyan),
                                        tooltip: 'Düzenle',
                                        onPressed: () => _showEditTemplateModal(item),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                        tooltip: 'Sil',
                                        onPressed: () => _deleteTemplate(item),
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

            // Alt Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
              ),
              child: Row(
                children: [
                  Text(
                    '${_selectedIds.length} şablon seçildi',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const Spacer(),
                  AppButton(
                    text: 'İptal',
                    variant: ButtonVariant.ghost,
                    height: 36,
                    fontSize: 12,
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    text: widget.multiSelect ? 'Seçilenleri Uygula (${_selectedIds.length})' : 'Seçimi Uygula',
                    variant: ButtonVariant.primary,
                    height: 36,
                    fontSize: 12,
                    onPressed: _selectedIds.isEmpty
                        ? null
                        : () {
                            final all = widget.db.tdsTemplates;
                            final selected = all.where((t) => _selectedIds.contains(t.id)).toList();
                            widget.onApply(selected);
                            Navigator.pop(context);
                          },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


