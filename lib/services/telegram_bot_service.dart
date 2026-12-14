import 'database_service.dart';
import '../core/utils/formatters.dart';
import '../models/raw_material_model.dart';
import '../models/work_order_model.dart';
import '../models/recipe_model.dart';
import '../models/customer_model.dart';

class TelegramBotResponse {
  final String message;
  final bool isAuthorized;
  final List<List<Map<String, String>>>? inlineKeyboard;

  const TelegramBotResponse({
    required this.message,
    required this.isAuthorized,
    this.inlineKeyboard,
  });

  Map<String, dynamic>? get replyMarkup {
    if (inlineKeyboard == null || inlineKeyboard!.isEmpty) return null;
    return {'inline_keyboard': inlineKeyboard};
  }
}

class _PendingSelection {
  final String type; // 'recipe', 'material', 'customer'
  final String id;
  final String label;

  const _PendingSelection({
    required this.type,
    required this.id,
    required this.label,
  });
}

class TelegramBotService {
  final DatabaseService db = DatabaseService.instance;

  // Her chat ID için kullanıcının numarayla (1, 2, 3...) seçebileceği bekleyen eşleşmeler
  static final Map<String, List<_PendingSelection>> _chatPendingSelections = {};

  TelegramBotResponse processQuery({
    required String chatId,
    String? username,
    required String queryText,
  }) {
    // 1. GÜVENLİK VE YETKİLENDİRME KONTROLÜ (Whitelist Check)
    final isAuthorized = db.isChatIdAuthorized(chatId);
    if (!isAuthorized) {
      return TelegramBotResponse(
        message: '⛔ *YETKİSİZ ERİŞİM TESPİT EDİLDİ!*\n\n'
            'Bu Telegram botu *EKMEN POLİMER ERP* kurumsal sistemine bağlıdır ve '
            'yalnızca şirket yönetimi tarafından yetkilendirilmiş kişilere açıktır.\n\n'
            '👤 *Sizin Chat ID Numaranız:* `$chatId`\n'
            '📛 *Kullanıcı Adınız:* ${username != null && username.isNotEmpty ? "@$username" : "Tanımsız"}\n\n'
            '🔒 *Güvenlik Önlemi:* Veritabanı sorgulama ve şirket verilerini görüntüleme yetkiniz kapalıdır.\n'
            'Yetki tanımlaması için lütfen bu Chat ID numaranızı şirket yetkilisine iletiniz.',
        isAuthorized: false,
      );
    }

    final query = queryText.toLowerCase().trim();

    // 2. INLINE BUTTON CALLBACK QUERY İŞLEMLERİ
    final callbackResponse = _handleCallbackQuery(queryText.trim());
    if (callbackResponse != null) {
      _chatPendingSelections.remove(chatId);
      return callbackResponse;
    }

    // 3. EĞER DAHA ÖNCE BİR SEÇİM LİSTESİ SUNULDUYSA VE KULLANICI NUMARA YAZDIYSA
    if (_chatPendingSelections.containsKey(chatId) && _chatPendingSelections[chatId]!.isNotEmpty) {
      final pendingList = _chatPendingSelections[chatId]!;
      final pickedNum = int.tryParse(query);
      if (pickedNum != null && pickedNum >= 1 && pickedNum <= pendingList.length) {
        final chosen = pendingList[pickedNum - 1];
        _chatPendingSelections.remove(chatId);
        return _routePendingSelection(chosen);
      }
    }

    // Seçim yapılmadan yeni bir metin yazıldıysa eski bekleyen seçimi temizle
    _chatPendingSelections.remove(chatId);

    // 4. YARDIM VE ANA MENÜ KOMUTLARI
    if (query == '/start' || query == '/yardim' || query == '/help' || query == 'yardım' ||
        query == 'komutlar' || query == 'menu' || query == 'menü' || query == 'ana menü' || query == 'iptal') {
      return _buildMainMenuResponse();
    }

    // 5. ANA MENÜ SABİT NUMARALARI
    if (query == '1' || query == '/stok') return _handleStockQuery();
    if (query == '2' || query == '/uretim') return _handleProductionQuery(query);
    if (query == '3' || query == '/siparis' || query == '/sevkiyat') return _handleOrdersAndShipmentQuery(query);
    if (query == '4' || query == '/maliyet') return _handleRecipeCostQuery(query);
    if (query == '5' || query == '/cari') return _handleCustomerStatementQuery(query);
    if (query == '6' || query == '/fiyat' || query == 'fiyat' || query == 'fiyatlar') return _handleRawMaterialPriceListQuery();
    if (query == '/ozet' || query == 'özet' || query == 'ozet') return _handleGeneralSummaryQuery();

    // 6. HAMMADDE FİYAT GÜNCELLEME KISA KODLARI (F1 1.85, F2=1.20)
    final fCodeMatch = RegExp(r'^f(\d+)\s*[:=]?\s*(\d+[.,]?\d*)$', caseSensitive: false).firstMatch(query);
    if (fCodeMatch != null) {
      final index = int.tryParse(fCodeMatch.group(1)!) ?? -1;
      final price = double.tryParse(fCodeMatch.group(2)!.replaceAll(',', '.'));
      if (index >= 1 && index <= db.rawMaterials.length && price != null) {
        final mat = db.rawMaterials[index - 1];
        return _applyRawMaterialPriceUpdate(mat, price);
      }
    }

    // 6.1. DOĞAL DİLLE FİYAT GÜNCELLEME: "pvck70 1.85", "k70 1.85", "dotp = 1.42", "/fiyat_guncelle k67 1.15"
    if (query.startsWith('/fiyat_guncelle') || query.startsWith('fiyat guncelle') || query.startsWith('fiyat güncelle')) {
      return _handlePriceUpdateCommand(queryText);
    }
    final naturalPriceResponse = _tryHandleNaturalPriceUpdate(queryText);
    if (naturalPriceResponse != null) {
      return naturalPriceResponse;
    }

    // 7. AÇIK NİYET İÇEREN SORULAR (Maliyet, Stok, Bakiye/Cari)
    if (query.contains('maliyet') || query.contains('maliyeti') || query.contains('reçete fiyat') || query.contains('recete fiyat')) {
      return _handleRecipeCostQuery(query, chatId: chatId);
    }

    if (query.contains('ekstre') || query.contains('bakiye') || (query.contains('cari') && query.length > 5)) {
      return _handleCustomerStatementQuery(query, chatId: chatId);
    }

    // 8. AKILLI VE ETKİLEŞİMLİ VARLIK ARAMA (Reçete, Hammadde, Cari)
    return _handleSmartEntitySearch(queryText.trim(), chatId);
  }

  // =========================================================================
  // 1. INLINE KEYBOARD CALLBACK ROUTER
  // =========================================================================

  TelegramBotResponse? _handleCallbackQuery(String data) {
    if (data.isEmpty) return null;

    // Ana Menü Butonları
    if (data == 'menu:main') return _buildMainMenuResponse();
    if (data == 'menu:stk') return _handleStockQuery();
    if (data == 'menu:prod') return _handleProductionQuery('');
    if (data == 'menu:ord') return _handleOrdersAndShipmentQuery('');
    if (data == 'menu:cost') return _handleRecipeCostQuery('');
    if (data == 'menu:cust') return _handleCustomerStatementQuery('');
    if (data == 'menu:prices') return _handleRawMaterialPriceListQuery();

    // Reçete Butonları: rc_m:<id>, rc_cost:<id>, rc_items:<id>, rc_orders:<id>
    if (data.startsWith('rc_m:')) {
      final id = data.substring(5);
      final r = db.recipes.where((x) => x.recipeId == id).firstOrNull;
      if (r != null) return _buildRecipeActionMenu(r);
    }
    if (data.startsWith('rc_cost:')) {
      final id = data.substring(8);
      final r = db.recipes.where((x) => x.recipeId == id).firstOrNull;
      if (r != null) return _handleRecipeDetailedCost(r);
    }
    if (data.startsWith('rc_items:')) {
      final id = data.substring(9);
      final r = db.recipes.where((x) => x.recipeId == id).firstOrNull;
      if (r != null) return _handleRecipeItemsBreakdown(r);
    }
    if (data.startsWith('rc_orders:')) {
      final id = data.substring(10);
      final r = db.recipes.where((x) => x.recipeId == id).firstOrNull;
      if (r != null) return _handleRecipeOrders(r);
    }

    // Hammadde Butonları: mat_m:<id>, mat_stk:<id>, mat_rec:<id>, mat_prc:<id>
    if (data.startsWith('mat_m:')) {
      final id = data.substring(6);
      final m = db.rawMaterials.where((x) => x.materialId == id).firstOrNull;
      if (m != null) return _buildMaterialActionMenu(m);
    }
    if (data.startsWith('mat_stk:')) {
      final id = data.substring(8);
      final m = db.rawMaterials.where((x) => x.materialId == id).firstOrNull;
      if (m != null) return _handleMaterialStockDetail(m);
    }
    if (data.startsWith('mat_rec:')) {
      final id = data.substring(8);
      final m = db.rawMaterials.where((x) => x.materialId == id).firstOrNull;
      if (m != null) return _handleMaterialRecipes(m);
    }
    if (data.startsWith('mat_prc:')) {
      final id = data.substring(8);
      final m = db.rawMaterials.where((x) => x.materialId == id).firstOrNull;
      if (m != null) return _handleMaterialPriceInfo(m);
    }

    // Cari Butonları: cust_m:<id>, cust_st:<id>, cust_ord:<id>, cust_rec:<id>
    if (data.startsWith('cust_m:')) {
      final id = data.substring(7);
      final c = db.customers.where((x) => x.customerId == id).firstOrNull;
      if (c != null) return _buildCustomerActionMenu(c);
    }
    if (data.startsWith('cust_st:')) {
      final id = data.substring(8);
      final c = db.customers.where((x) => x.customerId == id).firstOrNull;
      if (c != null) return _generateCustomerSummary(c);
    }
    if (data.startsWith('cust_ord:')) {
      final id = data.substring(9);
      final c = db.customers.where((x) => x.customerId == id).firstOrNull;
      if (c != null) return _handleCustomerOrders(c);
    }
    if (data.startsWith('cust_rec:')) {
      final id = data.substring(9);
      final c = db.customers.where((x) => x.customerId == id).firstOrNull;
      if (c != null) return _handleCustomerRecipes(c);
    }

    // Alan Filtresi Butonları: disc_rec:<q>, disc_mat:<q>, disc_cust:<q>
    if (data.startsWith('disc_rec:')) {
      final q = data.substring(9);
      final matches = _findMatchingRecipes(q);
      return _buildRecipeDisambiguation(matches, q);
    }
    if (data.startsWith('disc_mat:')) {
      final q = data.substring(9);
      final matches = _findMatchingMaterials(q);
      return _buildMaterialDisambiguation(matches, q);
    }
    if (data.startsWith('disc_cust:')) {
      final q = data.substring(10);
      final matches = _findMatchingCustomers(q);
      return _buildCustomerDisambiguation(matches, q);
    }

    return null;
  }

  TelegramBotResponse _routePendingSelection(_PendingSelection item) {
    if (item.type == 'recipe') {
      final r = db.recipes.where((x) => x.recipeId == item.id).firstOrNull;
      if (r != null) return _buildRecipeActionMenu(r);
    } else if (item.type == 'material') {
      final m = db.rawMaterials.where((x) => x.materialId == item.id).firstOrNull;
      if (m != null) return _buildMaterialActionMenu(m);
    } else if (item.type == 'customer') {
      final c = db.customers.where((x) => x.customerId == item.id).firstOrNull;
      if (c != null) return _buildCustomerActionMenu(c);
    }
    return _buildMainMenuResponse();
  }

  // =========================================================================
  // 2. AKILLI VARLIK ARAMA VE AYRIŞTIRMA (DISAMBIGUATION)
  // =========================================================================

  TelegramBotResponse _handleSmartEntitySearch(String queryText, String chatId) {
    final clean = queryText.trim();
    if (clean.length < 2) {
      return _buildUnknownQueryResponse(queryText);
    }

    final matchedRecipes = _findMatchingRecipes(clean);
    final matchedMaterials = _findMatchingMaterials(clean);
    final matchedCustomers = _findMatchingCustomers(clean);

    final hasRecipes = matchedRecipes.isNotEmpty;
    final hasMaterials = matchedMaterials.isNotEmpty;
    final hasCustomers = matchedCustomers.isNotEmpty;

    // Senaryo 1: Birden fazla farklı alanda eşleşme var (örn: "pvc", "granül", "özcan", "delta")
    int domainCount = (hasRecipes ? 1 : 0) + (hasMaterials ? 1 : 0) + (hasCustomers ? 1 : 0);
    if (domainCount > 1) {
      final buffer = StringBuffer()..writeln('🔍 *"$clean"* araması için birden fazla kategoride kayıt bulundu:\n');
      if (hasRecipes) buffer.writeln('• 🧪 *${matchedRecipes.length} Reçete* formülasyonu');
      if (hasMaterials) buffer.writeln('• 📦 *${matchedMaterials.length} Hammadde* kartı');
      if (hasCustomers) buffer.writeln('• 🏢 *${matchedCustomers.length} Cari Hesap*');
      buffer.writeln('\nHangi kategoriyi incelemek istersiniz? Lütfen aşağıdaki butonlardan birini seçiniz:');

      final List<List<Map<String, String>>> keyboard = [];
      if (hasRecipes) {
        keyboard.add([{'text': '🧪 Reçeteleri Listele (${matchedRecipes.length})', 'callback_data': 'disc_rec:$clean'}]);
      }
      if (hasMaterials) {
        keyboard.add([{'text': '📦 Hammaddeleri Listele (${matchedMaterials.length})', 'callback_data': 'disc_mat:$clean'}]);
      }
      if (hasCustomers) {
        keyboard.add([{'text': '🏢 Cari Hesapları Listele (${matchedCustomers.length})', 'callback_data': 'disc_cust:$clean'}]);
      }
      keyboard.add([{'text': '🔙 Ana Menü', 'callback_data': 'menu:main'}]);

      return TelegramBotResponse(
        message: buffer.toString(),
        isAuthorized: true,
        inlineKeyboard: keyboard,
      );
    }

    // Senaryo 2: Yalnızca REÇETE eşleşmesi var
    if (hasRecipes) {
      if (matchedRecipes.length == 1) {
        return _buildRecipeActionMenu(matchedRecipes.first);
      } else {
        return _buildRecipeDisambiguation(matchedRecipes, clean, chatId: chatId);
      }
    }

    // Senaryo 3: Yalnızca HAMMADDE eşleşmesi var
    if (hasMaterials) {
      if (matchedMaterials.length == 1) {
        return _buildMaterialActionMenu(matchedMaterials.first);
      } else {
        return _buildMaterialDisambiguation(matchedMaterials, clean, chatId: chatId);
      }
    }

    // Senaryo 4: Yalnızca CARİ eşleşmesi var
    if (hasCustomers) {
      if (matchedCustomers.length == 1) {
        return _buildCustomerActionMenu(matchedCustomers.first);
      } else {
        return _buildCustomerDisambiguation(matchedCustomers, clean, chatId: chatId);
      }
    }

    // Senaryo 5: Hiçbir şey bulunamadı
    return _buildUnknownQueryResponse(queryText);
  }

  // --- REÇETE AYRIŞTIRMA LİSTESİ ---
  TelegramBotResponse _buildRecipeDisambiguation(List<RecipeModel> recipes, String query, {String? chatId}) {
    final buffer = StringBuffer()..writeln('🔍 *"$query"* ile ilgili *${recipes.length} reçete* bulundu.');
    buffer.writeln('Lütfen işlem yapmak istediğiniz reçeteyi seçiniz:\n');

    final displayCount = recipes.length > 6 ? 6 : recipes.length;
    final List<List<Map<String, String>>> keyboard = [];
    final List<_PendingSelection> pending = [];

    for (int i = 0; i < displayCount; i++) {
      final r = recipes[i];
      final num = i + 1;
      final custLabel = r.customerName.isNotEmpty ? r.customerName : 'Standart';
      final shoreLabel = r.measuredShore.isNotEmpty ? r.measuredShore : '70A';
      final colorLabel = r.color.isNotEmpty ? r.color : 'Doğal';

      buffer.writeln('$num️⃣ *${r.name}*');
      buffer.writeln('   └─ [$custLabel • $shoreLabel • $colorLabel]');

      // Kısa buton etiketi
      var btnTitle = '$num️⃣ ${r.name}';
      if (btnTitle.length > 30) btnTitle = '${btnTitle.substring(0, 28)}..';

      keyboard.add([
        {'text': btnTitle, 'callback_data': 'rc_m:${r.recipeId}'}
      ]);

      pending.add(_PendingSelection(type: 'recipe', id: r.recipeId, label: r.name));
    }

    if (recipes.length > displayCount) {
      buffer.writeln('\n_...ve ${recipes.length - displayCount} reçete daha mevcuttur. Daha spesifik arama yapabilirsiniz (Örn: "$query siyah")._');
    }

    buffer.writeln('\n💡 *İpucu:* Butonlara tıklayabilir veya numarasını (1-$displayCount) yazabilirsiniz.');
    keyboard.add([{'text': '🔙 Ana Menü', 'callback_data': 'menu:main'}]);

    if (chatId != null && chatId.isNotEmpty) {
      _chatPendingSelections[chatId] = pending;
    }

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  // --- HAMMADDE AYRIŞTIRMA LİSTESİ ---
  TelegramBotResponse _buildMaterialDisambiguation(List<RawMaterialModel> materials, String query, {String? chatId}) {
    final buffer = StringBuffer()..writeln('🔍 *"$query"* ile ilgili *${materials.length} hammadde* bulundu.');
    buffer.writeln('Lütfen işlem yapmak istediğiniz hammaddeyi seçiniz:\n');

    final displayCount = materials.length > 6 ? 6 : materials.length;
    final List<List<Map<String, String>>> keyboard = [];
    final List<_PendingSelection> pending = [];

    for (int i = 0; i < displayCount; i++) {
      final m = materials[i];
      final num = i + 1;
      final cat = m.category.isNotEmpty ? m.category : 'Genel';
      final brand = m.brand.isNotEmpty ? m.brand : '-';
      final physKg = Formatters.formatKg(m.stock.physicalKg);

      buffer.writeln('$num️⃣ *${m.name}*');
      buffer.writeln('   └─ [$cat • $brand] 📦 Stok: $physKg');

      var btnTitle = '$num️⃣ ${m.name}';
      if (btnTitle.length > 30) btnTitle = '${btnTitle.substring(0, 28)}..';

      keyboard.add([
        {'text': btnTitle, 'callback_data': 'mat_m:${m.materialId}'}
      ]);

      pending.add(_PendingSelection(type: 'material', id: m.materialId, label: m.name));
    }

    if (materials.length > displayCount) {
      buffer.writeln('\n_...ve ${materials.length - displayCount} hammadde daha mevcuttur._');
    }

    buffer.writeln('\n💡 *İpucu:* Butonlara tıklayabilir veya numarasını (1-$displayCount) yazabilirsiniz.');
    keyboard.add([{'text': '🔙 Ana Menü', 'callback_data': 'menu:main'}]);

    if (chatId != null && chatId.isNotEmpty) {
      _chatPendingSelections[chatId] = pending;
    }

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  // --- CARİ AYRIŞTIRMA LİSTESİ ---
  TelegramBotResponse _buildCustomerDisambiguation(List<CustomerModel> customers, String query, {String? chatId}) {
    final buffer = StringBuffer()..writeln('🔍 *"$query"* ile ilgili *${customers.length} cari hesap* bulundu.');
    buffer.writeln('Lütfen işlem yapmak istediğiniz cariyi seçiniz:\n');

    final displayCount = customers.length > 6 ? 6 : customers.length;
    final List<List<Map<String, String>>> keyboard = [];
    final List<_PendingSelection> pending = [];

    for (int i = 0; i < displayCount; i++) {
      final c = customers[i];
      final num = i + 1;
      final city = c.city.isNotEmpty ? c.city : '-';
      final bal = c.calculatedBalance;
      final balStatus = bal > 0 ? "Borçlu" : bal < 0 ? "Alacaklı" : "0 Bakiye";

      buffer.writeln('$num️⃣ *${c.name}*');
      buffer.writeln('   └─ [$city • ${c.type}] 💰 $balStatus');

      var btnTitle = '$num️⃣ ${c.name}';
      if (btnTitle.length > 30) btnTitle = '${btnTitle.substring(0, 28)}..';

      keyboard.add([
        {'text': btnTitle, 'callback_data': 'cust_m:${c.customerId}'}
      ]);

      pending.add(_PendingSelection(type: 'customer', id: c.customerId, label: c.name));
    }

    if (customers.length > displayCount) {
      buffer.writeln('\n_...ve ${customers.length - displayCount} cari daha mevcuttur._');
    }

    buffer.writeln('\n💡 *İpucu:* Butonlara tıklayabilir veya numarasını (1-$displayCount) yazabilirsiniz.');
    keyboard.add([{'text': '🔙 Ana Menü', 'callback_data': 'menu:main'}]);

    if (chatId != null && chatId.isNotEmpty) {
      _chatPendingSelections[chatId] = pending;
    }

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  // =========================================================================
  // 3. AKSİYON MENÜLERİ (ACTION MENUS)
  // =========================================================================

  /// Reçete Aksiyon Menüsü
  TelegramBotResponse _buildRecipeActionMenu(RecipeModel r) {
    double totalBatchCostUsd = 0.0;
    for (final item in r.items) {
      final mat = db.rawMaterials.where((m) => m.materialId == item.materialId || m.name.toLowerCase() == item.name.toLowerCase()).firstOrNull;
      final unitPrice = mat?.currentMarketPrice ?? 0.0;
      totalBatchCostUsd += (item.amountKg * unitPrice);
    }
    final unitCostKg = r.totalBatchKg > 0 ? (totalBatchCostUsd / r.totalBatchKg) : 0.0;
    final unitCostTry = unitCostKg * db.usdTrySell;

    final buffer = StringBuffer()..writeln('🧪 *REÇETE KARTI:* *${r.name}*\n');
    buffer.writeln('• Müşteri: *${r.customerName}*');
    buffer.writeln('• Shore / Renk: *${r.measuredShore}* • *${r.color}*');
    buffer.writeln('• Şarj Büyüklüğü: *${Formatters.formatKg(r.totalBatchKg)}* (${r.items.length} hammadde)');
    buffer.writeln('• *Canlı Birim Maliyet:* *\$${unitCostKg.toStringAsFixed(3)} / kg* (≈ ₺${unitCostTry.toStringAsFixed(2)})');
    if (r.properties.isNotEmpty) {
      buffer.writeln('• Özel Nitelikler: _${r.properties}_');
    }
    buffer.writeln('\n❓ *Bu reçete ile ilgili ne yapmak istersiniz?*');

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '💰 Canlı Maliyet Analizi', 'callback_data': 'rc_cost:${r.recipeId}'},
      ],
      [
        {'text': '📋 Formül Bileşenleri & Oranlar', 'callback_data': 'rc_items:${r.recipeId}'},
      ],
      [
        {'text': '📦 Açık Sipariş & Hat Durumu', 'callback_data': 'rc_orders:${r.recipeId}'},
      ],
      [
        {'text': '🔙 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  /// Hammadde Aksiyon Menüsü
  TelegramBotResponse _buildMaterialActionMenu(RawMaterialModel m) {
    final phys = m.stock.physicalKg;
    final res = m.stock.reservedKg;
    final avail = m.stock.netAvailableKg;
    final tryPrice = m.currentMarketPrice * db.usdTrySell;

    final buffer = StringBuffer()..writeln('📦 *HAMMADDE KARTI:* *${m.name}*\n');
    buffer.writeln('• Kategori: *${m.category}*');
    buffer.writeln('• Marka / Menşei: *${m.brand.isNotEmpty ? m.brand : "-"}*');
    buffer.writeln('• Fiziki Depo Stoğu: *${Formatters.formatKg(phys)}* (${Formatters.formatTon(phys)})');
    buffer.writeln('• Rezerve (Üretim İçin): *${Formatters.formatKg(res)}*');
    buffer.writeln('• *Net Serbest Stok:* *${Formatters.formatKg(avail)}*');
    buffer.writeln('• Güncel Fiyat: *\$${m.currentMarketPrice.toStringAsFixed(2)} / kg* (≈ ₺${tryPrice.toStringAsFixed(2)})');
    if (m.isCritical) {
      buffer.writeln('\n⚠️ *UYARI: Bu hammadde kritik eşiğin (${Formatters.formatKg(m.criticalStockThresholdKg)}) altındadır!*');
    }
    buffer.writeln('\n❓ *Bu hammadde ile ilgili ne yapmak istersiniz?*');

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📊 Detaylı Depo & Stok Durumu', 'callback_data': 'mat_stk:${m.materialId}'},
      ],
      [
        {'text': '🧪 Kullanıldığı Reçeteler', 'callback_data': 'mat_rec:${m.materialId}'},
      ],
      [
        {'text': '💵 Fiyat Bilgisi & Güncelleme', 'callback_data': 'mat_prc:${m.materialId}'},
      ],
      [
        {'text': '🔙 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  /// Cari Aksiyon Menüsü
  TelegramBotResponse _buildCustomerActionMenu(CustomerModel c) {
    final bal = c.calculatedBalance;
    final balStatus = bal > 0 ? "Müşteri Borçlu 🟢" : bal < 0 ? "Müşteri Alacaklı 🔴" : "Bakiye Sıfır ⚪";
    final openOrdersCount = db.orders.where((o) => o.customerId == c.customerId && o.status != 'COMPLETED').length;

    final buffer = StringBuffer()..writeln('🏢 *CARİ HESAP KARTI:* *${c.name}*\n');
    buffer.writeln('• Şehir / Bölge: *${c.city.isNotEmpty ? c.city : "-"}*');
    buffer.writeln('• Cari Tipi: *${c.type}* | Para Birimi: *${c.defaultCurrency}*');
    buffer.writeln('• *Güncel Net Bakiye:* *${Formatters.formatCurrency(bal.abs(), symbol: c.defaultCurrency)}* ($balStatus)');
    buffer.writeln('• Açık Sipariş Sayısı: *$openOrdersCount Adet*');
    buffer.writeln('\n❓ *Bu cari ile ilgili ne yapmak istersiniz?*');

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📑 Hesap Ekstresi & Son Hareketler', 'callback_data': 'cust_st:${c.customerId}'},
      ],
      [
        {'text': '📦 Açık Sipariş Durumu', 'callback_data': 'cust_ord:${c.customerId}'},
      ],
      [
        {'text': '🧪 Müşteriye Özel Reçeteler', 'callback_data': 'cust_rec:${c.customerId}'},
      ],
      [
        {'text': '🔙 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  // =========================================================================
  // 4. DETAYLI İŞLEM VE RAPOR GÖRÜNÜMLERİ
  // =========================================================================

  /// Reçete Detaylı Maliyet Raporu
  TelegramBotResponse _handleRecipeDetailedCost(RecipeModel recipe) {
    final buffer = StringBuffer()..writeln('🧪 *CANLI REÇETE MALİYETİ:* *${recipe.name}*');
    buffer.writeln('• Müşteri: ${recipe.customerName}');
    buffer.writeln('• Shore Sertlik: ${recipe.measuredShore} | Renk: ${recipe.color}');
    buffer.writeln('• Şarj Büyüklüğü: ${Formatters.formatKg(recipe.totalBatchKg)}\n');
    buffer.writeln('📋 *HAMMADDE GİRDİLERİ VE MALİYET DAĞILIMI:*');

    double totalCostUsd = 0.0;
    for (final it in recipe.items) {
      final mat = db.rawMaterials.where((m) => m.materialId == it.materialId || m.name.toLowerCase() == it.name.toLowerCase()).firstOrNull;
      final unitPrice = mat?.currentMarketPrice ?? 0.0;
      final lineCost = it.amountKg * unitPrice;
      totalCostUsd += lineCost;

      final pct = recipe.totalBatchKg > 0 ? ((it.amountKg / recipe.totalBatchKg) * 100).toStringAsFixed(1) : '0';
      buffer.writeln('• *${it.name}*: ${Formatters.formatKg(it.amountKg)} (%$pct) | Birim: \$${unitPrice.toStringAsFixed(2)} -> *\$${lineCost.toStringAsFixed(2)}*');
    }

    final costPerKgUsd = recipe.totalBatchKg > 0 ? (totalCostUsd / recipe.totalBatchKg) : 0.0;
    final costPerKgTry = costPerKgUsd * db.usdTrySell;

    buffer.writeln('\n💵 *TOPLAM MALİYET ANALİZİ:*');
    buffer.writeln('• *Birim Maliyet:* *\$${costPerKgUsd.toStringAsFixed(3)} / KG*');
    buffer.writeln('• *TL Karşılığı:* *₺${costPerKgTry.toStringAsFixed(3)} / KG* (Kur: ${db.usdTrySell.toStringAsFixed(2)})');
    buffer.writeln('• *1 Ton Üretim Maliyeti:* *\$${(costPerKgUsd * 1000).toStringAsFixed(2)}*');

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📋 Bileşenler & Formül', 'callback_data': 'rc_items:${recipe.recipeId}'},
        {'text': '📦 Açık Siparişler', 'callback_data': 'rc_orders:${recipe.recipeId}'},
      ],
      [
        {'text': '🔙 Reçete Kartı', 'callback_data': 'rc_m:${recipe.recipeId}'},
        {'text': '🏠 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  /// Reçete Formül Bileşenleri ve Teknik Özellikler
  TelegramBotResponse _handleRecipeItemsBreakdown(RecipeModel recipe) {
    final buffer = StringBuffer()..writeln('📋 *REÇETE BİLEŞENLERİ & FORMÜL:* *${recipe.name}*');
    buffer.writeln('Müşteri: ${recipe.customerName} | Şarj: ${Formatters.formatKg(recipe.totalBatchKg)}\n');

    buffer.writeln('🧪 *Bileşen Listesi:*');
    for (int i = 0; i < recipe.items.length; i++) {
      final it = recipe.items[i];
      final pct = recipe.totalBatchKg > 0 ? ((it.amountKg / recipe.totalBatchKg) * 100).toStringAsFixed(1) : '0';
      buffer.writeln('${i + 1}. *${it.name}*: ${Formatters.formatKg(it.amountKg)} (%$pct)');
    }

    buffer.writeln('\n⚙️ *Teknik / TDS Nitelikleri:*');
    buffer.writeln('• Shore Sertlik: ${recipe.measuredShore}');
    buffer.writeln('• Fiili Yoğunluk: ${recipe.measuredDensity.toStringAsFixed(3)} g/cm³');
    buffer.writeln('• Teorik Yoğunluk: ${recipe.calculatedTheoreticalDensity.toStringAsFixed(3)} g/cm³');
    if (recipe.properties.isNotEmpty) {
      buffer.writeln('• Nitelikler: ${recipe.properties}');
    }

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '💰 Maliyet Analizi Yap', 'callback_data': 'rc_cost:${recipe.recipeId}'},
        {'text': '📦 Açık Siparişler', 'callback_data': 'rc_orders:${recipe.recipeId}'},
      ],
      [
        {'text': '🔙 Reçete Kartı', 'callback_data': 'rc_m:${recipe.recipeId}'},
        {'text': '🏠 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  /// Reçeteye Ait Açık Siparişler ve Hat Durumu
  TelegramBotResponse _handleRecipeOrders(RecipeModel recipe) {
    final normName = _normalizeKey(recipe.name);
    final activeOrders = db.orders.where((o) =>
        _normalizeKey(o.recipeName) == normName || o.recipeName.toLowerCase() == recipe.name.toLowerCase()).toList();
    final activeWos = db.workOrders.where((w) =>
        _normalizeKey(w.recipeName) == normName || w.recipeName.toLowerCase() == recipe.name.toLowerCase()).toList();
    final readyLots = db.lots.where((l) =>
        l.isInWarehouse && (_normalizeKey(l.recipeName) == normName || l.recipeName.toLowerCase() == recipe.name.toLowerCase())).toList();

    final buffer = StringBuffer()..writeln('📦 *REÇETE İŞ & SİPARİŞ DURUMU:* *${recipe.name}*\n');

    buffer.writeln('🚚 *Mamul Depo:*');
    if (readyLots.isEmpty) {
      buffer.writeln('• Depoda sevke hazır lot bulunmuyor.');
    } else {
      final totalReady = readyLots.fold<double>(0.0, (s, l) => s + l.netWeightKg);
      buffer.writeln('• Hazır Lot: *${Formatters.formatKg(totalReady)}* (${readyLots.length} lot)');
    }

    buffer.writeln('\n🏭 *Hattaki İş Emirleri:*');
    if (activeWos.isEmpty) {
      buffer.writeln('• Aktif çalışan iş emri yok.');
    } else {
      for (final w in activeWos.take(3)) {
        buffer.writeln('• Hat: *${w.lineId}* | ${Formatters.formatKg(w.currentProducedKg)} / ${Formatters.formatKg(w.assignedTargetKg)} kg');
      }
    }

    buffer.writeln('\n📝 *Açık Müşteri Siparişleri:*');
    if (activeOrders.isEmpty) {
      buffer.writeln('• Bu reçeteye ait açık sipariş bulunmuyor.');
    } else {
      for (final o in activeOrders.take(4)) {
        buffer.writeln('• *${o.customerName}*: Kalan ${Formatters.formatKg(o.remainingProductionKg)} kg (Termin: ${Formatters.formatDate(o.dueDate)})');
      }
    }

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '💰 Maliyet Hesapla', 'callback_data': 'rc_cost:${recipe.recipeId}'},
        {'text': '📋 Bileşenler', 'callback_data': 'rc_items:${recipe.recipeId}'},
      ],
      [
        {'text': '🔙 Reçete Kartı', 'callback_data': 'rc_m:${recipe.recipeId}'},
        {'text': '🏠 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  /// Hammadde Detaylı Stok Raporu
  TelegramBotResponse _handleMaterialStockDetail(RawMaterialModel m) {
    final phys = m.stock.physicalKg;
    final res = m.stock.reservedKg;
    final avail = m.stock.netAvailableKg;
    final shortageKg = db.getMaterialShortageKg(m);

    final buffer = StringBuffer()..writeln('📊 *DETAYLI DEPO STOK BİLGİSİ:* *${m.name}*\n');
    buffer.writeln('• Hammadde Kodu: `${m.materialId}`');
    buffer.writeln('• Kategori: *${m.category}* | Marka: *${m.brand.isNotEmpty ? m.brand : "-"}*');
    buffer.writeln('• Fiziki Depo Miktarı: *${Formatters.formatKg(phys)}* (${Formatters.formatTon(phys)})');
    buffer.writeln('• Siparişlere Bağlı Rezerve: *${Formatters.formatKg(res)}*');
    buffer.writeln('• *Net Kullanılabilir Stok:* *${Formatters.formatKg(avail)}* (${Formatters.formatTon(avail)})');
    buffer.writeln('• Kritik Güvenlik Eşiği: ${Formatters.formatKg(m.criticalStockThresholdKg)}');

    if (shortageKg > 0) {
      buffer.writeln('\n🚨 *SİPARİŞ AÇIĞI (MRP UYARISI):*');
      buffer.writeln('Bu hammaddeden üretim için *${Formatters.formatKg(shortageKg)} açık* bulunmaktadır!');
    } else if (m.isCritical) {
      buffer.writeln('\n⚠️ *DİKKAT:* Stok miktarı kritik güvenlik eşiğinin altındadır.');
    } else {
      buffer.writeln('\n🟢 *Stok Yeterli:* Depo seviyesi kritik eşiğin üzerindedir.');
    }

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '🧪 Kullanıldığı Reçeteler', 'callback_data': 'mat_rec:${m.materialId}'},
        {'text': '💵 Fiyat Bilgisi & Güncelleme', 'callback_data': 'mat_prc:${m.materialId}'},
      ],
      [
        {'text': '🔙 Hammadde Kartı', 'callback_data': 'mat_m:${m.materialId}'},
        {'text': '🏠 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  /// Hammaddenin Kullanıldığı Reçeteler
  TelegramBotResponse _handleMaterialRecipes(RawMaterialModel m) {
    final normName = _normalizeKey(m.name);
    final usingRecipes = db.recipes.where((r) {
      return r.items.any((it) => it.materialId == m.materialId || _normalizeKey(it.name) == normName || it.name.toLowerCase() == m.name.toLowerCase());
    }).toList();

    final buffer = StringBuffer()..writeln('🧪 *${m.name} KULLANILDIĞI REÇETELER:*\n');
    buffer.writeln('Toplam *${usingRecipes.length} reçete* formülasyonunda yer almaktadır:\n');

    if (usingRecipes.isEmpty) {
      buffer.writeln('• Bu hammadde şu anda hiçbir reçetede kullanılmamaktadır.');
    } else {
      for (final r in usingRecipes.take(8)) {
        final item = r.items.firstWhere((it) => it.materialId == m.materialId || _normalizeKey(it.name) == normName || it.name.toLowerCase() == m.name.toLowerCase());
        final pct = r.totalBatchKg > 0 ? ((item.amountKg / r.totalBatchKg) * 100).toStringAsFixed(1) : '0';
        buffer.writeln('• *${r.name}* [${r.customerName}]: %$pct (${Formatters.formatKg(item.amountKg)})');
      }
      if (usingRecipes.length > 8) {
        buffer.writeln('\n_...ve ${usingRecipes.length - 8} reçete daha._');
      }
    }

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📊 Depo Stoğu', 'callback_data': 'mat_stk:${m.materialId}'},
        {'text': '💵 Fiyat Güncelle', 'callback_data': 'mat_prc:${m.materialId}'},
      ],
      [
        {'text': '🔙 Hammadde Kartı', 'callback_data': 'mat_m:${m.materialId}'},
        {'text': '🏠 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  /// Hammadde Fiyat Bilgisi ve Hızlı Güncelleme Rehberi
  TelegramBotResponse _handleMaterialPriceInfo(RawMaterialModel m) {
    final tryPrice = m.currentMarketPrice * db.usdTrySell;
    final index = db.rawMaterials.indexWhere((x) => x.materialId == m.materialId);
    final code = index >= 0 ? "F${index + 1}" : "";

    final buffer = StringBuffer()..writeln('💵 *HAMMADDE FİYAT BİLGİSİ:* *${m.name}*\n');
    buffer.writeln('• Güncel Piyasa Fiyatı: *\$${m.currentMarketPrice.toStringAsFixed(2)} / kg*');
    buffer.writeln('• TL Karşılığı: *₺${tryPrice.toStringAsFixed(2)} / kg* (Kur: ${db.usdTrySell.toStringAsFixed(2)})');
    if (code.isNotEmpty) {
      buffer.writeln('• Hızlı Güncelleme Kodu: `$code`');
    }

    buffer.writeln('\n⚡ *Bu Hammaddenin Fiyatını Nasıl Güncellersiniz?*');
    buffer.writeln('Sohbete doğrudan yeni fiyatı yazmanız yeterlidir:');
    buffer.writeln('• `${m.name} 1.85`');
    if (code.isNotEmpty) {
      buffer.writeln('• `$code 1.85`');
    }
    buffer.writeln('\n_Fiyat güncellendiğinde tüm bağlı reçetelerin maliyetleri anında yeniden hesaplanır._');

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📊 Depo Stoğu', 'callback_data': 'mat_stk:${m.materialId}'},
        {'text': '🧪 Reçeteler', 'callback_data': 'mat_rec:${m.materialId}'},
      ],
      [
        {'text': '🔙 Hammadde Kartı', 'callback_data': 'mat_m:${m.materialId}'},
        {'text': '🏠 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  /// Müşteri Açık Siparişleri
  TelegramBotResponse _handleCustomerOrders(CustomerModel c) {
    final custOrders = db.orders.where((o) => o.customerId == c.customerId && o.status != 'COMPLETED').toList();

    final buffer = StringBuffer()..writeln('📦 *MÜŞTERİ SİPARİŞLERİ:* *${c.name}*\n');
    if (custOrders.isEmpty) {
      buffer.writeln('• Bu müşteriye ait açık sipariş bulunmamaktadır.');
    } else {
      buffer.writeln('Toplam *${custOrders.length} adet* aktif sipariş sırada bekliyor:\n');
      for (final o in custOrders) {
        final pct = o.targetAmountKg > 0 ? ((o.producedAmountKg / o.targetAmountKg) * 100).toStringAsFixed(0) : '0';
        buffer.writeln('• *${o.recipeName}* (${o.orderId}):');
        buffer.writeln('  Hedef: ${Formatters.formatKg(o.targetAmountKg)} | Kalan: ${Formatters.formatKg(o.remainingProductionKg)} (%$pct)');
        buffer.writeln('  Termin: ${Formatters.formatDate(o.dueDate)}');
      }
    }

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📑 Hesap Ekstresi', 'callback_data': 'cust_st:${c.customerId}'},
        {'text': '🧪 Özel Reçeteleri', 'callback_data': 'cust_rec:${c.customerId}'},
      ],
      [
        {'text': '🔙 Cari Kartı', 'callback_data': 'cust_m:${c.customerId}'},
        {'text': '🏠 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  /// Müşteriye Özel Reçeteler
  TelegramBotResponse _handleCustomerRecipes(CustomerModel c) {
    final normName = _normalizeKey(c.name);
    final custRecipes = db.recipes.where((r) {
      return _normalizeKey(r.customerName).contains(normName) || normName.contains(_normalizeKey(r.customerName));
    }).toList();

    final buffer = StringBuffer()..writeln('🧪 *MÜŞTERİYE ÖZEL REÇETELER:* *${c.name}*\n');
    if (custRecipes.isEmpty) {
      buffer.writeln('• Bu müşteriye özel kayıtlı reçete formülasyonu bulunamadı.');
    } else {
      buffer.writeln('Kayıtlı *${custRecipes.length} reçete* bulundu:\n');
      for (final r in custRecipes.take(6)) {
        double totalBatchCostUsd = 0.0;
        for (final item in r.items) {
          final mat = db.rawMaterials.where((m) => m.materialId == item.materialId || m.name.toLowerCase() == item.name.toLowerCase()).firstOrNull;
          final unitPrice = mat?.currentMarketPrice ?? 0.0;
          totalBatchCostUsd += (item.amountKg * unitPrice);
        }
        final unitCostKg = r.totalBatchKg > 0 ? (totalBatchCostUsd / r.totalBatchKg) : 0.0;
        buffer.writeln('• *${r.name}* [${r.measuredShore} • ${r.color}]: *\$${unitCostKg.toStringAsFixed(3)} / kg*');
      }
      if (custRecipes.length > 6) {
        buffer.writeln('\n_...ve ${custRecipes.length - 6} reçete daha._');
      }
    }

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📑 Hesap Ekstresi', 'callback_data': 'cust_st:${c.customerId}'},
        {'text': '📦 Açık Siparişleri', 'callback_data': 'cust_ord:${c.customerId}'},
      ],
      [
        {'text': '🔙 Cari Kartı', 'callback_data': 'cust_m:${c.customerId}'},
        {'text': '🏠 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: buffer.toString(),
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  // =========================================================================
  // 5. STANDART MENÜ RAPORLARI (STOK, ÜRETİM, SİPARİŞ, MALİYET, CARİ, FİYAT)
  // =========================================================================

  TelegramBotResponse _buildMainMenuResponse() {
    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📦 1. Stok Durumu', 'callback_data': 'menu:stk'},
        {'text': '⚙️ 2. Hatlar & Üretim', 'callback_data': 'menu:prod'},
      ],
      [
        {'text': '🚚 3. Sipariş & Sevk', 'callback_data': 'menu:ord'},
        {'text': '💰 4. Reçete Maliyet', 'callback_data': 'menu:cost'},
      ],
      [
        {'text': '🏢 5. Cari & Bakiye', 'callback_data': 'menu:cust'},
        {'text': '💵 6. Fiyat Listesi', 'callback_data': 'menu:prices'},
      ],
    ];

    return TelegramBotResponse(
      message: '🏭 *EKMEN POLİMER ERP - YÖNETİCİ ASİSTANI*\n\n'
          'Hoş geldiniz. Fabrika canlı verileri ve satış analitiği için aşağıdaki butonlara dokunabilir veya doğrudan soru sorabilirsiniz:\n\n'
          '1️⃣ *1 - STOK DURUMU:* Hammadde ve silo stok seviyeleri\n'
          '2️⃣ *2 - ÜRETİM & İŞ EMİRLERİ:* Hat durumları, çalışan ve bekleyen iş emirleri\n'
          '3️⃣ *3 - SİPARİŞ & SEVKİYAT:* Aktif siparişler ve hazır mamul lotları\n'
          '4️⃣ *4 - REÇETE MALİYET:* Reçetelerin güncel hammadde maliyeti\n'
          '5️⃣ *5 - CARİ HESAP:* Müşteri bakiyeleri ve son işlemler\n'
          '6️⃣ *6 - HAMMADDE FİYATLARI:* Güncel piyasa fiyatları & anında güncelleme\n\n'
          '💡 *Doğrudan İsim Arayabilirsiniz:* `ekp 715`, `k70`, `pvc`, `delta`, `özcanlar`',
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  TelegramBotResponse _handleStockQuery() {
    if (db.rawMaterials.isEmpty) {
      return const TelegramBotResponse(
        message: '📦 Depoda kayıtlı herhangi bir hammadde kartı bulunamadı.',
        isAuthorized: true,
      );
    }

    final totalPhysKg = db.rawMaterials.fold<double>(0.0, (s, m) => s + m.stock.physicalKg);
    final totalResKg = db.rawMaterials.fold<double>(0.0, (s, m) => s + m.stock.reservedKg);
    final totalNetKg = db.rawMaterials.fold<double>(0.0, (s, m) => s + m.stock.netAvailableKg);

    final shortages = db.getMaterialsWithShortage();
    final criticals = db.rawMaterials.where((m) => m.isCritical).toList();

    final Map<String, double> catKg = {};
    final Map<String, int> catCounts = {};
    for (final m in db.rawMaterials) {
      final cat = m.category.isNotEmpty ? m.category : 'Genel';
      catKg[cat] = (catKg[cat] ?? 0.0) + m.stock.physicalKg;
      catCounts[cat] = (catCounts[cat] ?? 0) + 1;
    }

    final buffer = StringBuffer()..writeln('📦 *1. CANLI HAMMADDE VE DEPO STOKLARI*\n');
    buffer.writeln('📊 *GENEL DEPO GÖRÜNÜMÜ:*');
    buffer.writeln('• Toplam Kayıtlı Hammadde: *${db.rawMaterials.length} Kalem*');
    buffer.writeln('• Toplam Fiziki Depo Stoğu: *${Formatters.formatTon(totalPhysKg)}* (${Formatters.formatKg(totalPhysKg)})');
    buffer.writeln('• Siparişlere Rezerve: *${Formatters.formatTon(totalResKg)}*');
    buffer.writeln('• *Net Serbest Stok:* *${Formatters.formatTon(totalNetKg)}*\n');

    buffer.writeln('🏷️ *KATEGORİ BAZLI STOK DAĞILIMI:*');
    final sortedCats = catKg.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    for (final entry in sortedCats.take(8)) {
      buffer.writeln('• *${entry.key}:* ${Formatters.formatTon(entry.value)} (${catCounts[entry.key]} çeşit)');
    }

    if (shortages.isNotEmpty) {
      buffer.writeln('\n📋 *SİPARİŞ KARŞILAMA AÇIĞI (MRP Alarmları):*');
      for (final m in shortages.take(5)) {
        final shortKg = db.getMaterialShortageKg(m);
        buffer.writeln('⚠️ *${m.name}:* Açık ${Formatters.formatKg(shortKg)} (Net: ${Formatters.formatKg(m.stock.netAvailableKg)})');
      }
      if (shortages.length > 5) {
        buffer.writeln('_(Toplam ${shortages.length} hammadde açığı mevcut)_');
      }
    } else if (criticals.isNotEmpty) {
      buffer.writeln('\n⚠️ *EŞİK ALTI KRİTİK HAMMADDELER (${criticals.length} Adet):*');
      for (final m in criticals.take(5)) {
        buffer.writeln('• *${m.name}:* ${Formatters.formatKg(m.stock.physicalKg)} / Eşik: ${Formatters.formatKg(m.criticalStockThresholdKg)}');
      }
      if (criticals.length > 5) {
        buffer.writeln('_(Toplam ${criticals.length} hammadde kritik eşik altında)_');
      }
    }

    buffer.writeln('\n🔍 *Tekil Hammadde İncelemek İçin:* Adını yazınız (Örn: `pvc`, `k70`, `dotp`, `kalsit`).');

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '💵 Fiyat Listesi', 'callback_data': 'menu:prices'},
        {'text': '⚙️ Üretim Hatları', 'callback_data': 'menu:prod'},
      ],
      [
        {'text': '🔙 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(message: buffer.toString(), isAuthorized: true, inlineKeyboard: keyboard);
  }

  TelegramBotResponse _handleProductionQuery(String query) {
    if (db.machines.isEmpty) {
      return const TelegramBotResponse(
        message: '⚙️ Sistemde tanımlı ekstrüder makine hattı bulunmuyor.',
        isAuthorized: true,
      );
    }

    final buffer = StringBuffer()..writeln('⚙️ *2. EKSTRÜDER HATLARI VE İŞ EMİRLERİ DURUMU:*');

    final runningWoList = <WorkOrderModel>[];
    for (final m in db.machines) {
      final activeWo = db.workOrders.where((w) =>
          (w.lineId == m.name || w.workOrderId == m.currentWorkOrderId) &&
          w.status != 'COMPLETED' &&
          w.status != 'ARCHIVED').firstOrNull;

      final isRunning = m.status == 'ACTIVE' || activeWo != null;
      if (activeWo != null) runningWoList.add(activeWo);

      final liveEff = m.liveCalculatedEfficiency > 0 ? m.liveCalculatedEfficiency : m.capacityKgPerHour;

      buffer.writeln(
        '\n🏭 *${m.name}* -> ${isRunning ? "🟢 ÇALIŞIYOR" : "⚪ BOŞTA/BEKLEMEDE"}\n'
        '• Anlık Hız / Kapasite: ${liveEff.toStringAsFixed(0)} kg/saat',
      );

      if (activeWo != null) {
        final pct = activeWo.assignedTargetKg > 0 ? ((activeWo.currentProducedKg / activeWo.assignedTargetKg) * 100).toStringAsFixed(0) : '0';
        buffer.writeln(
          '• Aktif İş Emri: `${activeWo.workOrderId}` (${activeWo.customerName})\n'
          '• Reçete: ${activeWo.recipeName}\n'
          '• Üretim: ${Formatters.formatKg(activeWo.currentProducedKg)} / ${Formatters.formatKg(activeWo.assignedTargetKg)} (%$pct)\n'
          '• Operatör: ${activeWo.assignedOperator}',
        );
      }
    }

    final runningIds = runningWoList.map((w) => w.workOrderId).toSet();
    final pendingWorkOrders = db.workOrders.where((w) =>
        w.status != 'COMPLETED' &&
        w.status != 'ARCHIVED' &&
        !runningIds.contains(w.workOrderId) &&
        w.currentProducedKg < w.assignedTargetKg).toList();

    buffer.writeln('\n⏳ *Hatta Girmeyi Bekleyen İş Emirleri (${pendingWorkOrders.length} Adet):*');
    if (pendingWorkOrders.isEmpty) {
      buffer.writeln('• Sırada bekleyen boş iş emri yok.');
    } else {
      for (final p in pendingWorkOrders.take(5)) {
        buffer.writeln('• `${p.workOrderId}` - ${p.customerName} | ${p.recipeName} (${Formatters.formatKg(p.assignedTargetKg)})');
      }
    }

    final totalProducedKg = db.workOrders.fold<double>(0.0, (s, w) => s + w.currentProducedKg);
    buffer.writeln('\n📊 *Toplam Kümülatif Üretim:* ${Formatters.formatKg(totalProducedKg)}');

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '🚚 Sipariş & Sevkiyat', 'callback_data': 'menu:ord'},
        {'text': '📦 Stok Durumu', 'callback_data': 'menu:stk'},
      ],
      [
        {'text': '🔙 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(message: buffer.toString(), isAuthorized: true, inlineKeyboard: keyboard);
  }

  TelegramBotResponse _handleOrdersAndShipmentQuery(String query) {
    final activeOrders = db.orders.where((o) => o.status != 'COMPLETED' && o.status != 'CANCELLED').toList();
    final readyLots = db.lots.where((l) => l.isInWarehouse).toList();
    final shippedLots = db.lots.where((l) => l.isShipped).toList();

    final totalReadyKg = readyLots.fold<double>(0.0, (s, l) => s + l.netWeightKg);
    final totalShippedKg = shippedLots.fold<double>(0.0, (s, l) => s + l.netWeightKg);

    final buffer = StringBuffer()..writeln('📋 *3. SİPARİŞLER VE SEVKİYAT DURUMU:*');

    buffer.writeln('\n📦 *MAMUL DEPO:*');
    buffer.writeln('• *Depoda Sevke Hazır:* ${Formatters.formatKg(totalReadyKg)} (${readyLots.length} Adet Lot)');
    buffer.writeln('• *Kümülatif Sevk Edilen:* ${Formatters.formatKg(totalShippedKg)} (${shippedLots.length} Adet Lot)');

    if (readyLots.isNotEmpty) {
      buffer.writeln('\n🚛 *Depodaki Hazır Lotlar (İlk 4):*');
      for (final l in readyLots.take(4)) {
        buffer.writeln('• Lot: `${l.lotNumber}` - ${l.recipeName} (${Formatters.formatKg(l.netWeightKg)})');
      }
    }

    buffer.writeln('\n📝 *AÇIK MÜŞTERİ SİPARİŞLERİ (${activeOrders.length} Adet):*');
    if (activeOrders.isEmpty) {
      buffer.writeln('• Bekleyen açık sipariş bulunmuyor.');
    } else {
      for (final o in activeOrders.take(5)) {
        buffer.writeln(
          '• *${o.customerName}* (${o.orderId}):\n'
          '   Ürün: ${o.recipeName} | Kalan: ${Formatters.formatKg(o.remainingProductionKg)} | Termin: ${Formatters.formatDate(o.dueDate)}',
        );
      }
    }

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '⚙️ Üretim Hatları', 'callback_data': 'menu:prod'},
        {'text': '🏢 Cari Hesaplar', 'callback_data': 'menu:cust'},
      ],
      [
        {'text': '🔙 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(message: buffer.toString(), isAuthorized: true, inlineKeyboard: keyboard);
  }

  TelegramBotResponse _handleRecipeCostQuery(String query, {String? chatId}) {
    if (db.recipes.isEmpty) {
      return const TelegramBotResponse(
        message: '⚠️ Sistemde kayıtlı reçete formülasyonu bulunamadı.',
        isAuthorized: true,
      );
    }

    var cleanSearch = query
        .replaceAll('maliyeti', '')
        .replaceAll('maliyet', '')
        .replaceAll('reçete fiyatı', '')
        .replaceAll('recete fiyati', '')
        .replaceAll('fiyatı', '')
        .replaceAll('fiyati', '')
        .replaceAll('reçetesi', '')
        .replaceAll('recetesi', '')
        .replaceAll('reçete', '')
        .replaceAll('recete', '')
        .replaceAll('fiyat', '')
        .replaceAll('nedir', '')
        .replaceAll('hesapla', '')
        .replaceAll('kaç', '')
        .replaceAll('kac', '')
        .replaceAll('4', '')
        .trim();

    if (cleanSearch.isNotEmpty) {
      final matches = _findMatchingRecipes(cleanSearch);
      if (matches.length == 1) {
        return _handleRecipeDetailedCost(matches.first);
      } else if (matches.length > 1) {
        return _buildRecipeDisambiguation(matches, cleanSearch, chatId: chatId);
      } else {
        return TelegramBotResponse(
          message: '⚠️ *"$cleanSearch"* adına uygun bir reçete bulunamadı.\n\n'
              'Lütfen reçete adını veya kodunu kontrol ediniz (Örn: `EKP 715`, `K-70`, `Granül`, `Hortum`).\n'
              'Sistemde toplam *${db.recipes.length}* adet kayıtlı reçete mevcuttur.',
          isAuthorized: true,
          inlineKeyboard: [
            [{'text': '🔙 Ana Menü', 'callback_data': 'menu:main'}]
          ],
        );
      }
    }

    final buffer = StringBuffer()
      ..writeln('💰 *4. HIZLI REÇETE MALİYET HESAPLAMA*\n')
      ..writeln('Sistemde kayıtlı toplam *${db.recipes.length}* adet reçete mevcuttur.\n')
      ..writeln('📋 *Başlıca Reçeteler ve Güncel Maliyetleri:*');

    final List<List<Map<String, String>>> keyboard = [];
    for (final r in db.recipes.take(5)) {
      double totalBatchCostUsd = 0.0;
      for (final item in r.items) {
        final mat = db.rawMaterials.where((m) => m.materialId == item.materialId || m.name.toLowerCase() == item.name.toLowerCase()).firstOrNull;
        final unitPrice = mat?.currentMarketPrice ?? 0.0;
        totalBatchCostUsd += (item.amountKg * unitPrice);
      }
      final unitCostKg = r.totalBatchKg > 0 ? (totalBatchCostUsd / r.totalBatchKg) : 0.0;
      final unitCostTry = unitCostKg * db.usdTrySell;
      buffer.writeln('• *${r.name}* [${r.measuredShore}]: *\$${unitCostKg.toStringAsFixed(3)} / kg* (≈ ₺${unitCostTry.toStringAsFixed(2)})');

      keyboard.add([
        {'text': '🔍 ${r.name} Detayı', 'callback_data': 'rc_m:${r.recipeId}'}
      ]);
    }

    buffer.writeln('\n🔍 *Herhangi Bir Reçeteyi Aramak İçin:*');
    buffer.writeln('Doğrudan adını veya kodunu yazınız (Örn: `ekp 715`, `k70`, `hortum`, `şeffaf`).');
    keyboard.add([{'text': '🔙 Ana Menü', 'callback_data': 'menu:main'}]);

    return TelegramBotResponse(message: buffer.toString(), isAuthorized: true, inlineKeyboard: keyboard);
  }

  TelegramBotResponse _handleRawMaterialPriceListQuery() {
    if (db.rawMaterials.isEmpty) {
      return const TelegramBotResponse(
        message: '📦 Depoda kayıtlı hammadde bulunamadı.',
        isAuthorized: true,
      );
    }

    final buffer = StringBuffer()..writeln('📋 *6. GÜNCEL HAMMADDE PİYASA FİYATLARI*\n');
    buffer.writeln('Sistemde toplam *${db.rawMaterials.length}* hammadde kartı kayıtlıdır.\n');
    buffer.writeln('🔹 *Başlıca Hammaddeler ve Güncel Fiyatlar:*');

    final displayCount = db.rawMaterials.length > 12 ? 12 : db.rawMaterials.length;
    for (int i = 0; i < displayCount; i++) {
      final mat = db.rawMaterials[i];
      final num = i + 1;
      final tryEq = mat.currentMarketPrice * db.usdTrySell;
      buffer.writeln('🔹 *[F$num]* *${mat.name}*: \$${mat.currentMarketPrice.toStringAsFixed(2)} / kg (≈ ₺${tryEq.toStringAsFixed(2)})');
    }

    if (db.rawMaterials.length > displayCount) {
      buffer.writeln('\n_...ve ${db.rawMaterials.length - displayCount} hammadde daha kayıtlıdır._');
    }

    buffer.writeln('\n⚡ *HIZLI GÜNCELLEME YÖNTEMLERİ:*');
    buffer.writeln('1️⃣ *Kısa Kod ile:* `F1 1.85` (1. sıradaki hammaddeyi günceller)');
    buffer.writeln('2️⃣ *Doğal İsim ile:* `k70 1.85`, `pvck70 1.85`, `dotp 1.42`');
    buffer.writeln('3️⃣ *Arama İçin:* Hammadde adını yazın (Örn: `pvc`, `dotp`)');

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📦 Stok Durumu', 'callback_data': 'menu:stk'},
        {'text': '💰 Reçete Maliyetleri', 'callback_data': 'menu:cost'},
      ],
      [
        {'text': '🔙 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(message: buffer.toString(), isAuthorized: true, inlineKeyboard: keyboard);
  }

  TelegramBotResponse _applyRawMaterialPriceUpdate(RawMaterialModel mat, double newPrice) {
    final oldPrice = mat.currentMarketPrice;
    db.updateRawMaterialPrice(mat.materialId, newPrice);

    final tryEquivalent = newPrice * db.usdTrySell;

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '🧪 Kullanıldığı Reçeteler', 'callback_data': 'mat_rec:${mat.materialId}'},
        {'text': '📊 Depo Stoğu', 'callback_data': 'mat_stk:${mat.materialId}'},
      ],
      [
        {'text': '🔙 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(
      message: '✅ *HAMMADDE FİYATI GÜNCELLENDİ!*\n\n'
          '• Hammadde: *${mat.name}*\n'
          '• Eski Fiyat: \$${oldPrice.toStringAsFixed(2)} / kg\n'
          '• *Yeni Fiyat:* *\$${newPrice.toStringAsFixed(2)} / kg* (₺${tryEquivalent.toStringAsFixed(2)} / kg)\n\n'
          '🧪 İlgili tüm reçetelerin canlı maliyetleri otomatik olarak yeni fiyata göre güncellendi.',
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  TelegramBotResponse? _tryHandleNaturalPriceUpdate(String text) {
    var clean = text.trim();
    if (clean.startsWith('/fiyat_guncelle') || clean.startsWith('fiyat guncelle') || clean.startsWith('fiyat güncelle')) {
      clean = clean.replaceFirst(RegExp(r'^(/fiyat_guncelle|fiyat guncelle|fiyat güncelle)\s*', caseSensitive: false), '');
    }

    final regex = RegExp(r'^(.*?)(?:\s*(?:=|:|fiyat[ıi]?|yap)?\s+)(\d+[.,]?\d*)\s*(?:tl|usd|\$|yap)?$', caseSensitive: false);
    final match = regex.firstMatch(clean);
    if (match == null) return null;

    final rawNamePart = match.group(1)!.trim();
    final rawPricePart = match.group(2)!.trim().replaceAll(',', '.');

    if (rawNamePart.isEmpty) return null;

    final price = double.tryParse(rawPricePart);
    if (price == null || price <= 0) return null;

    final targetMat = _findMatchingMaterials(rawNamePart).firstOrNull;
    if (targetMat != null) {
      return _applyRawMaterialPriceUpdate(targetMat, price);
    }

    return null;
  }

  TelegramBotResponse _handlePriceUpdateCommand(String rawText) {
    final res = _tryHandleNaturalPriceUpdate(rawText);
    if (res != null) return res;

    return const TelegramBotResponse(
      message: '⚠️ Fiyat güncellemesi anlaşılamadı!\n\n'
          '💡 *Kolay Kullanım:*\n'
          '• `k70 1.85`\n'
          '• `dotp 1.40`\n'
          '• `F1 1.85` (Numaraları görmek için `6` yazınız)',
      isAuthorized: true,
      inlineKeyboard: [
        [{'text': '💵 Fiyat Listesini Gör', 'callback_data': 'menu:prices'}]
      ],
    );
  }

  TelegramBotResponse _handleCustomerStatementQuery(String query, {String? chatId}) {
    if (db.customers.isEmpty) {
      return const TelegramBotResponse(
        message: '📋 Sistemde kayıtlı cari hesap bulunamadı.',
        isAuthorized: true,
      );
    }

    var cleanSearch = query
        .replaceAll('ekstresi', '')
        .replaceAll('ekstre', '')
        .replaceAll('bakiye', '')
        .replaceAll('bakiyesi', '')
        .replaceAll('cari', '')
        .replaceAll('gönder', '')
        .replaceAll('gonder', '')
        .replaceAll('5', '')
        .trim();

    if (cleanSearch.isNotEmpty) {
      final matches = _findMatchingCustomers(cleanSearch);
      if (matches.length == 1) {
        return _generateCustomerSummary(matches.first);
      } else if (matches.length > 1) {
        return _buildCustomerDisambiguation(matches, cleanSearch, chatId: chatId);
      }
    }

    final buffer = StringBuffer()
      ..writeln('🏢 *5. MÜŞTERİ CARİ HESAP ÖZETLERİ*\n')
      ..writeln('Aşağıdaki carilerden birini seçebilir veya adını yazabilirsiniz:\n');

    final List<List<Map<String, String>>> keyboard = [];
    for (final c in db.customers.take(6)) {
      final bal = c.calculatedBalance;
      final balStatus = bal > 0 ? "Borçlu" : bal < 0 ? "Alacaklı" : "Sıfır";
      buffer.writeln('• *${c.name}* [${c.type}]: ${Formatters.formatCurrency(bal.abs(), symbol: c.defaultCurrency)} ($balStatus)');

      var btnTitle = '🏢 ${c.name}';
      if (btnTitle.length > 30) btnTitle = '${btnTitle.substring(0, 28)}..';
      keyboard.add([
        {'text': btnTitle, 'callback_data': 'cust_m:${c.customerId}'}
      ]);
    }

    buffer.writeln('\n💡 *Detay İçin:* Müşteri adını yazabilirsiniz (Örn: `Özcanlar cari`).');
    keyboard.add([{'text': '🔙 Ana Menü', 'callback_data': 'menu:main'}]);

    return TelegramBotResponse(message: buffer.toString(), isAuthorized: true, inlineKeyboard: keyboard);
  }

  TelegramBotResponse _generateCustomerSummary(CustomerModel cust) {
    final buffer = StringBuffer()..writeln('🏢 *CARİ HESAP EKSTRESİ:* *${cust.name}*');
    buffer.writeln('• Vergi No / Daire: ${cust.taxNo.isNotEmpty ? cust.taxNo : "-"} / ${cust.taxOffice}');
    buffer.writeln('• Şehir: ${cust.city.isNotEmpty ? cust.city : "-"} | Cari Tipi: ${cust.type} | Para Birimi: ${cust.defaultCurrency}\n');

    final bal = cust.calculatedBalance;
    final totalDebit = cust.transactions.fold<double>(0.0, (sum, t) => sum + t.debit);
    final totalCredit = cust.transactions.fold<double>(0.0, (sum, t) => sum + t.credit);
    buffer.writeln('💰 *GÜNCEL FİNANSAL DURUM:*');
    buffer.writeln('• Toplam Borç Kaydı: ${Formatters.formatCurrency(totalDebit, symbol: cust.defaultCurrency)}');
    buffer.writeln('• Toplam Alacak/Tahsilat: ${Formatters.formatCurrency(totalCredit, symbol: cust.defaultCurrency)}');
    buffer.writeln('• *NET BAKİYE:* *${Formatters.formatCurrency(bal.abs(), symbol: cust.defaultCurrency)}* (${bal >= 0 ? "Müşteri Borçlu 🟢" : "Müşteri Alacaklı 🔴"})');

    buffer.writeln('\n📑 *SON HESAP HAREKETLERİ (Son 3):*');
    if (cust.transactions.isEmpty) {
      buffer.writeln('• Henüz kayıtlı hesap hareketi bulunmuyor.');
    } else {
      final sortedTx = [...cust.transactions]..sort((a, b) => b.date.compareTo(a.date));
      for (final tx in sortedTx.take(3)) {
        final amountText = tx.debit > 0
            ? 'Borç: +${Formatters.formatCurrency(tx.debit, symbol: tx.currency)}'
            : 'Alacak: -${Formatters.formatCurrency(tx.credit, symbol: tx.currency)}';
        buffer.writeln('• ${Formatters.formatDate(tx.date)} | ${tx.type} | Belge: ${tx.documentNo} -> $amountText (${tx.description})');
      }
    }

    final custOrders = db.orders.where((o) => o.customerId == cust.customerId && o.status != 'COMPLETED').toList();
    if (custOrders.isNotEmpty) {
      buffer.writeln('\n📦 *Açık Siparişleri (${custOrders.length} Adet):*');
      for (final o in custOrders) {
        buffer.writeln('• ${o.recipeName}: ${Formatters.formatKg(o.remainingProductionKg)} kg bekliyor (Termin: ${Formatters.formatDate(o.dueDate)})');
      }
    }

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📦 Açık Siparişleri', 'callback_data': 'cust_ord:${cust.customerId}'},
        {'text': '🧪 Özel Reçeteleri', 'callback_data': 'cust_rec:${cust.customerId}'},
      ],
      [
        {'text': '🔙 Cari Kartı', 'callback_data': 'cust_m:${cust.customerId}'},
        {'text': '🏠 Ana Menü', 'callback_data': 'menu:main'},
      ],
    ];

    return TelegramBotResponse(message: buffer.toString(), isAuthorized: true, inlineKeyboard: keyboard);
  }

  TelegramBotResponse _handleGeneralSummaryQuery() {
    final totalStockKg = db.rawMaterials.fold<double>(0.0, (s, m) => s + m.stock.physicalKg);
    final activeMachines = db.machines.where((m) => m.status == 'ACTIVE').length;
    final readyLotsKg = db.lots.where((l) => l.isInWarehouse).fold<double>(0.0, (s, l) => s + l.netWeightKg);
    final activeOrders = db.orders.where((o) => o.status != 'COMPLETED').length;

    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📦 1. Stok', 'callback_data': 'menu:stk'},
        {'text': '⚙️ 2. Üretim', 'callback_data': 'menu:prod'},
      ],
      [
        {'text': '🚚 3. Sipariş/Sevk', 'callback_data': 'menu:ord'},
        {'text': '💰 4. Maliyet', 'callback_data': 'menu:cost'},
      ],
    ];

    return TelegramBotResponse(
      message: '🏭 *EKMEN POLİMER - ANLIK FABRİKA GÖSTERGE PANELİ*\n\n'
          '📦 *Hammadde Siloları:* Toplam ${Formatters.formatTon(totalStockKg)} hammadde mevcut\n'
          '⚙️ *Ekstrüderler:* ${db.machines.length} hattan $activeMachines adedi aktif çalışıyor\n'
          '🚚 *Mamul Depo:* ${Formatters.formatKg(readyLotsKg)} hazır granül sevk bekliyor\n'
          '📋 *Sipariş Havuzu:* $activeOrders aktif müşteri siparişi sırada\n\n'
          'Detaylar için aşağıdaki butonları kullanabilirsiniz:',
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  TelegramBotResponse _buildUnknownQueryResponse(String queryText) {
    final List<List<Map<String, String>>> keyboard = [
      [
        {'text': '📦 1. Stok Durumu', 'callback_data': 'menu:stk'},
        {'text': '⚙️ 2. Hatlar & Üretim', 'callback_data': 'menu:prod'},
      ],
      [
        {'text': '🚚 3. Sipariş & Sevk', 'callback_data': 'menu:ord'},
        {'text': '💰 4. Reçete Maliyet', 'callback_data': 'menu:cost'},
      ],
      [
        {'text': '🏢 5. Cari & Bakiye', 'callback_data': 'menu:cust'},
        {'text': '💵 6. Fiyat Listesi', 'callback_data': 'menu:prices'},
      ],
    ];

    return TelegramBotResponse(
      message: '🤖 *"$queryText"* ile eşleşen bir kayıt bulunamadı.\n\n'
          '💡 *Hızlı Arama İpuçları:*\n'
          '• Reçete için ad veya kod yazın: `ekp 715`, `k70`, `hortum`, `şeffaf`\n'
          '• Hammadde için ad yazın: `pvc`, `dotp`, `kalsit`, `stabilizatör`\n'
          '• Cari hesap için firma adı: `özcanlar`, `delta`\n'
          '• Fiyat güncellemek için: `k70 1.85` veya `F1 1.85`\n\n'
          'Veya aşağıdaki ana menü butonlarından birini seçebilirsiniz:',
      isAuthorized: true,
      inlineKeyboard: keyboard,
    );
  }

  // =========================================================================
  // 6. ARAMA VE NORMALİZASYON YARDIMCILARI
  // =========================================================================

  List<RecipeModel> _findMatchingRecipes(String search) {
    final clean = search.trim().toLowerCase();
    if (clean.isEmpty) return [];

    final normSearch = _normalizeKey(clean);

    // 1. Kod veya tam isim eşleşmesi
    final exact = db.recipes.where((r) =>
        r.recipeId.toLowerCase() == clean ||
        r.name.toLowerCase() == clean ||
        _normalizeKey(r.recipeId) == normSearch ||
        _normalizeKey(r.name) == normSearch).toList();
    if (exact.isNotEmpty) return exact;

    // 2. İsim, kod veya müşteri içerenler
    final containsList = db.recipes.where((r) =>
        r.name.toLowerCase().contains(clean) ||
        r.recipeId.toLowerCase().contains(clean) ||
        r.customerName.toLowerCase().contains(clean) ||
        _normalizeKey(r.name).contains(normSearch) ||
        _normalizeKey(r.customerName).contains(normSearch)).toList();
    if (containsList.isNotEmpty) return containsList;

    // 3. Çoklu token araması
    final tokens = clean.split(RegExp(r'\s+')).where((t) => t.length > 1).toList();
    if (tokens.isNotEmpty) {
      final multiToken = db.recipes.where((r) {
        final fullStr = '${r.name} ${r.recipeId} ${r.customerName} ${r.color} ${r.measuredShore}'.toLowerCase();
        return tokens.every((t) => fullStr.contains(t) || _normalizeKey(fullStr).contains(_normalizeKey(t)));
      }).toList();
      if (multiToken.isNotEmpty) return multiToken;
    }

    return [];
  }

  List<RawMaterialModel> _findMatchingMaterials(String search) {
    final clean = search.trim().toLowerCase();
    if (clean.isEmpty) return [];

    final normSearch = _normalizeKey(clean);

    // 1. Kod veya tam isim eşleşmesi
    final exact = db.rawMaterials.where((m) =>
        m.materialId.toLowerCase() == clean ||
        m.name.toLowerCase() == clean ||
        _normalizeKey(m.materialId) == normSearch ||
        _normalizeKey(m.name) == normSearch).toList();
    if (exact.isNotEmpty) return exact;

    // 2. İsim veya kategori içerenler
    final containsList = db.rawMaterials.where((m) =>
        m.name.toLowerCase().contains(clean) ||
        m.materialId.toLowerCase().contains(clean) ||
        m.category.toLowerCase().contains(clean) ||
        m.brand.toLowerCase().contains(clean) ||
        _normalizeKey(m.name).contains(normSearch) ||
        _normalizeKey(m.category).contains(normSearch) ||
        _normalizeKey(m.brand).contains(normSearch)).toList();
    if (containsList.isNotEmpty) return containsList;

    // 3. Çoklu token araması
    final tokens = clean.split(RegExp(r'\s+')).where((t) => t.length > 1).toList();
    if (tokens.isNotEmpty) {
      final multiToken = db.rawMaterials.where((m) {
        final fullStr = '${m.name} ${m.category} ${m.brand}'.toLowerCase();
        return tokens.every((t) => fullStr.contains(t) || _normalizeKey(fullStr).contains(_normalizeKey(t)));
      }).toList();
      if (multiToken.isNotEmpty) return multiToken;
    }

    return [];
  }

  List<CustomerModel> _findMatchingCustomers(String search) {
    final clean = search.trim().toLowerCase();
    if (clean.isEmpty) return [];

    final normSearch = _normalizeKey(clean);

    // 1. Kod veya tam isim eşleşmesi
    final exact = db.customers.where((c) =>
        c.customerId.toLowerCase() == clean ||
        c.name.toLowerCase() == clean ||
        _normalizeKey(c.customerId) == normSearch ||
        _normalizeKey(c.name) == normSearch).toList();
    if (exact.isNotEmpty) return exact;

    // 2. İsim, şehir veya vergi no içerenler
    final containsList = db.customers.where((c) =>
        c.name.toLowerCase().contains(clean) ||
        c.customerId.toLowerCase().contains(clean) ||
        c.city.toLowerCase().contains(clean) ||
        _normalizeKey(c.name).contains(normSearch) ||
        _normalizeKey(c.city).contains(normSearch)).toList();
    if (containsList.isNotEmpty) return containsList;

    // 3. Çoklu token araması
    final tokens = clean.split(RegExp(r'\s+')).where((t) => t.length > 1).toList();
    if (tokens.isNotEmpty) {
      final multiToken = db.customers.where((c) {
        final fullStr = '${c.name} ${c.city} ${c.type}'.toLowerCase();
        return tokens.every((t) => fullStr.contains(t) || _normalizeKey(fullStr).contains(_normalizeKey(t)));
      }).toList();
      if (multiToken.isNotEmpty) return multiToken;
    }

    return [];
  }

  String _normalizeKey(String input) {
    return input
        .toLowerCase()
        .replaceAll(' ', '')
        .replaceAll('-', '')
        .replaceAll('_', '')
        .replaceAll('/', '')
        .replaceAll('.', '')
        .replaceAll('ı', 'i')
        .replaceAll('ö', 'o')
        .replaceAll('ü', 'u')
        .replaceAll('ş', 's')
        .replaceAll('ç', 'c')
        .replaceAll('ğ', 'g');
  }
}
