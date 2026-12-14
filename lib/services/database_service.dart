import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import '../models/raw_material_model.dart';
import '../models/recipe_model.dart';
import '../models/order_model.dart';
import '../models/work_order_model.dart';
import '../models/lot_model.dart';
import '../models/customer_model.dart';
import '../models/shipment_model.dart';
import '../models/audit_log_model.dart';
import '../models/machine_model.dart';
import '../models/stock_count_model.dart';
import '../models/finance_account_model.dart';
import '../models/cheque_model.dart';
import '../models/expense_model.dart';
import '../models/finance_transaction_model.dart';
import '../models/proforma_settings_model.dart';
import '../models/tds_templates_model.dart';
import 'currency_service.dart';
import 'telegram_bot_service.dart';

class DatabaseService extends ChangeNotifier {
  static final DatabaseService instance = DatabaseService._internal();
  DatabaseService._internal() {
    fetchLiveCurrencies();
  }

  // Döviz Kurları
  double usdTryBuy = 38.40;
  double usdTrySell = 38.65;
  double eurTryBuy = 41.80;
  double eurTrySell = 42.10;
  double eurUsd = 1.085;
  bool isCurrencyLive = false;
  DateTime lastCurrencyUpdate = DateTime.now();

  // Koleksiyonlar
  final List<RawMaterialModel> _rawMaterials = [];
  final List<RecipeModel> _recipes = [];
  final List<OrderModel> _orders = [];
  final List<WorkOrderModel> _workOrders = [];
  final List<LotModel> _lots = [];
  final List<CustomerModel> _customers = [];
  final List<ShipmentModel> _shipments = [];
  final List<AuditLogModel> _auditLogs = [];
  final List<MachineModel> _machines = [];
  final List<StockCountModel> _stockCounts = [];

  // Finans & Muhasebe Koleksiyonları
  final List<FinanceAccountModel> _financeAccounts = [];
  final List<ChequeModel> _cheques = [];
  final List<ExpenseModel> _expenses = [];
  final List<FinanceTransactionModel> _financeTransactions = [];
  final List<ProformaBankTemplate> _proformaBankTemplates = [];
  final List<ProformaPaymentConditionTemplate> _proformaPaymentTemplates = [];
  final List<ProformaDeliveryTypeTemplate> _proformaDeliveryTemplates = [];
  final List<TdsSnippetTemplate> _tdsTemplates = [];
  final List<String> _rawMaterialCategories = [
    'PVC Reçine',
    'Plastifiyan (DOTP/DOP)',
    'Isı Stabilizatörü',
    'Mineral Dolgu / Kalsit',
    'Boya & Masterbatch',
    'Kaydırıcı / Lubrikant',
    'Darbe Değiştirici',
    'Katkı / Yardımcı Malzemeler',
  ];
  final List<String> _recipePropertyTemplates = [
    'Yağ Dayanımı',
    'Soğuk Dayanımı (-25°C)',
    'UV Dayanımlı',
    'Alev Geciktirici (V0)',
    'ROHS / REACH Uyumlu',
    'Antistatik',
    'Gıdaya Uygun (FDA)',
    'Yüksek Darbe Mukavemeti',
    'Kablo Dış Kılıf Normu',
    'Medikal Sınıf',
  ];

  // Getters (List.unmodifiable)
  List<String> get rawMaterialCategories => List.unmodifiable(_rawMaterialCategories);
  List<String> get recipePropertyTemplates => List.unmodifiable(_recipePropertyTemplates);
  List<RawMaterialModel> get rawMaterials => List.unmodifiable(_rawMaterials);
  List<RecipeModel> get recipes => List.unmodifiable(_recipes);
  List<OrderModel> get orders => List.unmodifiable(_orders);
  List<WorkOrderModel> get workOrders => List.unmodifiable(_workOrders);
  List<LotModel> get lots => List.unmodifiable(_lots);
  List<CustomerModel> get customers => List.unmodifiable(_customers);
  List<ShipmentModel> get shipments => List.unmodifiable(_shipments);
  List<AuditLogModel> get auditLogs => List.unmodifiable(_auditLogs);
  List<MachineModel> get machines => List.unmodifiable(_machines);
  List<StockCountModel> get stockCounts => List.unmodifiable(_stockCounts);

  List<FinanceAccountModel> get financeAccounts => List.unmodifiable(_financeAccounts);
  List<ChequeModel> get cheques => List.unmodifiable(_cheques);
  List<ExpenseModel> get expenses => List.unmodifiable(_expenses);
  List<FinanceTransactionModel> get financeTransactions => List.unmodifiable(_financeTransactions);
  List<ProformaBankTemplate> get proformaBankTemplates => List.unmodifiable(_proformaBankTemplates);
  List<ProformaPaymentConditionTemplate> get proformaPaymentTemplates => List.unmodifiable(_proformaPaymentTemplates);
  List<ProformaDeliveryTypeTemplate> get proformaDeliveryTemplates => List.unmodifiable(_proformaDeliveryTemplates);
  List<TdsSnippetTemplate> get tdsTemplates => List.unmodifiable(_tdsTemplates);
  List<TdsSnippetTemplate> getTdsTemplatesByCategory(String category) =>
      _tdsTemplates.where((t) => t.category == category).toList();

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  // --- Telegram Entegrasyonu & Güvenlik Beyaz Listesi ---
  String _telegramBotToken = '';
  String _telegramChatId = '';
  final List<String> _telegramAllowedChatIds = [];
  bool _telegramNotifyCriticalStock = true;
  bool _telegramNotifyProductionComplete = true;
  bool _telegramNotifyShipment = true;
  bool _telegramNotifyStockCountDiff = true;

  bool _telegramIsPolling = false;
  int _telegramLastUpdateId = 0;
  Timer? _telegramPollTimer;

  String get telegramBotToken => _telegramBotToken;
  String get telegramChatId => _telegramChatId;
  List<String> get telegramAllowedChatIds => List.unmodifiable(_telegramAllowedChatIds);
  bool get telegramNotifyCriticalStock => _telegramNotifyCriticalStock;
  bool get telegramNotifyProductionComplete => _telegramNotifyProductionComplete;
  bool get telegramNotifyShipment => _telegramNotifyShipment;
  bool get telegramNotifyStockCountDiff => _telegramNotifyStockCountDiff;
  bool get telegramIsPolling => _telegramIsPolling;

  bool isChatIdAuthorized(String chatId) {
    final clean = chatId.trim();
    if (clean.isEmpty) return false;
    if (_telegramChatId.trim() == clean) return true;
    return _telegramAllowedChatIds.contains(clean);
  }

  Future<void> addAllowedChatId(String chatId) async {
    final clean = chatId.trim();
    if (clean.isNotEmpty && !_telegramAllowedChatIds.contains(clean)) {
      _telegramAllowedChatIds.add(clean);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('tg_allowed_chat_ids', _telegramAllowedChatIds);
      notifyListeners();
      try {
        FirebaseFirestore.instance.collection('settings').doc('telegram').set({
          'allowed_chat_ids': _telegramAllowedChatIds,
        }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving allowed chat ID: $e'));
      } catch (e) {
        debugPrint('addAllowedChatId init error: $e');
      }
    }
  }

  Future<void> removeAllowedChatId(String chatId) async {
    final clean = chatId.trim();
    if (_telegramAllowedChatIds.remove(clean)) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('tg_allowed_chat_ids', _telegramAllowedChatIds);
      notifyListeners();
      try {
        FirebaseFirestore.instance.collection('settings').doc('telegram').set({
          'allowed_chat_ids': _telegramAllowedChatIds,
        }, SetOptions(merge: true)).catchError((e) => debugPrint('Error removing allowed chat ID: $e'));
      } catch (e) {
        debugPrint('removeAllowedChatId init error: $e');
      }
    }
  }

  Future<void> saveTelegramSettings({
    required String botToken,
    required String chatId,
    required bool notifyCriticalStock,
    required bool notifyProductionComplete,
    required bool notifyShipment,
    required bool notifyStockCountDiff,
    List<String>? allowedChatIds,
  }) async {
    _telegramBotToken = botToken.trim();
    _telegramChatId = chatId.trim();
    _telegramNotifyCriticalStock = notifyCriticalStock;
    _telegramNotifyProductionComplete = notifyProductionComplete;
    _telegramNotifyShipment = notifyShipment;
    _telegramNotifyStockCountDiff = notifyStockCountDiff;
    if (allowedChatIds != null) {
      _telegramAllowedChatIds.clear();
      _telegramAllowedChatIds.addAll(allowedChatIds.map((e) => e.trim()).where((e) => e.isNotEmpty));
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tg_bot_token', _telegramBotToken);
    await prefs.setString('tg_chat_id', _telegramChatId);
    await prefs.setBool('tg_crit_stock', notifyCriticalStock);
    await prefs.setBool('tg_prod_comp', notifyProductionComplete);
    await prefs.setBool('tg_shipment', notifyShipment);
    await prefs.setBool('tg_count_diff', notifyStockCountDiff);
    await prefs.setStringList('tg_allowed_chat_ids', _telegramAllowedChatIds);
    notifyListeners();

    FirebaseFirestore.instance.collection('settings').doc('telegram').set({
      'bot_token': _telegramBotToken,
      'chat_id': _telegramChatId,
      'notify_crit_stock': notifyCriticalStock,
      'notify_prod_comp': notifyProductionComplete,
      'notify_shipment': notifyShipment,
      'notify_count_diff': notifyStockCountDiff,
      'allowed_chat_ids': _telegramAllowedChatIds,
      'updated_at': DateTime.now().toIso8601String(),
    }, SetOptions(merge: true)).catchError((e) => debugPrint('Firestore saveTelegramSettings error: $e'));
  }

  Future<bool> sendTelegramMessage(
    String messageText, {
    String? targetChatId,
    Map<String, dynamic>? replyMarkup,
  }) async {
    final token = _telegramBotToken.trim();
    final chatId = (targetChatId != null && targetChatId.isNotEmpty) ? targetChatId.trim() : _telegramChatId.trim();
    if (token.isEmpty || chatId.isEmpty) return false;

    // Telegram tek mesajda en fazla 4096 karakter kabul eder.
    // 3800 karakterden uzun mesajları otomatik olarak parçalayarak sırayla gönderelim.
    if (messageText.length > 3800) {
      final lines = messageText.split('\n');
      final chunkBuffer = StringBuffer();
      bool allSuccess = true;
      final List<String> chunks = [];

      for (final line in lines) {
        if (chunkBuffer.length + line.length + 1 > 3800) {
          chunks.add(chunkBuffer.toString());
          chunkBuffer.clear();
        }
        chunkBuffer.writeln(line);
      }
      if (chunkBuffer.isNotEmpty) {
        chunks.add(chunkBuffer.toString());
      }

      for (int i = 0; i < chunks.length; i++) {
        // replyMarkup son mesaja eklensin
        final markup = (i == chunks.length - 1) ? replyMarkup : null;
        final ok = await _sendSingleTelegramChunk(chunks[i], chatId: chatId, token: token, replyMarkup: markup);
        if (!ok) allSuccess = false;
      }
      return allSuccess;
    }

    return _sendSingleTelegramChunk(messageText, chatId: chatId, token: token, replyMarkup: replyMarkup);
  }

  Future<bool> _sendSingleTelegramChunk(
    String chunkText, {
    required String chatId,
    required String token,
    Map<String, dynamic>? replyMarkup,
  }) async {
    try {
      final url = Uri.parse('https://api.telegram.org/bot$token/sendMessage');
      final Map<String, dynamic> body = {
        'chat_id': chatId,
        'text': chunkText,
        'parse_mode': 'Markdown',
      };
      if (replyMarkup != null) {
        body['reply_markup'] = replyMarkup;
      }

      var resp = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );

      // Markdown formatlama hatası olursa (Telegram 400 Bad Request verir) düz metin olarak tekrar gönder
      if (resp.statusCode != 200) {
        body['text'] = chunkText.replaceAll('*', '').replaceAll('`', '').replaceAll('_', '');
        body.remove('parse_mode');
        resp = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        );
      }

      return resp.statusCode == 200;
    } catch (e) {
      debugPrint('Telegram send chunk error: $e');
      return false;
    }
  }

  void startTelegramListener() {
    if (_telegramIsPolling) return;
    if (_telegramBotToken.trim().isEmpty) return;
    _telegramIsPolling = true;
    notifyListeners();

    _telegramPollTimer?.cancel();
    _telegramPollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      _pollTelegramUpdates();
    });
    _pollTelegramUpdates();
  }

  void stopTelegramListener() {
    _telegramIsPolling = false;
    _telegramPollTimer?.cancel();
    _telegramPollTimer = null;
    notifyListeners();
  }

  Future<void> _pollTelegramUpdates() async {
    final token = _telegramBotToken.trim();
    if (token.isEmpty || !_telegramIsPolling) return;

    try {
      final url = Uri.parse('https://api.telegram.org/bot$token/getUpdates?offset=${_telegramLastUpdateId + 1}&limit=10&timeout=2');
      final resp = await http.get(url);
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data['ok'] == true && data['result'] is List) {
          final updates = data['result'] as List;
          final botService = TelegramBotService();

          for (final u in updates) {
            final updateId = u['update_id'] as int? ?? 0;
            if (updateId > _telegramLastUpdateId) {
              _telegramLastUpdateId = updateId;
            }

            final message = u['message'];
            final callbackQuery = u['callback_query'];
            Map? effectiveMsg = message is Map ? message : null;
            String fromChatId = '';
            String fromUsername = '';
            String text = '';

            if (effectiveMsg != null) {
              final chat = effectiveMsg['chat'];
              final from = effectiveMsg['from'];
              fromChatId = chat != null ? chat['id'].toString() : '';
              fromUsername = from != null ? (from['username'] ?? from['first_name'] ?? '') : '';
              text = effectiveMsg['text']?.toString() ?? '';
            } else if (callbackQuery is Map) {
              final cbMsg = callbackQuery['message'];
              final from = callbackQuery['from'];
              fromChatId = cbMsg != null && cbMsg['chat'] != null
                  ? cbMsg['chat']['id'].toString()
                  : (from != null ? from['id'].toString() : '');
              fromUsername = from != null ? (from['username'] ?? from['first_name'] ?? '') : '';
              text = callbackQuery['data']?.toString() ?? '';

              // Butona tıklama bekleme animasyonunu (spinner) kapatmak için anında yanıt ver
              final callbackQueryId = callbackQuery['id']?.toString();
              if (callbackQueryId != null && callbackQueryId.isNotEmpty) {
                final answerUrl = Uri.parse('https://api.telegram.org/bot$token/answerCallbackQuery');
                http.post(
                  answerUrl,
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode({'callback_query_id': callbackQueryId}),
                ).catchError((e) {
                  debugPrint('answerCallbackQuery error: $e');
                  return http.Response('', 500);
                });
              }
            }

            if (fromChatId.isNotEmpty && text.isNotEmpty) {
              // Güvenlik ve yetki denetimi yapıp yanıtla
              final response = botService.processQuery(
                chatId: fromChatId,
                username: fromUsername,
                queryText: text,
              );

              if (!response.isAuthorized) {
                // Yetkisiz erişim denemesini güvenlik loglarına kaydet
                addAuditLog(AuditLogModel(
                  logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
                  userName: 'TELEGRAM_BOT',
                  actionType: 'TELEGRAM_UNAUTHORIZED_ACCESS',
                  entityType: 'SECURITY',
                  entityId: fromChatId,
                  timestamp: DateTime.now(),
                  reason: 'Yetkisiz Telegram kullanıcısı sisteme erişmeye çalıştı (ChatID: $fromChatId, Kullanıcı: @$fromUsername, Mesaj: "$text")',
                ));
              }

              await sendTelegramMessage(
                response.message,
                targetChatId: fromChatId,
                replyMarkup: response.replyMarkup,
              );
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Telegram poll error: $e');
    }
  }

  // --- Kalıcı Depolama & Başlatma ---
  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    // 1. Önce yerel hafızadan anında yükle (hızlı açılış)
    await _loadFromLocal();
    notifyListeners();

    // 2. Canlı Firestore bulut dinleyicilerini başlat (gerçek zamanlı senkronizasyon)
    _initFirestoreListeners();

    // 3. Canlı döviz kurlarını çek
    fetchLiveCurrencies();
  }

  void _initFirestoreListeners() {
    _listenCustomers();
    _listenRawMaterials();
    _listenRecipes();
    _listenOrders();
    _listenWorkOrders();
    _listenLots();
    _listenShipments();
    _listenMachines();
    _listenStockCounts();
    _listenAuditLogs();
    _listenTelegramSettings();
    _listenFinanceAccounts();
    _listenCheques();
    _listenExpenses();
    _listenFinanceTransactions();
    _listenCategories();
    _listenRecipePropertyTemplates();
    _listenProformaSettings();
  }

  void _listenCustomers() {
    try {
      FirebaseFirestore.instance.collection('customers').snapshots().listen((snap) async {
        if (snap.docs.isNotEmpty) {
          _customers.clear();
          for (final doc in snap.docs) {
            try {
              _customers.add(CustomerModel.fromMap(doc.data()));
            } catch (e) {
              debugPrint('Customer parse hatası (${doc.id}): $e');
            }
          }
          await _saveCustomersToLocal();
          notifyListeners();
        }
      }, onError: (e) => debugPrint('Firestore customers listener error: $e'));
    } catch (e) {
      debugPrint('Firestore customers listener init error: $e');
    }
  }

  void _listenRawMaterials() {
    try {
      FirebaseFirestore.instance.collection('raw_materials').snapshots().listen((snap) async {
        if (snap.docs.isNotEmpty) {
          _rawMaterials.clear();
          for (final doc in snap.docs) {
            try {
              _rawMaterials.add(RawMaterialModel.fromMap(doc.data()));
            } catch (e) {
              debugPrint('Raw material parse hatası (${doc.id}): $e');
            }
          }
          await _saveRawMaterialsToLocal();
          notifyListeners();
        }
      }, onError: (e) => debugPrint('Firestore raw_materials listener error: $e'));
    } catch (e) {
      debugPrint('Firestore raw_materials listener init error: $e');
    }
  }

  void _listenRecipes() {
    try {
      FirebaseFirestore.instance.collection('recipes').snapshots().listen((snap) async {
        if (snap.docs.isNotEmpty) {
          _recipes.clear();
          for (final doc in snap.docs) {
            try {
              _recipes.add(RecipeModel.fromMap(doc.data()));
            } catch (e) {
              debugPrint('Recipe parse hatası (${doc.id}): $e');
            }
          }
          await _saveRecipesToLocal();
          notifyListeners();
        }
      }, onError: (e) => debugPrint('Firestore recipes listener error: $e'));
    } catch (e) {
      debugPrint('Firestore recipes listener init error: $e');
    }
  }

  void _listenOrders() {
    try {
      FirebaseFirestore.instance.collection('orders').snapshots().listen((snap) async {
        _orders.clear();
        for (final doc in snap.docs) {
          try {
            _orders.add(OrderModel.fromMap(doc.data()));
          } catch (e) {
            debugPrint('Order parse hatası (${doc.id}): $e');
          }
        }
        await _saveOrdersToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore orders listener error: $e'));
    } catch (e) {
      debugPrint('Firestore orders listener init error: $e');
    }
  }

  void _listenWorkOrders() {
    try {
      FirebaseFirestore.instance.collection('work_orders').snapshots().listen((snap) async {
        _workOrders.clear();
        for (final doc in snap.docs) {
          try {
            _workOrders.add(WorkOrderModel.fromMap(doc.data()));
          } catch (e) {
            debugPrint('Work order parse hatası (${doc.id}): $e');
          }
        }
        await _saveWorkOrdersToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore work_orders listener error: $e'));
    } catch (e) {
      debugPrint('Firestore work_orders listener init error: $e');
    }
  }

  void _listenLots() {
    try {
      FirebaseFirestore.instance.collection('lots').snapshots().listen((snap) async {
        _lots.clear();
        for (final doc in snap.docs) {
          try {
            _lots.add(LotModel.fromMap(doc.data()));
          } catch (e) {
            debugPrint('Lot parse hatası (${doc.id}): $e');
          }
        }
        await _saveLotsToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore lots listener error: $e'));
    } catch (e) {
      debugPrint('Firestore lots listener init error: $e');
    }
  }

  void _listenShipments() {
    try {
      FirebaseFirestore.instance.collection('shipments').snapshots().listen((snap) async {
        _shipments.clear();
        for (final doc in snap.docs) {
          try {
            _shipments.add(ShipmentModel.fromMap(doc.data()));
          } catch (e) {
            debugPrint('Shipment parse hatası (${doc.id}): $e');
          }
        }
        await _saveShipmentsToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore shipments listener error: $e'));
    } catch (e) {
      debugPrint('Firestore shipments listener init error: $e');
    }
  }

  void _listenMachines() {
    try {
      FirebaseFirestore.instance.collection('machines').snapshots().listen((snap) async {
        _machines.clear();
        for (final doc in snap.docs) {
          try {
            final data = Map<String, dynamic>.from(doc.data());
            if ((data['id'] as String?)?.isNotEmpty != true) {
              data['id'] = doc.id;
            }
            _machines.add(MachineModel.fromMap(data));
          } catch (e) {
            debugPrint('Machine parse hatası (${doc.id}): $e');
          }
        }
        await _saveMachinesToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore machines listener error: $e'));
    } catch (e) {
      debugPrint('Firestore machines listener init error: $e');
    }
  }

  void _listenStockCounts() {
    try {
      FirebaseFirestore.instance.collection('stock_counts').snapshots().listen((snap) async {
        _stockCounts.clear();
        for (final doc in snap.docs) {
          try {
            _stockCounts.add(StockCountModel.fromMap(doc.data()));
          } catch (e) {
            debugPrint('Stock count parse hatası (${doc.id}): $e');
          }
        }
        await _saveStockCountsToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore stock_counts listener error: $e'));
    } catch (e) {
      debugPrint('Firestore stock_counts listener init error: $e');
    }
  }

  void _listenAuditLogs() {
    try {
      FirebaseFirestore.instance.collection('audit_logs').snapshots().listen((snap) async {
        _auditLogs.clear();
        for (final doc in snap.docs) {
          try {
            _auditLogs.add(AuditLogModel.fromMap(doc.data()));
          } catch (e) {
            debugPrint('Audit log parse hatası (${doc.id}): $e');
          }
        }
        await _saveAuditLogsToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore audit_logs listener error: $e'));
    } catch (e) {
      debugPrint('Firestore audit_logs listener init error: $e');
    }
  }

  void _listenTelegramSettings() {
    try {
      FirebaseFirestore.instance.collection('settings').doc('telegram').snapshots().listen((doc) async {
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          _telegramBotToken = (data['bot_token'] as String? ?? _telegramBotToken).trim();
          _telegramChatId = (data['chat_id'] as String? ?? _telegramChatId).trim();
          _telegramNotifyCriticalStock = data['notify_crit_stock'] as bool? ?? _telegramNotifyCriticalStock;
          _telegramNotifyProductionComplete = data['notify_prod_comp'] as bool? ?? _telegramNotifyProductionComplete;
          _telegramNotifyShipment = data['notify_shipment'] as bool? ?? _telegramNotifyShipment;
          _telegramNotifyStockCountDiff = data['notify_count_diff'] as bool? ?? _telegramNotifyStockCountDiff;

          final allowed = data['allowed_chat_ids'];
          if (allowed is List) {
            _telegramAllowedChatIds.clear();
            _telegramAllowedChatIds.addAll(allowed.map((e) => e.toString().trim()).where((e) => e.isNotEmpty));
          }

          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('tg_bot_token', _telegramBotToken);
          await prefs.setString('tg_chat_id', _telegramChatId);
          await prefs.setBool('tg_crit_stock', _telegramNotifyCriticalStock);
          await prefs.setBool('tg_prod_comp', _telegramNotifyProductionComplete);
          await prefs.setBool('tg_shipment', _telegramNotifyShipment);
          await prefs.setBool('tg_count_diff', _telegramNotifyStockCountDiff);
          await prefs.setStringList('tg_allowed_chat_ids', _telegramAllowedChatIds);

          notifyListeners();

          // Token varsa bot dinleyicisini otomatik olarak başlat
          if (_telegramBotToken.isNotEmpty && !_telegramIsPolling) {
            startTelegramListener();
          }
        }
      }, onError: (e) => debugPrint('Firestore telegram settings listener error: $e'));
    } catch (e) {
      debugPrint('Firestore telegram settings listener init error: $e');
    }
  }

  void _listenFinanceAccounts() {
    try {
      FirebaseFirestore.instance.collection('finance_accounts').snapshots().listen((snap) async {
        if (snap.docs.isNotEmpty) {
          _financeAccounts.clear();
          for (final doc in snap.docs) {
            try {
              _financeAccounts.add(FinanceAccountModel.fromMap(doc.data()));
            } catch (e) {
              debugPrint('FinanceAccount parse hatası (${doc.id}): $e');
            }
          }
          await _saveFinanceAccountsToLocal();
          notifyListeners();
        } else {
          _financeAccounts.clear();
          _seedDefaultFinanceAccounts();
          await _saveFinanceAccountsToLocal();
          notifyListeners();
        }
      }, onError: (e) => debugPrint('Firestore finance_accounts listener error: $e'));
    } catch (e) {
      debugPrint('Firestore finance_accounts listener init error: $e');
    }
  }

  void _listenCheques() {
    try {
      FirebaseFirestore.instance.collection('cheques').snapshots().listen((snap) async {
        _cheques.clear();
        for (final doc in snap.docs) {
          try {
            final data = Map<String, dynamic>.from(doc.data());
            if ((data['id'] as String?)?.isNotEmpty != true) {
              data['id'] = doc.id;
            }
            _cheques.add(ChequeModel.fromMap(data));
          } catch (e) {
            debugPrint('Cheque parse hatası (${doc.id}): $e');
          }
        }
        await _saveChequesToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore cheques listener error: $e'));
    } catch (e) {
      debugPrint('Firestore cheques listener init error: $e');
    }
  }

  void _listenExpenses() {
    try {
      FirebaseFirestore.instance.collection('expenses').snapshots().listen((snap) async {
        _expenses.clear();
        for (final doc in snap.docs) {
          try {
            final data = Map<String, dynamic>.from(doc.data());
            if ((data['id'] as String?)?.isNotEmpty != true) {
              data['id'] = doc.id;
            }
            _expenses.add(ExpenseModel.fromMap(data));
          } catch (e) {
            debugPrint('Expense parse hatası (${doc.id}): $e');
          }
        }
        await _saveExpensesToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore expenses listener error: $e'));
    } catch (e) {
      debugPrint('Firestore expenses listener init error: $e');
    }
  }

  void _listenFinanceTransactions() {
    try {
      FirebaseFirestore.instance.collection('finance_transactions').snapshots().listen((snap) async {
        _financeTransactions.clear();
        for (final doc in snap.docs) {
          try {
            final data = Map<String, dynamic>.from(doc.data());
            if ((data['id'] as String?)?.isNotEmpty != true) {
              data['id'] = doc.id;
            }
            _financeTransactions.add(FinanceTransactionModel.fromMap(data));
          } catch (e) {
            debugPrint('FinanceTransaction parse hatası (${doc.id}): $e');
          }
        }
        await _saveFinanceTransactionsToLocal();
        notifyListeners();
      }, onError: (e) => debugPrint('Firestore finance_transactions listener error: $e'));
    } catch (e) {
      debugPrint('Firestore finance_transactions listener init error: $e');
    }
  }

  void _listenCategories() {
    try {
      FirebaseFirestore.instance.collection('settings').doc('categories').snapshots().listen((doc) async {
        if (doc.exists && doc.data() != null) {
          final cats = doc.data()!['raw_material_categories'];
          if (cats is List) {
            final list = cats.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
            if (list.isNotEmpty) {
              _rawMaterialCategories.clear();
              _rawMaterialCategories.addAll(list);
              await _saveRawMaterialCategoriesToLocal();
              notifyListeners();
            }
          }
        }
      }, onError: (e) => debugPrint('Firestore categories listener error: $e'));
    } catch (e) {
      debugPrint('Firestore categories listener init error: $e');
    }
  }

  void _listenRecipePropertyTemplates() {
    try {
      FirebaseFirestore.instance.collection('settings').doc('recipe_properties').snapshots().listen((doc) async {
        if (doc.exists && doc.data() != null) {
          final props = doc.data()!['property_templates'];
          if (props is List) {
            final list = props.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
            if (list.isNotEmpty) {
              _recipePropertyTemplates.clear();
              _recipePropertyTemplates.addAll(list);
              await _saveRecipePropertyTemplatesToLocal();
              notifyListeners();
            }
          }
        }
      }, onError: (e) => debugPrint('Firestore recipe_properties listener error: $e'));
    } catch (e) {
      debugPrint('Firestore recipe_properties listener init error: $e');
    }
  }

  void _listenProformaSettings() {
    try {
      FirebaseFirestore.instance.collection('settings').doc('proforma_bank_templates').snapshots().listen((doc) async {
        if (doc.exists && doc.data() != null) {
          final list = doc.data()!['templates'];
          if (list is List && list.isNotEmpty) {
            _proformaBankTemplates.clear();
            _proformaBankTemplates.addAll(list.map((m) => ProformaBankTemplate.fromMap(Map<String, dynamic>.from(m as Map))));
            await _saveProformaBankTemplatesToLocal();
            notifyListeners();
          }
        }
      }, onError: (e) => debugPrint('Firestore proforma_bank_templates listener error: $e'));

      FirebaseFirestore.instance.collection('settings').doc('proforma_payment_templates').snapshots().listen((doc) async {
        if (doc.exists && doc.data() != null) {
          final list = doc.data()!['templates'];
          if (list is List && list.isNotEmpty) {
            _proformaPaymentTemplates.clear();
            _proformaPaymentTemplates.addAll(list.map((m) => ProformaPaymentConditionTemplate.fromMap(Map<String, dynamic>.from(m as Map))));
            await _saveProformaPaymentTemplatesToLocal();
            notifyListeners();
          }
        }
      }, onError: (e) => debugPrint('Firestore proforma_payment_templates listener error: $e'));

      FirebaseFirestore.instance.collection('settings').doc('proforma_delivery_templates').snapshots().listen((doc) async {
        if (doc.exists && doc.data() != null) {
          final list = doc.data()!['templates'];
          if (list is List && list.isNotEmpty) {
            _proformaDeliveryTemplates.clear();
            _proformaDeliveryTemplates.addAll(list.map((m) => ProformaDeliveryTypeTemplate.fromMap(Map<String, dynamic>.from(m as Map))));
            await _saveProformaDeliveryTemplatesToLocal();
            notifyListeners();
          }
        }
      }, onError: (e) => debugPrint('Firestore proforma_delivery_templates listener error: $e'));

      FirebaseFirestore.instance.collection('settings').doc('tds_templates').snapshots().listen((doc) async {
        if (doc.exists && doc.data() != null) {
          final list = doc.data()!['templates'];
          if (list is List && list.isNotEmpty) {
            _tdsTemplates.clear();
            _tdsTemplates.addAll(list.map((m) => TdsSnippetTemplate.fromMap(Map<String, dynamic>.from(m as Map))));
            await _saveTdsTemplatesToLocal();
            notifyListeners();
          }
        }
      }, onError: (e) => debugPrint('Firestore tds_templates listener error: $e'));
    } catch (e) {
      debugPrint('Firestore proforma settings listener init error: $e');
    }
  }

  Future<void> _saveProformaBankTemplatesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_proforma_bank_templates', jsonEncode(_proformaBankTemplates.map((e) => e.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveProformaPaymentTemplatesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_proforma_payment_templates', jsonEncode(_proformaPaymentTemplates.map((e) => e.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveProformaDeliveryTemplatesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_proforma_delivery_templates', jsonEncode(_proformaDeliveryTemplates.map((e) => e.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveTdsTemplatesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_tds_templates', jsonEncode(_tdsTemplates.map((e) => e.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> saveProformaBankTemplates(List<ProformaBankTemplate> list) async {
    _proformaBankTemplates.clear();
    _proformaBankTemplates.addAll(list);
    await _saveProformaBankTemplatesToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('settings').doc('proforma_bank_templates').set({
      'templates': list.map((e) => e.toMap()).toList(),
    }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving proforma bank templates: $e'));
  }

  Future<void> saveProformaPaymentTemplates(List<ProformaPaymentConditionTemplate> list) async {
    _proformaPaymentTemplates.clear();
    _proformaPaymentTemplates.addAll(list);
    await _saveProformaPaymentTemplatesToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('settings').doc('proforma_payment_templates').set({
      'templates': list.map((e) => e.toMap()).toList(),
    }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving proforma payment templates: $e'));
  }

  Future<void> saveProformaDeliveryTemplates(List<ProformaDeliveryTypeTemplate> list) async {
    _proformaDeliveryTemplates.clear();
    _proformaDeliveryTemplates.addAll(list);
    await _saveProformaDeliveryTemplatesToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('settings').doc('proforma_delivery_templates').set({
      'templates': list.map((e) => e.toMap()).toList(),
    }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving proforma delivery templates: $e'));
  }

  Future<void> saveTdsTemplates(List<TdsSnippetTemplate> list) async {
    _tdsTemplates.clear();
    _tdsTemplates.addAll(list);
    await _saveTdsTemplatesToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('settings').doc('tds_templates').set({
      'templates': list.map((e) => e.toMap()).toList(),
    }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving tds templates: $e'));
  }

  List<Map<String, dynamic>> _parseList(String? jsonStr) {
    if (jsonStr == null || jsonStr.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (e) {
      debugPrint('JSON parse hatası: $e');
    }
    return [];
  }

  Future<void> _loadFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final savedCats = prefs.getStringList('ekmen_raw_material_categories');
      if (savedCats != null && savedCats.isNotEmpty) {
        _rawMaterialCategories.clear();
        _rawMaterialCategories.addAll(savedCats);
      }

      final savedProps = prefs.getStringList('ekmen_recipe_property_templates');
      if (savedProps != null && savedProps.isNotEmpty) {
        _recipePropertyTemplates.clear();
        _recipePropertyTemplates.addAll(savedProps);
      }

      final rawMatStr = prefs.getString('ekmen_raw_materials');
      if (rawMatStr != null) {
        final list = _parseList(rawMatStr);
        if (list.isNotEmpty) {
          _rawMaterials.clear();
          _rawMaterials.addAll(list.map((m) => RawMaterialModel.fromMap(m)));
        }
      }

      final recipesStr = prefs.getString('ekmen_recipes');
      if (recipesStr != null) {
        final list = _parseList(recipesStr);
        if (list.isNotEmpty) {
          _recipes.clear();
          _recipes.addAll(list.map((m) => RecipeModel.fromMap(m)));
        }
      }

      final customersStr = prefs.getString('ekmen_customers');
      if (customersStr != null) {
        final list = _parseList(customersStr);
        if (list.isNotEmpty) {
          _customers.clear();
          _customers.addAll(list.map((m) => CustomerModel.fromMap(m)));
        }
      }

      final ordersStr = prefs.getString('ekmen_orders');
      if (ordersStr != null) {
        final list = _parseList(ordersStr);
        if (list.isNotEmpty) {
          _orders.clear();
          _orders.addAll(list.map((m) => OrderModel.fromMap(m)));
        }
      }

      final workOrdersStr = prefs.getString('ekmen_work_orders');
      if (workOrdersStr != null) {
        final list = _parseList(workOrdersStr);
        if (list.isNotEmpty) {
          _workOrders.clear();
          _workOrders.addAll(list.map((m) => WorkOrderModel.fromMap(m)));
        }
      }

      final lotsStr = prefs.getString('ekmen_lots');
      if (lotsStr != null) {
        final list = _parseList(lotsStr);
        if (list.isNotEmpty) {
          _lots.clear();
          _lots.addAll(list.map((m) => LotModel.fromMap(m)));
        }
      }

      final shipmentsStr = prefs.getString('ekmen_shipments');
      if (shipmentsStr != null) {
        final list = _parseList(shipmentsStr);
        if (list.isNotEmpty) {
          _shipments.clear();
          _shipments.addAll(list.map((m) => ShipmentModel.fromMap(m)));
        }
      }

      final machinesStr = prefs.getString('ekmen_machines');
      if (machinesStr != null) {
        final list = _parseList(machinesStr);
        if (list.isNotEmpty) {
          _machines.clear();
          _machines.addAll(list.map((m) => MachineModel.fromMap(m)));
        }
      }

      final stockCountsStr = prefs.getString('ekmen_stock_counts');
      if (stockCountsStr != null) {
        final list = _parseList(stockCountsStr);
        if (list.isNotEmpty) {
          _stockCounts.clear();
          _stockCounts.addAll(list.map((m) => StockCountModel.fromMap(m)));
        }
      }

      final auditLogsStr = prefs.getString('ekmen_audit_logs');
      if (auditLogsStr != null) {
        final list = _parseList(auditLogsStr);
        if (list.isNotEmpty) {
          _auditLogs.clear();
          _auditLogs.addAll(list.map((m) => AuditLogModel.fromMap(m)));
        }
      }

      final financeAccountsStr = prefs.getString('ekmen_finance_accounts');
      if (financeAccountsStr != null) {
        final list = _parseList(financeAccountsStr);
        if (list.isNotEmpty) {
          _financeAccounts.clear();
          _financeAccounts.addAll(list.map((m) => FinanceAccountModel.fromMap(m)));
        }
      }

      final chequesStr = prefs.getString('ekmen_cheques');
      if (chequesStr != null) {
        final list = _parseList(chequesStr);
        if (list.isNotEmpty) {
          _cheques.clear();
          _cheques.addAll(list.map((m) => ChequeModel.fromMap(m)));
        }
      }

      final expensesStr = prefs.getString('ekmen_expenses');
      if (expensesStr != null) {
        final list = _parseList(expensesStr);
        if (list.isNotEmpty) {
          _expenses.clear();
          _expenses.addAll(list.map((m) => ExpenseModel.fromMap(m)));
        }
      }

      final financeTxStr = prefs.getString('ekmen_finance_transactions');
      if (financeTxStr != null) {
        final list = _parseList(financeTxStr);
        if (list.isNotEmpty) {
          _financeTransactions.clear();
          _financeTransactions.addAll(list.map((m) => FinanceTransactionModel.fromMap(m)));
        }
      }

      // Eski deneme kayıtlarını yerel önbellekten tamamen arındır
      _cheques.removeWhere((c) => c.chequeNumber == '123' || c.bankName.contains('GARANTİ') || c.id.isEmpty);
      _expenses.removeWhere((e) => e.title.contains('ELEKTRİ') || e.documentNo == '123' || e.id.isEmpty);
      _financeTransactions.removeWhere((t) => t.description.contains('ELEKTRİ') || t.documentNo == '123' || t.id.isEmpty);
      await _saveChequesToLocal();
      await _saveExpensesToLocal();
      await _saveFinanceTransactionsToLocal();

      // Varsayılan hesapları oluştur (Eğer hiç hesap yoksa)
      if (_financeAccounts.isEmpty) {
        _seedDefaultFinanceAccounts();
      }

      // Proforma Şablonları (Banka & Ödeme Şartları)
      final bankStr = prefs.getString('ekmen_proforma_bank_templates');
      if (bankStr != null) {
        final list = _parseList(bankStr);
        if (list.isNotEmpty) {
          _proformaBankTemplates.clear();
          _proformaBankTemplates.addAll(list.map((m) => ProformaBankTemplate.fromMap(m)));
        }
      }
      if (_proformaBankTemplates.isEmpty) {
        _proformaBankTemplates.addAll(ProformaBankTemplate.defaultTemplates());
      }

      final payStr = prefs.getString('ekmen_proforma_payment_templates');
      if (payStr != null) {
        final list = _parseList(payStr);
        if (list.isNotEmpty) {
          _proformaPaymentTemplates.clear();
          _proformaPaymentTemplates.addAll(list.map((m) => ProformaPaymentConditionTemplate.fromMap(m)));
        }
      }
      if (_proformaPaymentTemplates.isEmpty) {
        _proformaPaymentTemplates.addAll(ProformaPaymentConditionTemplate.defaultTemplates());
      }

      final delStr = prefs.getString('ekmen_proforma_delivery_templates');
      if (delStr != null) {
        final list = _parseList(delStr);
        if (list.isNotEmpty) {
          _proformaDeliveryTemplates.clear();
          _proformaDeliveryTemplates.addAll(list.map((m) => ProformaDeliveryTypeTemplate.fromMap(m)));
        }
      }
      if (_proformaDeliveryTemplates.isEmpty) {
        _proformaDeliveryTemplates.addAll(ProformaDeliveryTypeTemplate.defaultTemplates());
      }

      final tdsStr = prefs.getString('ekmen_tds_templates');
      if (tdsStr != null) {
        final list = _parseList(tdsStr);
        if (list.isNotEmpty) {
          _tdsTemplates.clear();
          _tdsTemplates.addAll(list.map((m) => TdsSnippetTemplate.fromMap(m)));
        }
      }
      if (_tdsTemplates.isEmpty) {
        _tdsTemplates.addAll(TdsSnippetTemplate.defaultTemplates());
      }

      _telegramBotToken = prefs.getString('tg_bot_token') ?? '';
      _telegramChatId = prefs.getString('tg_chat_id') ?? '';
      _telegramNotifyCriticalStock = prefs.getBool('tg_crit_stock') ?? true;
      _telegramNotifyProductionComplete = prefs.getBool('tg_prod_comp') ?? true;
      _telegramNotifyShipment = prefs.getBool('tg_shipment') ?? true;
      _telegramNotifyStockCountDiff = prefs.getBool('tg_count_diff') ?? true;
      _telegramAllowedChatIds.clear();
      _telegramAllowedChatIds.addAll(prefs.getStringList('tg_allowed_chat_ids') ?? []);

      if (_telegramBotToken.isNotEmpty && !_telegramIsPolling) {
        startTelegramListener();
      }
    } catch (e) {
      debugPrint('Yerel depolama yükleme hatası: $e');
    }
  }

  void seedDefaultMachines() {
    final defaultMachines = [
      const MachineModel(
        id: 'HAT-1',
        name: 'Ekstrüder Hat-1',
        capacityKgPerHour: 450.0,
        status: 'IDLE',
        notes: 'PVC Granül Çift Vida Hat-1',
      ),
      const MachineModel(
        id: 'HAT-2',
        name: 'Ekstrüder Hat-2',
        capacityKgPerHour: 350.0,
        status: 'IDLE',
        notes: 'PVC Granül Tek Vida Hat-2',
      ),
    ];
    _machines.addAll(defaultMachines);
    for (final m in defaultMachines) {
      FirebaseFirestore.instance.collection('machines').doc(m.id).set(m.toMap()).catchError((e) {
        debugPrint('Firestore seed machine error: $e');
      });
    }
  }

  void _seedDefaultFinanceAccounts() {
    final now = DateTime.now();
    final defaultAccs = [
      FinanceAccountModel(
        id: 'ACC-KASA-TRY',
        name: 'Merkez Kasa (TL)',
        type: 'CASH',
        currency: 'TRY',
        balance: 0.0,
        description: 'Ana fabrika nakit TL kasası',
        createdAt: now,
      ),
      FinanceAccountModel(
        id: 'ACC-KASA-USD',
        name: 'Merkez Kasa (USD)',
        type: 'CASH',
        currency: 'USD',
        balance: 0.0,
        description: 'Ana fabrika nakit USD kasası',
        createdAt: now,
      ),
      FinanceAccountModel(
        id: 'ACC-BANK-1',
        name: 'Şirket Banka Hesabı (TL)',
        type: 'BANK',
        currency: 'TRY',
        bankName: 'Vakıfbank / Garanti',
        iban: 'TR00 0000 0000 0000 0000 0000 00',
        balance: 0.0,
        description: 'Ana ticari şirket banka hesabı',
        createdAt: now,
      ),
      FinanceAccountModel(
        id: 'ACC-BANK-USD',
        name: 'Şirket Banka Hesabı (USD)',
        type: 'BANK',
        currency: 'USD',
        bankName: 'Vakıfbank / Garanti',
        iban: 'TR00 0000 0000 0000 0000 0000 01',
        balance: 0.0,
        description: 'USD döviz banka hesabı',
        createdAt: now,
      ),
    ];
    _financeAccounts.addAll(defaultAccs);
    _saveFinanceAccountsToLocal();
    for (final a in defaultAccs) {
      FirebaseFirestore.instance.collection('finance_accounts').doc(a.id).set(a.toMap()).catchError((_) {});
    }
  }

  Future<void> _saveAllToLocal() async {
    await _saveRawMaterialsToLocal();
    await _saveRecipesToLocal();
    await _saveCustomersToLocal();
    await _saveOrdersToLocal();
    await _saveWorkOrdersToLocal();
    await _saveLotsToLocal();
    await _saveShipmentsToLocal();
    await _saveMachinesToLocal();
    await _saveStockCountsToLocal();
    await _saveAuditLogsToLocal();
    await _saveFinanceAccountsToLocal();
    await _saveChequesToLocal();
    await _saveExpensesToLocal();
    await _saveFinanceTransactionsToLocal();
  }

  Future<void> _saveFinanceAccountsToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_finance_accounts', jsonEncode(_financeAccounts.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveChequesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_cheques', jsonEncode(_cheques.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveExpensesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_expenses', jsonEncode(_expenses.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveFinanceTransactionsToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_finance_transactions', jsonEncode(_financeTransactions.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveRawMaterialsToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_raw_materials', jsonEncode(_rawMaterials.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveRawMaterialCategoriesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('ekmen_raw_material_categories', _rawMaterialCategories);
    } catch (_) {}
  }

  Future<void> _saveRecipePropertyTemplatesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('ekmen_recipe_property_templates', _recipePropertyTemplates);
    } catch (_) {}
  }

  Future<void> _saveRecipesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_recipes', jsonEncode(_recipes.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveCustomersToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_customers', jsonEncode(_customers.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveOrdersToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_orders', jsonEncode(_orders.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveWorkOrdersToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_work_orders', jsonEncode(_workOrders.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveLotsToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_lots', jsonEncode(_lots.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveShipmentsToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_shipments', jsonEncode(_shipments.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveMachinesToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_machines', jsonEncode(_machines.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveStockCountsToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_stock_counts', jsonEncode(_stockCounts.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  Future<void> _saveAuditLogsToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ekmen_audit_logs', jsonEncode(_auditLogs.map((m) => m.toMap()).toList()));
    } catch (_) {}
  }

  // --- Döviz Kuru Yönetimi ---
  Future<void> fetchLiveCurrencies() async {
    try {
      final rates = await CurrencyService.instance.fetchLiveRates();
      usdTryBuy = rates.usdTryBuy;
      usdTrySell = rates.usdTrySell;
      eurTryBuy = rates.eurTryBuy;
      eurTrySell = rates.eurTrySell;
      eurUsd = rates.eurUsd;
      isCurrencyLive = rates.isLive;
      lastCurrencyUpdate = rates.lastUpdated;
      notifyListeners();
    } catch (e) {
      debugPrint('Döviz kuru servisi hatası: $e');
    }
  }

  void updateCustomExchangeRates({
    required double usdBuy,
    required double usdSell,
    required double eurBuy,
    required double eurSell,
    required double eurUsdRatio,
  }) {
    usdTryBuy = usdBuy;
    usdTrySell = usdSell;
    eurTryBuy = eurBuy;
    eurTrySell = eurSell;
    eurUsd = eurUsdRatio;
    isCurrencyLive = false;
    lastCurrencyUpdate = DateTime.now();
    notifyListeners();
  }

  void setManualCurrencies({
    required double usdBuy,
    required double usdSell,
    required double eurBuy,
    required double eurSell,
    required double eurUsdRatio,
  }) {
    updateCustomExchangeRates(
      usdBuy: usdBuy,
      usdSell: usdSell,
      eurBuy: eurBuy,
      eurSell: eurSell,
      eurUsdRatio: eurUsdRatio,
    );
  }

  // --- CRUD Metotları ---

  void addAuditLog(AuditLogModel log) {
    _auditLogs.insert(0, log);
    _saveAuditLogsToLocal();
    notifyListeners();
    try {
      FirebaseFirestore.instance.collection('audit_logs').doc(log.logId).set(log.toMap()).catchError((e) {
        debugPrint('Firestore addAuditLog error: $e');
      });
    } catch (e) {
      debugPrint('Firestore addAuditLog init error: $e');
    }
  }

  void addRawMaterial(RawMaterialModel material) {
    final idx = _rawMaterials.indexWhere((m) => m.materialId == material.materialId);
    if (idx != -1) {
      _rawMaterials[idx] = material;
    } else {
      _rawMaterials.add(material);
    }
    _saveRawMaterialsToLocal();
    notifyListeners();

    try {
      FirebaseFirestore.instance.collection('raw_materials').doc(material.materialId).set(material.toMap()).catchError((e) {
        debugPrint('Firestore addRawMaterial error: $e');
      });
    } catch (e) {
      debugPrint('Firestore addRawMaterial init error: $e');
    }

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Kullanıcı',
      actionType: 'RAW_MATERIAL_ADD',
      entityType: 'RAW_MATERIAL',
      entityId: material.materialId,
      timestamp: DateTime.now(),
      reason: 'Yeni hammadde kartı açıldı: ${material.name}',
    ));
  }

  void updateRawMaterial(RawMaterialModel material) {
    final idx = _rawMaterials.indexWhere((m) => m.materialId == material.materialId);
    if (idx != -1) {
      _rawMaterials[idx] = material;
      _saveRawMaterialsToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('raw_materials').doc(material.materialId).set(material.toMap()).catchError((e) {
        debugPrint('Firestore updateRawMaterial error: $e');
      });

      addAuditLog(AuditLogModel(
        logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        userName: 'Kullanıcı',
        actionType: 'RAW_MATERIAL_UPDATE',
        entityType: 'RAW_MATERIAL',
        entityId: material.materialId,
        timestamp: DateTime.now(),
        reason: 'Hammadde kartı güncellendi: ${material.name} (Kritik Stok: ${material.criticalStockThresholdKg} kg)',
      ));
    }
  }

  void deleteRawMaterial(String materialId) {
    final idx = _rawMaterials.indexWhere((m) => m.materialId == materialId);
    final name = idx != -1 ? _rawMaterials[idx].name : materialId;
    _rawMaterials.removeWhere((m) => m.materialId == materialId);
    _saveRawMaterialsToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('raw_materials').doc(materialId).delete().catchError((e) {
      debugPrint('Firestore deleteRawMaterial error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Kullanıcı',
      actionType: 'RAW_MATERIAL_DELETE',
      entityType: 'RAW_MATERIAL',
      entityId: materialId,
      timestamp: DateTime.now(),
      reason: 'Hammadde kartı silindi: $name ($materialId)',
    ));
  }

  /// Bu hammaddenin kullanıldığı reçetelerin listesini döner
  List<RecipeModel> getRecipesUsingMaterial(String materialId) {
    final mat = _rawMaterials.where((m) => m.materialId == materialId).firstOrNull;
    final matNameLower = mat?.name.toLowerCase();
    return _recipes.where((r) {
      return r.items.any((item) =>
          item.materialId == materialId ||
          (matNameLower != null && item.name.toLowerCase() == matNameLower));
    }).toList();
  }

  /// Mükerrer hammaddeyi başka bir hammaddeyle birleştirir ve reçetelerdeki yerini yenisiyle değiştirir
  Future<int> replaceAndCascadeRawMaterial({
    required String oldMaterialId,
    required String newMaterialId,
    required String newMaterialName,
  }) async {
    int affectedRecipes = 0;
    final oldMat = _rawMaterials.where((m) => m.materialId == oldMaterialId).firstOrNull;
    final oldNameLower = oldMat?.name.toLowerCase();

    // 1. Tüm reçeteleri tara ve oldMaterialId içeren RecipeItem'ları yeni malzemeyle değiştir
    for (int i = 0; i < _recipes.length; i++) {
      final r = _recipes[i];
      bool changed = false;
      final updatedItems = r.items.map((item) {
        if (item.materialId == oldMaterialId || (oldNameLower != null && item.name.toLowerCase() == oldNameLower)) {
          changed = true;
          return item.copyWith(materialId: newMaterialId, name: newMaterialName);
        }
        return item;
      }).toList();

      if (changed) {
        _recipes[i] = r.copyWith(items: updatedItems);
        affectedRecipes++;
        FirebaseFirestore.instance.collection('recipes').doc(r.recipeId).set(_recipes[i].toMap(), SetOptions(merge: true)).catchError((e) {
          debugPrint('Error updating recipe in replaceAndCascade: $e');
        });
      }
    }

    if (affectedRecipes > 0) {
      await _saveRecipesToLocal();
    }

    // 2. Eski hammaddeyi sil
    _rawMaterials.removeWhere((m) => m.materialId == oldMaterialId);
    await _saveRawMaterialsToLocal();

    FirebaseFirestore.instance.collection('raw_materials').doc(oldMaterialId).delete().catchError((e) {
      debugPrint('Error deleting old material in replaceAndCascade: $e');
    });

    notifyListeners();

    // 3. Denetim İzi
    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Stok & Reçete Masası',
      actionType: 'MATERIAL_MERGE',
      entityType: 'RAW_MATERIAL',
      entityId: oldMaterialId,
      timestamp: DateTime.now(),
      reason: 'Hammadde birleştirildi: "${oldMat?.name ?? oldMaterialId}" silindi, $affectedRecipes reçetedeki yeri "$newMaterialName ($newMaterialId)" ile değiştirildi.',
    ));

    return affectedRecipes;
  }

  // --- TALEP ODAKLI DİNAMİK KRİTİK STOK & MRP SİSTEMİ ---

  /// Aktif siparişlerin (PENDING, IN_PRODUCTION, PARTIAL_PRODUCED) ihtiyaç duyduğu hammadde miktarları (kg)
  Map<String, double> getActiveOrderMaterialRequirements() {
    final requirements = <String, double>{};

    final activeOrders = _orders.where((o) =>
        o.status == 'PENDING' ||
        o.status == 'IN_PRODUCTION' ||
        o.status == 'PARTIAL_PRODUCED');

    for (final order in activeOrders) {
      final remainingKg = order.remainingProductionKg;
      if (remainingKg <= 0) continue;

      final recipe = _recipes.where((r) =>
          r.recipeId == order.recipeId ||
          r.name.toLowerCase() == order.recipeName.toLowerCase()).firstOrNull;

      if (recipe == null || recipe.totalBatchKg <= 0) continue;

      final multiplier = remainingKg / recipe.totalBatchKg;
      for (final item in recipe.items) {
        final reqKg = item.amountKg * multiplier;
        final matchedMat = _rawMaterials.where((m) =>
            m.materialId == item.materialId ||
            m.name.toLowerCase() == item.name.toLowerCase()).firstOrNull;

        final key = matchedMat != null ? matchedMat.materialId : item.materialId;
        if (key.isNotEmpty) {
          requirements[key] = (requirements[key] ?? 0.0) + reqKg;
        }
      }
    }

    return requirements;
  }

  /// Belirli bir hammadde için aktif sipariş açığını (eksik kg) hesaplar. Açık yoksa 0.0 döner.
  double getMaterialShortageKg(RawMaterialModel material) {
    final requirements = getActiveOrderMaterialRequirements();
    final requiredKg = requirements[material.materialId] ?? 0.0;
    final netAvailable = material.stock.netAvailableKg;
    final shortage = requiredKg - netAvailable;
    return shortage > 0 ? shortage : 0.0;
  }

  /// Aktif siparişler için hammadde açığı olan malzemeleri listeler
  List<RawMaterialModel> getMaterialsWithShortage() {
    final requirements = getActiveOrderMaterialRequirements();
    return _rawMaterials.where((m) {
      final reqKg = requirements[m.materialId] ?? 0.0;
      return reqKg > m.stock.netAvailableKg;
    }).toList();
  }

  /// Bu hammaddeyi bekleyen aktif siparişlerin detay dökümünü verir
  List<Map<String, dynamic>> getMaterialShortageDetails(String materialId) {
    final details = <Map<String, dynamic>>[];
    final mat = _rawMaterials.where((m) => m.materialId == materialId).firstOrNull;
    final matNameLower = mat?.name.toLowerCase();

    final activeOrders = _orders.where((o) =>
        o.status == 'PENDING' ||
        o.status == 'IN_PRODUCTION' ||
        o.status == 'PARTIAL_PRODUCED');

    for (final order in activeOrders) {
      final remainingKg = order.remainingProductionKg;
      if (remainingKg <= 0) continue;

      final recipe = _recipes.where((r) =>
          r.recipeId == order.recipeId ||
          r.name.toLowerCase() == order.recipeName.toLowerCase()).firstOrNull;

      if (recipe == null || recipe.totalBatchKg <= 0) continue;

      final multiplier = remainingKg / recipe.totalBatchKg;
      for (final item in recipe.items) {
        final isMatch = item.materialId == materialId ||
            (matNameLower != null && item.name.toLowerCase() == matNameLower);

        if (isMatch) {
          final reqKg = item.amountKg * multiplier;
          details.add({
            'order_id': order.orderId,
            'customer_name': order.customerName,
            'recipe_name': order.recipeName,
            'remaining_order_kg': remainingKg,
            'required_mat_kg': reqKg,
            'due_date': order.dueDate,
          });
        }
      }
    }

    return details;
  }

  Future<void> addRawMaterialCategory(String category) async {
    final clean = category.trim();
    if (clean.isNotEmpty && !_rawMaterialCategories.contains(clean)) {
      _rawMaterialCategories.add(clean);
      await _saveRawMaterialCategoriesToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('settings').doc('categories').set({
        'raw_material_categories': _rawMaterialCategories,
      }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving categories: $e'));
    }
  }

  Future<void> updateRawMaterialCategory(String oldCat, String newCat) async {
    final clean = newCat.trim();
    final idx = _rawMaterialCategories.indexOf(oldCat);
    if (idx != -1 && clean.isNotEmpty) {
      _rawMaterialCategories[idx] = clean;
      for (int i = 0; i < _rawMaterials.length; i++) {
        if (_rawMaterials[i].category == oldCat) {
          _rawMaterials[i] = _rawMaterials[i].copyWith(category: clean);
          FirebaseFirestore.instance.collection('raw_materials').doc(_rawMaterials[i].materialId).set(_rawMaterials[i].toMap()).catchError((_) {});
        }
      }
      await _saveRawMaterialsToLocal();
      await _saveRawMaterialCategoriesToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('settings').doc('categories').set({
        'raw_material_categories': _rawMaterialCategories,
      }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving categories: $e'));
    }
  }

  Future<void> deleteRawMaterialCategory(String category) async {
    if (_rawMaterialCategories.remove(category)) {
      await _saveRawMaterialCategoriesToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('settings').doc('categories').set({
        'raw_material_categories': _rawMaterialCategories,
      }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving categories: $e'));
    }
  }

  // --- REÇETE ÖZELLİK ŞABLONLARI YÖNETİMİ ---

  Future<void> addRecipePropertyTemplate(String template) async {
    final clean = template.trim();
    if (clean.isNotEmpty && !_recipePropertyTemplates.contains(clean)) {
      _recipePropertyTemplates.add(clean);
      await _saveRecipePropertyTemplatesToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('settings').doc('recipe_properties').set({
        'property_templates': _recipePropertyTemplates,
      }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving recipe property template: $e'));
    }
  }

  Future<int> updateRecipePropertyTemplate(String oldTemplate, String newTemplate) async {
    final clean = newTemplate.trim();
    final idx = _recipePropertyTemplates.indexOf(oldTemplate);
    int updatedRecipeCount = 0;

    if (idx != -1 && clean.isNotEmpty) {
      _recipePropertyTemplates[idx] = clean;
      await _saveRecipePropertyTemplatesToLocal();

      // Kaskad Güncelleme: Bu özelliği içeren mevcut tüm reçetelerin özellik alanındaki metin güncellenir!
      for (int i = 0; i < _recipes.length; i++) {
        final r = _recipes[i];
        if (r.properties.contains(oldTemplate)) {
          final updatedProps = r.properties.replaceAll(oldTemplate, clean);
          _recipes[i] = r.copyWith(properties: updatedProps);
          FirebaseFirestore.instance.collection('recipes').doc(r.recipeId).set(_recipes[i].toMap(), SetOptions(merge: true)).catchError((e) {
            debugPrint('Error updating recipe properties cascade: $e');
          });
          updatedRecipeCount++;
        }
      }
      if (updatedRecipeCount > 0) {
        await _saveRecipesToLocal();
      }

      notifyListeners();

      FirebaseFirestore.instance.collection('settings').doc('recipe_properties').set({
        'property_templates': _recipePropertyTemplates,
      }, SetOptions(merge: true)).catchError((e) => debugPrint('Error saving recipe property template: $e'));

      addAuditLog(AuditLogModel(
        logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        userName: 'Ar-Ge / Reçete Masası',
        actionType: 'TEMPLATE_UPDATE',
        entityType: 'RECIPE',
        entityId: clean,
        timestamp: DateTime.now(),
        reason: 'Özellik şablonu güncellendi: "$oldTemplate" -> "$clean" ($updatedRecipeCount reçeteye otomatik uygulandı)',
      ));
    }
    return updatedRecipeCount;
  }

  Future<void> deleteRecipePropertyTemplate(String template) async {
    if (_recipePropertyTemplates.remove(template)) {
      await _saveRecipePropertyTemplatesToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('settings').doc('recipe_properties').set({
        'property_templates': _recipePropertyTemplates,
      }, SetOptions(merge: true)).catchError((e) => debugPrint('Error deleting recipe property template: $e'));
    }
  }

  void updateRawMaterialPrice(String materialId, double newPrice) {
    final idx = _rawMaterials.indexWhere((m) => m.materialId == materialId);
    if (idx != -1) {
      final updated = _rawMaterials[idx].copyWith(
        currentMarketPrice: newPrice,
        lastUpdated: DateTime.now(),
      );
      _rawMaterials[idx] = updated;
      _saveRawMaterialsToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('raw_materials').doc(materialId).set(updated.toMap()).catchError((e) {
        debugPrint('Firestore updateRawMaterialPrice error: $e');
      });

      addAuditLog(AuditLogModel(
        logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        userName: 'Fiyat Masası',
        actionType: 'PRICE_UPDATE',
        entityType: 'RAW_MATERIAL',
        entityId: materialId,
        timestamp: DateTime.now(),
        reason: 'Piyasa fiyatı güncellendi: $newPrice',
      ));
    }
  }

  void updateRawMaterialStock({
    required String materialId,
    required double newPhysicalKg,
    required String reason,
    String userName = 'Depo Sorumlusu',
  }) {
    final idx = _rawMaterials.indexWhere((m) => m.materialId == materialId);
    if (idx != -1) {
      final old = _rawMaterials[idx];
      final updated = old.copyWith(
        stock: old.stock.copyWith(physicalKg: newPhysicalKg),
        lastUpdated: DateTime.now(),
      );
      _rawMaterials[idx] = updated;
      _saveRawMaterialsToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('raw_materials').doc(materialId).set(updated.toMap()).catchError((e) {
        debugPrint('Firestore updateRawMaterialStock error: $e');
      });

      addAuditLog(AuditLogModel(
        logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        userName: userName,
        actionType: 'STOCK_CORRECTION',
        entityType: 'RAW_MATERIAL',
        entityId: materialId,
        timestamp: DateTime.now(),
        reason: reason,
        payload: {'before_kg': old.stock.physicalKg, 'after_kg': newPhysicalKg},
      ));
    }
  }

  /// Hammadde Mal Kabulü (Kantar / İrsaliye Girişi)
  void executeGoodsReceipt({
    required String materialId,
    required String supplierId,
    required String supplierName,
    required double netKg,
    required double unitPrice,
    required String currency,
    required String invoiceNo,
    required String plateNumber,
    String userName = 'Kantar / Mal Kabul',
  }) {
    // 1. Hammadde stoğunu artır
    final matIdx = _rawMaterials.indexWhere((m) => m.materialId == materialId);
    if (matIdx != -1) {
      final mat = _rawMaterials[matIdx];
      final updatedMat = mat.copyWith(
        stock: mat.stock.copyWith(physicalKg: mat.stock.physicalKg + netKg),
        lastPurchasePrice: unitPrice,
        currency: currency,
        lastUpdated: DateTime.now(),
      );
      _rawMaterials[matIdx] = updatedMat;
      _saveRawMaterialsToLocal();
      FirebaseFirestore.instance.collection('raw_materials').doc(materialId).set(updatedMat.toMap()).catchError((e) {
        debugPrint('Firestore goodsReceipt raw_material error: $e');
      });
    }

    // 2. Tedarikçi cari hesabına alacak kaydı işle
    final custIdx = _customers.indexWhere((c) => c.customerId == supplierId);
    final totalAmount = netKg * unitPrice;
    if (custIdx != -1) {
      final supplier = _customers[custIdx];
      final newTx = CustomerTransaction(
        id: 'TX-${DateTime.now().millisecondsSinceEpoch}',
        date: DateTime.now(),
        type: 'SUPPLIER_PURCHASE',
        documentNo: invoiceNo,
        description: 'İrsaliye ile $netKg kg ${matIdx != -1 ? _rawMaterials[matIdx].name : materialId} alımı (Plaka: $plateNumber)',
        credit: totalAmount,
        currency: currency,
      );
      final updatedList = List<CustomerTransaction>.from(supplier.transactions)..add(newTx);
      final updatedSupplier = supplier.copyWith(transactions: updatedList);
      _customers[custIdx] = updatedSupplier;
      _saveCustomersToLocal();
      FirebaseFirestore.instance.collection('customers').doc(supplierId).set(updatedSupplier.toMap()).catchError((e) {
        debugPrint('Firestore goodsReceipt customer error: $e');
      });
    }

    // 3. Denetim İzi (Yapılandırılmış Payload ile)
    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: userName,
      actionType: 'GOODS_RECEIPT',
      entityType: 'RAW_MATERIAL',
      entityId: materialId,
      timestamp: DateTime.now(),
      reason: 'Mal Kabul: $netKg kg, İrsaliye: $invoiceNo, Tedarikçi: $supplierName, Tutar: $totalAmount $currency',
      payload: {
        'material_id': materialId,
        'material_name': matIdx != -1 ? _rawMaterials[matIdx].name : materialId,
        'supplier_id': supplierId,
        'supplier_name': supplierName,
        'net_kg': netKg,
        'unit_price': unitPrice,
        'currency': currency,
        'invoice_no': invoiceNo,
        'plate_number': plateNumber,
      },
    ));

    notifyListeners();
  }

  /// Mal Kabul Kaydını Sil (Hammadde stoğunu ve Tedarikçi cari hareketini otomatik geri alır)
  void deleteGoodsReceipt(String logId) {
    final logIdx = _auditLogs.indexWhere((l) => l.logId == logId);
    if (logIdx == -1) return;
    final log = _auditLogs[logIdx];
    final p = log.payload;
    final materialId = p['material_id'] as String? ?? log.entityId;
    final netKg = (p['net_kg'] as num?)?.toDouble() ?? 0.0;
    final supplierId = p['supplier_id'] as String? ?? '';
    final invoiceNo = p['invoice_no'] as String? ?? '';

    // 1. Hammadde stoğundan düş (Stoklar eksiye düşebilmeli)
    if (materialId.isNotEmpty && netKg > 0) {
      final matIdx = _rawMaterials.indexWhere((m) => m.materialId == materialId);
      if (matIdx != -1) {
        final mat = _rawMaterials[matIdx];
        final updatedMat = mat.copyWith(
          stock: mat.stock.copyWith(
            physicalKg: mat.stock.physicalKg - netKg,
          ),
          lastUpdated: DateTime.now(),
        );
        _rawMaterials[matIdx] = updatedMat;
        _saveRawMaterialsToLocal();
        FirebaseFirestore.instance.collection('raw_materials').doc(materialId).set(updatedMat.toMap()).catchError((e) {
          debugPrint('Firestore deleteGoodsReceipt stock error: $e');
        });
      }
    }

    // 2. Tedarikçi cari hareketini sil
    if (supplierId.isNotEmpty) {
      final custIdx = _customers.indexWhere((c) => c.customerId == supplierId);
      if (custIdx != -1) {
        final cust = _customers[custIdx];
        final filteredTx = cust.transactions.where((t) => t.documentNo != invoiceNo).toList();
        final updatedCust = cust.copyWith(transactions: filteredTx);
        _customers[custIdx] = updatedCust;
        _saveCustomersToLocal();
        FirebaseFirestore.instance.collection('customers').doc(supplierId).set(updatedCust.toMap()).catchError((e) {
          debugPrint('Firestore deleteGoodsReceipt cust error: $e');
        });
      }
    }

    // 3. Logu kaldır
    _auditLogs.removeAt(logIdx);
    _saveAuditLogsToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('audit_logs').doc(logId).delete().catchError((e) {
      debugPrint('Firestore deleteGoodsReceipt log error: $e');
    });
  }

  /// Mal Kabul Kaydını Düzenle (Hammadde stoğunu ve cari hareketini otomatik eşitler)
  void updateGoodsReceipt({
    required String logId,
    required double newNetKg,
    required double newUnitPrice,
    required String newInvoiceNo,
    required String newPlateNumber,
  }) {
    final logIdx = _auditLogs.indexWhere((l) => l.logId == logId);
    if (logIdx == -1) return;
    final log = _auditLogs[logIdx];
    final p = log.payload;
    final materialId = p['material_id'] as String? ?? log.entityId;
    final oldNetKg = (p['net_kg'] as num?)?.toDouble() ?? 0.0;
    final supplierId = p['supplier_id'] as String? ?? '';
    final currency = p['currency'] as String? ?? 'USD';
    final supplierName = p['supplier_name'] as String? ?? '';

    final diffKg = newNetKg - oldNetKg;
    // 1. Hammadde stoğunu fark kadar güncelle
    if (materialId.isNotEmpty && diffKg != 0) {
      final matIdx = _rawMaterials.indexWhere((m) => m.materialId == materialId);
      if (matIdx != -1) {
        final mat = _rawMaterials[matIdx];
        final updatedMat = mat.copyWith(
          stock: mat.stock.copyWith(
            physicalKg: mat.stock.physicalKg + diffKg,
          ),
          lastPurchasePrice: newUnitPrice,
          lastUpdated: DateTime.now(),
        );
        _rawMaterials[matIdx] = updatedMat;
        _saveRawMaterialsToLocal();
        FirebaseFirestore.instance.collection('raw_materials').doc(materialId).set(updatedMat.toMap()).catchError((e) {
          debugPrint('Firestore updateGoodsReceipt stock error: $e');
        });
      }
    }

    // 2. Tedarikçi cari hareketini güncelle
    final newTotalAmount = newNetKg * newUnitPrice;
    if (supplierId.isNotEmpty) {
      final custIdx = _customers.indexWhere((c) => c.customerId == supplierId);
      if (custIdx != -1) {
        final cust = _customers[custIdx];
        final oldInvoiceNo = p['invoice_no'] as String? ?? '';
        final txList = List<CustomerTransaction>.from(cust.transactions);
        final txIdx = txList.indexWhere((t) => t.documentNo == oldInvoiceNo);
        if (txIdx != -1) {
          txList[txIdx] = txList[txIdx].copyWith(
            documentNo: newInvoiceNo,
            credit: newTotalAmount,
            description: 'İrsaliye ile $newNetKg kg alımı (Düzeltildi, Plaka: $newPlateNumber)',
          );
        }
        final updatedCust = cust.copyWith(transactions: txList);
        _customers[custIdx] = updatedCust;
        _saveCustomersToLocal();
        FirebaseFirestore.instance.collection('customers').doc(supplierId).set(updatedCust.toMap()).catchError((e) {
          debugPrint('Firestore updateGoodsReceipt cust error: $e');
        });
      }
    }

    // 3. Logu güncelle
    final updatedPayload = Map<String, dynamic>.from(p);
    updatedPayload['net_kg'] = newNetKg;
    updatedPayload['unit_price'] = newUnitPrice;
    updatedPayload['invoice_no'] = newInvoiceNo;
    updatedPayload['plate_number'] = newPlateNumber;

    final updatedLog = AuditLogModel(
      logId: log.logId,
      userName: log.userName,
      actionType: log.actionType,
      entityType: log.entityType,
      entityId: log.entityId,
      timestamp: log.timestamp,
      reason: 'Mal Kabul (Düzeltildi): $newNetKg kg, İrsaliye: $newInvoiceNo, Tedarikçi: $supplierName, Tutar: $newTotalAmount $currency',
      payload: updatedPayload,
    );
    _auditLogs[logIdx] = updatedLog;
    _saveAuditLogsToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('audit_logs').doc(logId).set(updatedLog.toMap()).catchError((e) {
      debugPrint('Firestore updateGoodsReceipt log error: $e');
    });
  }

  void addRecipe(RecipeModel recipe) {
    final idx = _recipes.indexWhere((r) => r.recipeId == recipe.recipeId);
    if (idx != -1) {
      _recipes[idx] = recipe;
    } else {
      _recipes.add(recipe);
    }
    _saveRecipesToLocal();
    notifyListeners();

    try {
      FirebaseFirestore.instance.collection('recipes').doc(recipe.recipeId).set(recipe.toMap()).catchError((e) {
        debugPrint('Firestore addRecipe error: $e');
      });
    } catch (e) {
      debugPrint('Firestore addRecipe init error: $e');
    }

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Ar-Ge / Reçete Masası',
      actionType: 'RECIPE_ADD',
      entityType: 'RECIPE',
      entityId: recipe.recipeId,
      timestamp: DateTime.now(),
      reason: 'Yeni reçete kaydedildi: ${recipe.name}',
    ));
  }

  void updateRecipe(RecipeModel recipe) {
    final idx = _recipes.indexWhere((r) => r.recipeId == recipe.recipeId);
    if (idx != -1) {
      _recipes[idx] = recipe;
      _saveRecipesToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('recipes').doc(recipe.recipeId).set(recipe.toMap()).catchError((e) {
        debugPrint('Firestore updateRecipe error: $e');
      });

      addAuditLog(AuditLogModel(
        logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        userName: 'Ar-Ge / Reçete Masası',
        actionType: 'RECIPE_UPDATE',
        entityType: 'RECIPE',
        entityId: recipe.recipeId,
        timestamp: DateTime.now(),
        reason: 'Reçete güncellendi: ${recipe.name}',
      ));
    }
  }

  void deleteRecipe(String recipeId) {
    _recipes.removeWhere((r) => r.recipeId == recipeId);
    _saveRecipesToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('recipes').doc(recipeId).delete().catchError((e) {
      debugPrint('Firestore deleteRecipe error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Ar-Ge / Reçete Masası',
      actionType: 'RECIPE_DELETE',
      entityType: 'RECIPE',
      entityId: recipeId,
      timestamp: DateTime.now(),
      reason: 'Reçete silindi: $recipeId',
    ));
  }

  void addCustomer(CustomerModel customer) {
    final idx = _customers.indexWhere((c) => c.customerId == customer.customerId);
    if (idx != -1) {
      _customers[idx] = customer;
    } else {
      _customers.add(customer);
    }
    _saveCustomersToLocal();
    notifyListeners();

    try {
      FirebaseFirestore.instance.collection('customers').doc(customer.customerId).set(customer.toMap()).catchError((e) {
        debugPrint('Firestore addCustomer error: $e');
      });
    } catch (e) {
      debugPrint('Firestore addCustomer init error: $e');
    }

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Kullanıcı',
      actionType: 'CUSTOMER_ADD',
      entityType: 'CUSTOMER',
      entityId: customer.customerId,
      timestamp: DateTime.now(),
      reason: 'Cari kartı eklendi: ${customer.name}',
    ));
  }

  void updateCustomer(CustomerModel customer) {
    final idx = _customers.indexWhere((c) => c.customerId == customer.customerId);
    if (idx != -1) {
      _customers[idx] = customer;
      _saveCustomersToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('customers').doc(customer.customerId).set(customer.toMap()).catchError((e) {
        debugPrint('Firestore updateCustomer error: $e');
      });
    }
  }

  void deleteCustomer(String customerId) {
    _customers.removeWhere((c) => c.customerId == customerId);
    _saveCustomersToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('customers').doc(customerId).delete().catchError((e) {
      debugPrint('Firestore deleteCustomer error: $e');
    });
  }

  /// Excel Toplu Veri Aktarımı (Cari, Hammadde, Reçete)
  Future<void> bulkImportData({
    required List<CustomerModel> newCustomers,
    required List<RawMaterialModel> newMaterials,
    required List<RecipeModel> newRecipes,
    bool overwrite = false,
  }) async {
    // 1. Carileri Eşle / Birleştir
    for (final c in newCustomers) {
      final idx = _customers.indexWhere((x) => x.name.toLowerCase() == c.name.toLowerCase() || x.customerId == c.customerId);
      if (idx != -1) {
        if (overwrite) _customers[idx] = c;
      } else {
        _customers.add(c);
      }
    }
    await _saveCustomersToLocal();

    // 2. Hammaddeleri Eşle / Birleştir
    for (final m in newMaterials) {
      final idx = _rawMaterials.indexWhere((x) => x.name.toLowerCase() == m.name.toLowerCase() || x.materialId == m.materialId);
      if (idx != -1) {
        if (overwrite) _rawMaterials[idx] = m;
      } else {
        _rawMaterials.add(m);
      }
    }
    await _saveRawMaterialsToLocal();

    // 3. Reçeteleri Eşle / Birleştir
    for (final r in newRecipes) {
      final idx = _recipes.indexWhere((x) => x.recipeId == r.recipeId);
      if (idx != -1) {
        if (overwrite) _recipes[idx] = r;
      } else {
        _recipes.add(r);
      }
    }
    await _saveRecipesToLocal();

    notifyListeners();

    // 4. Firestore Arka Plan Senkronizasyonu (Chunklar halinde)
    _syncBulkToFirestore(
      newCustomers: newCustomers,
      newMaterials: newMaterials,
      newRecipes: newRecipes,
    );

    // 5. Denetim İzi (Audit Log)
    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Yönetici (Excel Aktarımı)',
      actionType: 'BULK_IMPORT',
      entityType: 'SYSTEM',
      entityId: 'EXCEL_V1',
      timestamp: DateTime.now(),
      reason: "Excel'den toplu aktarım: ${newCustomers.length} Cari, ${newMaterials.length} Hammadde, ${newRecipes.length} Reçete işlendi.",
    ));
  }

  Future<void> _syncBulkToFirestore({
    required List<CustomerModel> newCustomers,
    required List<RawMaterialModel> newMaterials,
    required List<RecipeModel> newRecipes,
  }) async {
    try {
      final firestore = FirebaseFirestore.instance;

      // Customers chunk sync
      for (var i = 0; i < newCustomers.length; i += 400) {
        final end = (i + 400 < newCustomers.length) ? i + 400 : newCustomers.length;
        final batch = firestore.batch();
        for (var j = i; j < end; j++) {
          final c = newCustomers[j];
          batch.set(firestore.collection('customers').doc(c.customerId), c.toMap(), SetOptions(merge: true));
        }
        await batch.commit();
      }

      // Materials chunk sync
      for (var i = 0; i < newMaterials.length; i += 400) {
        final end = (i + 400 < newMaterials.length) ? i + 400 : newMaterials.length;
        final batch = firestore.batch();
        for (var j = i; j < end; j++) {
          final m = newMaterials[j];
          batch.set(firestore.collection('raw_materials').doc(m.materialId), m.toMap(), SetOptions(merge: true));
        }
        await batch.commit();
      }

      // Recipes chunk sync
      for (var i = 0; i < newRecipes.length; i += 400) {
        final end = (i + 400 < newRecipes.length) ? i + 400 : newRecipes.length;
        final batch = firestore.batch();
        for (var j = i; j < end; j++) {
          final r = newRecipes[j];
          batch.set(firestore.collection('recipes').doc(r.recipeId), r.toMap(), SetOptions(merge: true));
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Firestore bulk sync error: $e');
    }
  }

  void addCustomerTransaction(String customerId, CustomerTransaction tx) {
    final idx = _customers.indexWhere((c) => c.customerId == customerId);
    if (idx != -1) {
      final cust = _customers[idx];
      final updated = List<CustomerTransaction>.from(cust.transactions)..add(tx);
      final updatedCustomer = cust.copyWith(transactions: updated);
      _customers[idx] = updatedCustomer;
      _saveCustomersToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('customers').doc(customerId).set(updatedCustomer.toMap()).catchError((e) {
        debugPrint('Firestore addCustomerTransaction error: $e');
      });
    }
  }

  void addOrUpdateOrder(OrderModel order) {
    final idx = _orders.indexWhere((o) => o.orderId == order.orderId);
    if (idx != -1) {
      _orders[idx] = order;
    } else {
      _orders.add(order);
    }
    _saveOrdersToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('orders').doc(order.orderId).set(order.toMap()).catchError((e) {
      debugPrint('Firestore addOrUpdateOrder error: $e');
    });

    // İlgili carinin hareketlerine satış kaydı ekle
    final custIdx = _customers.indexWhere((c) => c.customerId == order.customerId);
    if (custIdx != -1 && order.status != 'QUOTE') {
      final cust = _customers[custIdx];
      final exists = cust.transactions.any((t) => t.documentNo == order.orderId);
      if (!exists) {
        final tx = CustomerTransaction(
          id: 'TX-${DateTime.now().millisecondsSinceEpoch}',
          date: DateTime.now(),
          type: 'INVOICE',
          documentNo: order.orderId,
          description: 'Sipariş Kaydı: ${order.recipeName} (${order.targetAmountKg} kg)',
          debit: order.totalWithTax,
          currency: order.currency,
        );
        final list = List<CustomerTransaction>.from(cust.transactions)..add(tx);
        final updatedCustomer = cust.copyWith(transactions: list);
        _customers[custIdx] = updatedCustomer;
        _saveCustomersToLocal();

        FirebaseFirestore.instance.collection('customers').doc(order.customerId).set(updatedCustomer.toMap()).catchError((e) {
          debugPrint('Firestore customer order tx error: $e');
        });
      }
    }
  }

  void deleteOrder(String orderId) {
    final existingOrder = _orders.where((o) => o.orderId == orderId).firstOrNull;
    if (existingOrder != null && existingOrder.status != 'QUOTE') {
      releaseRawMaterialsForOrder(existingOrder);
    }
    _orders.removeWhere((o) => o.orderId == orderId);
    _saveOrdersToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('orders').doc(orderId).delete().catchError((e) {
      debugPrint('Firestore deleteOrder error: $e');
    });

    // İlgili cariden faturayı sil
    for (int i = 0; i < _customers.length; i++) {
      final cust = _customers[i];
      if (cust.transactions.any((t) => t.documentNo == orderId)) {
        final filtered = cust.transactions.where((t) => t.documentNo != orderId).toList();
        final updatedCust = cust.copyWith(transactions: filtered);
        _customers[i] = updatedCust;
        _saveCustomersToLocal();
        FirebaseFirestore.instance.collection('customers').doc(cust.customerId).set(updatedCust.toMap()).catchError((e) {
          debugPrint('Firestore deleteOrder tx error: $e');
        });
        break;
      }
    }
  }

  void updateOrderStatus(String orderId, String newStatus) {
    final idx = _orders.indexWhere((o) => o.orderId == orderId);
    if (idx != -1) {
      final old = _orders[idx];
      final updated = old.copyWith(status: newStatus);
      _orders[idx] = updated;
      _saveOrdersToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('orders').doc(orderId).set(updated.toMap()).catchError((e) {
        debugPrint('Firestore updateOrderStatus error: $e');
      });

      // TEKLİF -> SİPARİŞ ONAYI GEÇİŞİ: Cari Hesaba Borç İşleme
      if (old.status == 'QUOTE' && newStatus != 'QUOTE') {
        final custIdx = _customers.indexWhere((c) => c.customerId == updated.customerId);
        if (custIdx != -1) {
          final cust = _customers[custIdx];
          final exists = cust.transactions.any((t) => t.documentNo == updated.orderId);
          if (!exists) {
            final tx = CustomerTransaction(
              id: 'TX-${DateTime.now().millisecondsSinceEpoch}',
              date: DateTime.now(),
              type: 'INVOICE',
              documentNo: updated.orderId,
              description: 'Onaylanan Sipariş Faturası: ${updated.recipeName} (${updated.targetAmountKg} kg)',
              debit: updated.totalWithTax,
              currency: updated.currency,
            );
            final list = List<CustomerTransaction>.from(cust.transactions)..add(tx);
            final updatedCust = cust.copyWith(transactions: list);
            _customers[custIdx] = updatedCust;
            _saveCustomersToLocal();
            FirebaseFirestore.instance.collection('customers').doc(cust.customerId).set(updatedCust.toMap()).catchError((e) {
              debugPrint('Firestore quote to order tx error: $e');
            });
          }
        }
      }
    }
  }

  void updateProducedAmount(String orderId, double producedKg) {
    final idx = _orders.indexWhere((o) => o.orderId == orderId);
    if (idx != -1) {
      final updated = _orders[idx].copyWith(
        producedAmountKg: _orders[idx].producedAmountKg + producedKg,
      );
      _orders[idx] = updated;
      _saveOrdersToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('orders').doc(orderId).set(updated.toMap()).catchError((e) {
        debugPrint('Firestore updateProducedAmount error: $e');
      });
    }
  }

  void addWorkOrder(WorkOrderModel workOrder) {
    final idx = _workOrders.indexWhere((w) => w.workOrderId == workOrder.workOrderId);
    if (idx != -1) {
      _workOrders[idx] = workOrder;
    } else {
      _workOrders.add(workOrder);
    }
    _saveWorkOrdersToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('work_orders').doc(workOrder.workOrderId).set(workOrder.toMap()).catchError((e) {
      debugPrint('Firestore addWorkOrder error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Üretim Planlama',
      actionType: 'WORK_ORDER_CREATE',
      entityType: 'WORK_ORDER',
      entityId: workOrder.workOrderId,
      timestamp: DateTime.now(),
      reason: 'Yeni iş emri açıldı: ${workOrder.recipeName} (${workOrder.assignedTargetKg} kg)',
    ));
  }

  void updateWorkOrder(WorkOrderModel workOrder) {
    final idx = _workOrders.indexWhere((w) => w.workOrderId == workOrder.workOrderId);
    if (idx != -1) {
      _workOrders[idx] = workOrder;
      _saveWorkOrdersToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('work_orders').doc(workOrder.workOrderId).set(workOrder.toMap()).catchError((e) {
        debugPrint('Firestore updateWorkOrder error: $e');
      });
    }
  }

  void addLot(LotModel lot) {
    final idx = _lots.indexWhere((l) => l.lotNumber == lot.lotNumber);
    if (idx != -1) {
      _lots[idx] = lot;
    } else {
      _lots.add(lot);
    }
    _saveLotsToLocal();

    FirebaseFirestore.instance.collection('lots').doc(lot.lotNumber).set(lot.toMap()).catchError((e) {
      debugPrint('Firestore addLot error: $e');
    });

    // 1. İş Emrini güncelle (üretilen kg)
    final woIdx = _workOrders.indexWhere((w) => w.workOrderId == lot.workOrderId);
    if (woIdx != -1) {
      final wo = _workOrders[woIdx];
      final updatedWo = wo.copyWith(
        currentProducedKg: wo.currentProducedKg + lot.netWeightKg,
        status: 'RUNNING',
      );
      _workOrders[woIdx] = updatedWo;
      _saveWorkOrdersToLocal();
      FirebaseFirestore.instance.collection('work_orders').doc(wo.workOrderId).set(updatedWo.toMap()).catchError((e) {
        debugPrint('Firestore updateWorkOrder error: $e');
      });
    }

    // 2. Ekstrüder Makine Verimini ve Tonajını güncelle
    for (int i = 0; i < _machines.length; i++) {
      final m = _machines[i];
      if (m.currentWorkOrderId == lot.workOrderId || (woIdx != -1 && m.name == _workOrders[woIdx].lineId)) {
        final newSessionKg = m.sessionProducedKg + lot.netWeightKg;
        final start = m.startedAt ?? DateTime.now().subtract(const Duration(minutes: 5));
        final elapsedMinutes = DateTime.now().difference(start).inMinutes;
        final hours = (elapsedMinutes < 5 ? 5 : elapsedMinutes) / 60.0;
        final liveEff = newSessionKg / hours;
        final updatedM = m.copyWith(
          sessionProducedKg: newSessionKg,
          currentEfficiencyKgPerHour: liveEff,
          status: 'ACTIVE',
        );
        _machines[i] = updatedM;
        FirebaseFirestore.instance.collection('machines').doc(m.id).set(updatedM.toMap()).catchError((e) {
          debugPrint('Firestore updateMachine error: $e');
        });
      }
    }
    _saveMachinesToLocal();

    // 3. Reçetedeki oranlara göre hammadde stoğundan sarfiyat düş
    final recipe = _recipes.where((r) => r.recipeId == lot.recipeId).firstOrNull ??
        (woIdx != -1 ? _recipes.where((r) => r.recipeId == _workOrders[woIdx].recipeId).firstOrNull : null);
    if (recipe != null && recipe.totalBatchKg > 0) {
      final factor = lot.netWeightKg / recipe.totalBatchKg;
      for (final item in recipe.items) {
        final consumedKg = item.amountKg * factor;
        final matIdx = _rawMaterials.indexWhere((m) => m.materialId == item.materialId);
        if (matIdx != -1) {
          final mat = _rawMaterials[matIdx];
          final updatedMat = mat.copyWith(
            stock: mat.stock.copyWith(
              physicalKg: mat.stock.physicalKg - consumedKg,
              reservedKg: (mat.stock.reservedKg - consumedKg).clamp(0.0, double.infinity),
            ),
            lastUpdated: DateTime.now(),
          );
          _rawMaterials[matIdx] = updatedMat;
          FirebaseFirestore.instance.collection('raw_materials').doc(mat.materialId).set(updatedMat.toMap()).catchError((e) {
            debugPrint('Firestore deduct stock error: $e');
          });
        }
      }
      _saveRawMaterialsToLocal();
    }

    // 4. Bağlı sipariş varsa üretilen miktarını artır
    if (lot.orderId.isNotEmpty) {
      updateProducedAmount(lot.orderId, lot.netWeightKg);
    }

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: lot.operatorName,
      actionType: 'LOT_PRODUCED',
      entityType: 'LOT',
      entityId: lot.lotNumber,
      timestamp: DateTime.now(),
      reason: 'Yeni lot üretildi ve depoya alındı: ${lot.netWeightKg} kg (Hammadde sarfiyatı stoktan düşüldü)',
    ));

    notifyListeners();
  }

  void deleteLot(String lotNumber) {
    final lotIdx = _lots.indexWhere((l) => l.lotNumber == lotNumber);
    if (lotIdx == -1) return;
    final lot = _lots[lotIdx];

    // 1. İş Emrinden düş
    final woIdx = _workOrders.indexWhere((w) => w.workOrderId == lot.workOrderId);
    if (woIdx != -1) {
      final wo = _workOrders[woIdx];
      final updatedWo = wo.copyWith(
        currentProducedKg: (wo.currentProducedKg - lot.netWeightKg).clamp(0.0, double.infinity),
      );
      _workOrders[woIdx] = updatedWo;
      _saveWorkOrdersToLocal();
      FirebaseFirestore.instance.collection('work_orders').doc(wo.workOrderId).set(updatedWo.toMap()).catchError((e) {
        debugPrint('Firestore revert work_order error: $e');
      });
    }

    // 2. Ekstrüderden düş
    for (int i = 0; i < _machines.length; i++) {
      final m = _machines[i];
      if (m.currentWorkOrderId == lot.workOrderId || (woIdx != -1 && m.name == _workOrders[woIdx].lineId)) {
        final newSessionKg = (m.sessionProducedKg - lot.netWeightKg).clamp(0.0, double.infinity);
        final updatedM = m.copyWith(sessionProducedKg: newSessionKg);
        _machines[i] = updatedM;
        FirebaseFirestore.instance.collection('machines').doc(m.id).set(updatedM.toMap()).catchError((e) {
          debugPrint('Firestore revert machine error: $e');
        });
      }
    }
    _saveMachinesToLocal();

    // 3. Reçete hammaddelerini stoğa iade et
    final recipe = _recipes.where((r) => r.recipeId == lot.recipeId).firstOrNull ??
        (woIdx != -1 ? _recipes.where((r) => r.recipeId == _workOrders[woIdx].recipeId).firstOrNull : null);
    if (recipe != null && recipe.totalBatchKg > 0) {
      final factor = lot.netWeightKg / recipe.totalBatchKg;
      for (final item in recipe.items) {
        final refundKg = item.amountKg * factor;
        final matIdx = _rawMaterials.indexWhere((m) => m.materialId == item.materialId);
        if (matIdx != -1) {
          final mat = _rawMaterials[matIdx];
          final updatedMat = mat.copyWith(
            stock: mat.stock.copyWith(
              physicalKg: mat.stock.physicalKg + refundKg,
              reservedKg: mat.stock.reservedKg + refundKg,
            ),
            lastUpdated: DateTime.now(),
          );
          _rawMaterials[matIdx] = updatedMat;
          FirebaseFirestore.instance.collection('raw_materials').doc(mat.materialId).set(updatedMat.toMap()).catchError((e) {
            debugPrint('Firestore refund stock error: $e');
          });
        }
      }
      _saveRawMaterialsToLocal();
    }

    // 4. Bağlı siparişten düş
    if (lot.orderId.isNotEmpty) {
      final ordIdx = _orders.indexWhere((o) => o.orderId == lot.orderId);
      if (ordIdx != -1) {
        final ord = _orders[ordIdx];
        final updatedOrd = ord.copyWith(
          producedAmountKg: (ord.producedAmountKg - lot.netWeightKg).clamp(0.0, double.infinity),
        );
        _orders[ordIdx] = updatedOrd;
        _saveOrdersToLocal();
        FirebaseFirestore.instance.collection('orders').doc(ord.orderId).set(updatedOrd.toMap()).catchError((e) {
          debugPrint('Firestore revert order error: $e');
        });
      }
    }

    _lots.removeAt(lotIdx);
    _saveLotsToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('lots').doc(lotNumber).delete().catchError((e) {
      debugPrint('Firestore deleteLot error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Sistem Yöneticisi',
      actionType: 'LOT_DELETED',
      entityType: 'LOT',
      entityId: lotNumber,
      timestamp: DateTime.now(),
      reason: 'Üretilen lot iptal edildi, harcanan hammaddeler stoğa iade edildi: $lotNumber (${lot.netWeightKg} kg)',
    ));
  }

  void addShipment(ShipmentModel shipment) {
    final idx = _shipments.indexWhere((s) => s.shipmentId == shipment.shipmentId);
    if (idx != -1) {
      _shipments[idx] = shipment;
    } else {
      _shipments.add(shipment);
    }
    _saveShipmentsToLocal();

    FirebaseFirestore.instance.collection('shipments').doc(shipment.shipmentId).set(shipment.toMap()).catchError((e) {
      debugPrint('Firestore addShipment error: $e');
    });

    // Sevk edilen lotları 'SHIPPED' olarak güncelle (mükerrer sevk engellenir!)
    for (final lotNo in shipment.selectedLotNumbers) {
      final lotIdx = _lots.indexWhere((l) => l.lotNumber == lotNo);
      if (lotIdx != -1) {
        final lot = _lots[lotIdx];
        final updatedLot = lot.copyWith(status: 'SHIPPED', shipmentId: shipment.shipmentId);
        _lots[lotIdx] = updatedLot;
        FirebaseFirestore.instance.collection('lots').doc(lotNo).set(updatedLot.toMap()).catchError((e) {
          debugPrint('Firestore mark lot shipped error: $e');
        });
      }
    }
    _saveLotsToLocal();

    // İlgili carinin hareketlerine sevk kaydı ekle
    final custIdx = _customers.indexWhere((c) => c.customerId == shipment.customerId);
    if (custIdx != -1) {
      final cust = _customers[custIdx];
      final newTx = CustomerTransaction(
        id: 'TX-${DateTime.now().millisecondsSinceEpoch}',
        date: shipment.shipmentDate,
        type: 'INVOICE',
        documentNo: shipment.shipmentId,
        description: 'İrsaliyeli Sevkiyat: ${shipment.totalKg} kg (${shipment.selectedLotNumbers.length} Lot, Araç: ${shipment.plateNumber})',
        debit: 0.0,
        currency: cust.defaultCurrency,
      );
      final list = List<CustomerTransaction>.from(cust.transactions)..add(newTx);
      final updatedCust = cust.copyWith(transactions: list);
      _customers[custIdx] = updatedCust;
      _saveCustomersToLocal();

      FirebaseFirestore.instance.collection('customers').doc(cust.customerId).set(updatedCust.toMap()).catchError((e) {
        debugPrint('Firestore addShipment customer tx error: $e');
      });
    }

    // Telegram Sevkiyat Bildirimi
    if (_telegramNotifyShipment && _telegramBotToken.isNotEmpty && _telegramChatId.isNotEmpty) {
      sendTelegramMessage(
        '🚚 *SEVKİYAT GERÇEKLEŞTİ (İRSALİYE KESİLDİ)*\n'
        '• *İrsaliye No:* ${shipment.shipmentId}\n'
        '• *Müşteri:* ${shipment.customerName}\n'
        '• *Araç / Şoför:* ${shipment.plateNumber} / ${shipment.driverName}\n'
        '• *Sevk Miktarı:* ${shipment.totalKg.toStringAsFixed(1)} kg (${shipment.selectedLotNumbers.length} Lot)',
      );
    }

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Sevkiyat Sorumlusu',
      actionType: 'DISPATCH_SHIPPED',
      entityType: 'SHIPMENT',
      entityId: shipment.shipmentId,
      timestamp: DateTime.now(),
      reason: '${shipment.customerName} firmasına ${shipment.totalKg} kg sevk edildi.',
    ));
  }

  void deleteShipment(String shipmentId) {
    final idx = _shipments.indexWhere((s) => s.shipmentId == shipmentId);
    if (idx != -1) {
      final s = _shipments[idx];

      // Sevk edilen lotları tekrar depoya serbest bırak
      for (final lotNo in s.selectedLotNumbers) {
        final lotIdx = _lots.indexWhere((l) => l.lotNumber == lotNo);
        if (lotIdx != -1) {
          final lot = _lots[lotIdx];
          final updatedLot = lot.copyWith(status: 'IN_WAREHOUSE', shipmentId: null);
          _lots[lotIdx] = updatedLot;
          FirebaseFirestore.instance.collection('lots').doc(lotNo).set(updatedLot.toMap()).catchError((e) {
            debugPrint('Firestore lot unship error: $e');
          });
        }
      }
      _saveLotsToLocal();

      // İlgili cariden irsaliye kaydını sil
      final custIdx = _customers.indexWhere((c) => c.customerId == s.customerId);
      if (custIdx != -1) {
        final cust = _customers[custIdx];
        final filteredTx = cust.transactions.where((t) => t.documentNo != shipmentId).toList();
        final updatedCust = cust.copyWith(transactions: filteredTx);
        _customers[custIdx] = updatedCust;
        _saveCustomersToLocal();
        FirebaseFirestore.instance.collection('customers').doc(cust.customerId).set(updatedCust.toMap()).catchError((e) {
          debugPrint('Firestore remove shipment tx error: $e');
        });
      }

      _shipments.removeAt(idx);
      _saveShipmentsToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('shipments').doc(shipmentId).delete().catchError((e) {
        debugPrint('Firestore deleteShipment error: $e');
      });

      addAuditLog(AuditLogModel(
        logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        userName: 'Sevkiyat Şefi',
        actionType: 'SHIPMENT_CANCELLED',
        entityType: 'SHIPMENT',
        entityId: shipmentId,
        timestamp: DateTime.now(),
        reason: 'Sevkiyat işlemi geri alındı, ${s.totalKg} kg lot tekrar serbest depoya döndü.',
      ));
    }
  }

  void addMachine(MachineModel machine) {
    final idx = _machines.indexWhere((m) => m.id == machine.id);
    if (idx != -1) {
      _machines[idx] = machine;
    } else {
      _machines.add(machine);
    }
    _saveMachinesToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('machines').doc(machine.id).set(machine.toMap()).catchError((e) {
      debugPrint('Firestore addMachine error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Üretim Müdürü',
      actionType: 'MACHINE_ADD',
      entityType: 'MACHINE',
      entityId: machine.id,
      timestamp: DateTime.now(),
      reason: 'Yeni makine / ekstrüder hattı tanımlandı: ${machine.name}',
    ));
  }

  void updateMachine(MachineModel machine) {
    final idx = _machines.indexWhere((m) => m.id == machine.id);
    if (idx != -1) {
      _machines[idx] = machine;
      _saveMachinesToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('machines').doc(machine.id).set(machine.toMap()).catchError((e) {
        debugPrint('Firestore updateMachine error: $e');
      });
    }
  }

  void deleteMachine(String machineId) {
    _machines.removeWhere((m) => m.id == machineId || m.name == machineId);
    _saveMachinesToLocal();
    notifyListeners();

    if (machineId.isNotEmpty) {
      FirebaseFirestore.instance.collection('machines').doc(machineId).delete().catchError((e) {
        debugPrint('Firestore deleteMachine error: $e');
      });
      FirebaseFirestore.instance.collection('machines').where('name', isEqualTo: machineId).get().then((snap) {
        for (final doc in snap.docs) {
          doc.reference.delete();
        }
      }).catchError((_) {});
    }
  }

  void addStockCount(StockCountModel count) {
    final idx = _stockCounts.indexWhere((c) => c.countId == count.countId);
    if (idx != -1) {
      _stockCounts[idx] = count;
    } else {
      _stockCounts.add(count);
    }
    _saveStockCountsToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('stock_counts').doc(count.countId).set(count.toMap()).catchError((e) {
      debugPrint('Firestore addStockCount error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: count.countedBy,
      actionType: 'STOCK_COUNT_ADD',
      entityType: 'INVENTORY',
      entityId: count.countId,
      timestamp: DateTime.now(),
      reason: 'Yeni depo sayımı kaydedildi (${count.countType})',
    ));
  }

  void applyStockCount(String countId, String userName) {
    final idx = _stockCounts.indexWhere((c) => c.countId == countId);
    if (idx == -1) return;

    final count = _stockCounts[idx];
    if (count.isApplied) return;

    for (final item in count.items) {
      if (item.category == 'HAMMADDE') {
        updateRawMaterialStock(
          materialId: item.itemId,
          newPhysicalKg: item.countedKg,
          reason: 'Depo Sayım Eşitlemesi ($countId - Fark: ${item.differenceKg > 0 ? '+' : ''}${item.differenceKg} kg)',
          userName: userName,
        );
      }
    }

    final updatedCount = count.copyWith(isApplied: true);
    _stockCounts[idx] = updatedCount;
    _saveStockCountsToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('stock_counts').doc(countId).set(updatedCount.toMap()).catchError((e) {
      debugPrint('Firestore applyStockCount error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: userName,
      actionType: 'STOCK_COUNT_APPLIED',
      entityType: 'INVENTORY',
      entityId: countId,
      timestamp: DateTime.now(),
      reason: 'Sayım onaylandı ve stoklara uygulandı. Toplam Fark: ${count.totalDifferenceKg} kg',
    ));
  }

  void deleteStockCount(String countId, String userName) {
    _stockCounts.removeWhere((c) => c.countId == countId);
    _saveStockCountsToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('stock_counts').doc(countId).delete().catchError((e) {
      debugPrint('Firestore deleteStockCount error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: userName,
      actionType: 'STOCK_COUNT_DELETE',
      entityType: 'INVENTORY',
      entityId: countId,
      timestamp: DateTime.now(),
      reason: 'Depo sayım kaydı silindi ($countId)',
    ));
  }

  void startMachine(String machineId, [String? workOrderId]) {
    final idx = _machines.indexWhere((m) => m.id == machineId);
    if (idx != -1) {
      final old = _machines[idx];
      final updated = old.copyWith(
        status: 'ACTIVE',
        startedAt: DateTime.now(),
        currentWorkOrderId: workOrderId ?? old.currentWorkOrderId,
      );
      _machines[idx] = updated;
      _saveMachinesToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('machines').doc(machineId).set(updated.toMap()).catchError((e) {
        debugPrint('Firestore startMachine error: $e');
      });
    }
  }

  void stopMachine(String machineId) {
    final idx = _machines.indexWhere((m) => m.id == machineId);
    if (idx != -1) {
      final old = _machines[idx];
      final updated = old.copyWith(
        status: 'STOPPED',
        stoppedAt: DateTime.now(),
      );
      _machines[idx] = updated;
      _saveMachinesToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('machines').doc(machineId).set(updated.toMap()).catchError((e) {
        debugPrint('Firestore stopMachine error: $e');
      });
    }
  }

  void archiveWorkOrder(String workOrderId) {
    final idx = _workOrders.indexWhere((w) => w.workOrderId == workOrderId);
    if (idx != -1) {
      final old = _workOrders[idx];
      final updated = old.copyWith(status: 'COMPLETED', endTime: DateTime.now());
      _workOrders[idx] = updated;
      _saveWorkOrdersToLocal();

      // Makineyi serbest bırak (Aktif Ekstrüderler sayfasından düşer)
      for (int i = 0; i < _machines.length; i++) {
        if (_machines[i].currentWorkOrderId == workOrderId || _machines[i].name == old.lineId) {
          _machines[i] = _machines[i].copyWith(
            clearWorkOrderId: true,
            status: 'STOPPED',
            resetSession: true,
          );
          FirebaseFirestore.instance.collection('machines').doc(_machines[i].id).set(_machines[i].toMap()).catchError((e) {
            debugPrint('Firestore machine release error: $e');
          });
        }
      }
      _saveMachinesToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('work_orders').doc(workOrderId).set(updated.toMap()).catchError((e) {
        debugPrint('Firestore archiveWorkOrder error: $e');
      });

      // İlgili sipariş varsa durumunu COMPLETED yap (böylece havuzdan düşer!)
      final ordIdx = _orders.indexWhere((o) => o.orderId == old.orderId);
      if (ordIdx != -1) {
        final ord = _orders[ordIdx];
        _orders[ordIdx] = ord.copyWith(status: 'COMPLETED');
        _saveOrdersToLocal();
        FirebaseFirestore.instance.collection('orders').doc(ord.orderId).set(_orders[ordIdx].toMap()).catchError((e) {
          debugPrint('Firestore order complete error: $e');
        });
      }

      // Telegram Bildirimi Gönder
      if (_telegramNotifyProductionComplete && _telegramBotToken.isNotEmpty && _telegramChatId.isNotEmpty) {
        sendTelegramMessage(
          '🏭 *ÜRETİM TAMAMLANDI & ARŞİVLENDİ*\n'
          '• *İş Emri:* ${old.workOrderId}\n'
          '• *Müşteri:* ${old.customerName}\n'
          '• *Ürün:* ${old.recipeName}\n'
          '• *Hat:* ${old.lineId} (${old.assignedOperator})\n'
          '• *Üretilen:* ${old.currentProducedKg.toStringAsFixed(1)} kg (Hedef: ${old.assignedTargetKg.toStringAsFixed(1)} kg)\n'
          '• *Fire:* ${old.currentWasteKg.toStringAsFixed(1)} kg',
        );
      }

      addAuditLog(AuditLogModel(
        logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        userName: 'Üretim Müdürü',
        actionType: 'WORK_ORDER_ARCHIVE',
        entityType: 'WORK_ORDER',
        entityId: workOrderId,
        timestamp: DateTime.now(),
        reason: '$workOrderId iş emri tamamlandı ve arşive kaldırıldı. Hat serbest bırakıldı.',
      ));
    }
  }

  /// Yanlış hatta başlatılan iş emrini iptal et / hattan kaldır
  void unassignWorkOrderFromMachine(String machineId, String workOrderId) {
    // 1. Makineyi durdur ve iş emrini kaldır
    final mIdx = _machines.indexWhere((m) => m.id == machineId || m.currentWorkOrderId == workOrderId);
    if (mIdx != -1) {
      _machines[mIdx] = _machines[mIdx].copyWith(
        clearWorkOrderId: true,
        status: 'STOPPED',
        resetSession: true,
      );
      _saveMachinesToLocal();
      FirebaseFirestore.instance.collection('machines').doc(_machines[mIdx].id).set(_machines[mIdx].toMap()).catchError((e) {
        debugPrint('Firestore unassign machine error: $e');
      });
    }

    // 2. İş emrini beklemeye / onaya al
    final woIdx = _workOrders.indexWhere((w) => w.workOrderId == workOrderId);
    if (woIdx != -1) {
      _workOrders[woIdx] = _workOrders[woIdx].copyWith(
        status: 'APPROVED',
        lineId: '',
      );
      _saveWorkOrdersToLocal();
      FirebaseFirestore.instance.collection('work_orders').doc(workOrderId).set(_workOrders[woIdx].toMap()).catchError((e) {
        debugPrint('Firestore unassign wo error: $e');
      });
    }

    notifyListeners();

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Üretim Sorumlusu',
      actionType: 'WORK_ORDER_CANCELLED_ON_MACHINE',
      entityType: 'WORK_ORDER',
      entityId: workOrderId,
      timestamp: DateTime.now(),
      reason: '$workOrderId nolu iş emri yanlış hattan iptal edildi ve boşa çıkarıldı.',
    ));
  }

  /// İş Emrini Tamamen Sil
  void deleteWorkOrder(String workOrderId) {
    // 1. Makineden kaldır
    for (int i = 0; i < _machines.length; i++) {
      if (_machines[i].currentWorkOrderId == workOrderId) {
        _machines[i] = _machines[i].copyWith(
          clearWorkOrderId: true,
          status: 'STOPPED',
          resetSession: true,
        );
        FirebaseFirestore.instance.collection('machines').doc(_machines[i].id).set(_machines[i].toMap()).catchError((e) {
          debugPrint('Firestore deleteWo machine release error: $e');
        });
      }
    }
    _saveMachinesToLocal();

    // 2. Listeden sil
    _workOrders.removeWhere((w) => w.workOrderId == workOrderId);
    _saveWorkOrdersToLocal();
    notifyListeners();

    FirebaseFirestore.instance.collection('work_orders').doc(workOrderId).delete().catchError((e) {
      debugPrint('Firestore deleteWorkOrder error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Yönetici',
      actionType: 'WORK_ORDER_DELETE',
      entityType: 'WORK_ORDER',
      entityId: workOrderId,
      timestamp: DateTime.now(),
      reason: '$workOrderId nolu iş emri sistemden kalıcı olarak silindi.',
    ));
  }

  /// İş Emrini Arşivden Aktif Üretime Geri Çağır
  void restoreWorkOrderFromArchive(String workOrderId) {
    final idx = _workOrders.indexWhere((w) => w.workOrderId == workOrderId);
    if (idx != -1) {
      final old = _workOrders[idx];
      final updated = old.copyWith(status: 'APPROVED');
      _workOrders[idx] = updated;
      _saveWorkOrdersToLocal();
      notifyListeners();

      FirebaseFirestore.instance.collection('work_orders').doc(workOrderId).set(updated.toMap()).catchError((e) {
        debugPrint('Firestore restoreWorkOrder error: $e');
      });

      addAuditLog(AuditLogModel(
        logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
        userName: 'Üretim Müdürü',
        actionType: 'WORK_ORDER_RESTORE',
        entityType: 'WORK_ORDER',
        entityId: workOrderId,
        timestamp: DateTime.now(),
        reason: '$workOrderId iş emri arşivden aktif üretime geri çağrıldı.',
      ));
    }
  }

  /// Sipariş Onaylandığında Reçeteye Göre Hammadde Rezerve Et (Çoklu Ürün Destekli)
  void reserveRawMaterialsForOrder(OrderModel order) {
    for (final item in order.allItems) {
      final recipe = _recipes.where((r) => r.recipeId == item.recipeId || r.name == item.recipeName).firstOrNull;
      if (recipe == null || recipe.totalBatchKg <= 0 || item.targetAmountKg <= 0) continue;

      final factor = item.targetAmountKg / recipe.totalBatchKg;
      for (final rItem in recipe.items) {
        final neededKg = rItem.amountKg * factor;
        final matIdx = _rawMaterials.indexWhere((m) => m.materialId == rItem.materialId || m.name == rItem.name);
        if (matIdx != -1) {
          final mat = _rawMaterials[matIdx];
          final updatedMat = mat.copyWith(
            stock: mat.stock.copyWith(
              reservedKg: mat.stock.reservedKg + neededKg,
            ),
            lastUpdated: DateTime.now(),
          );
          _rawMaterials[matIdx] = updatedMat;
          FirebaseFirestore.instance.collection('raw_materials').doc(mat.materialId).set(updatedMat.toMap()).catchError((e) {
            debugPrint('Firestore reserve stock error: $e');
          });
        }
      }
    }
    _saveRawMaterialsToLocal();
    notifyListeners();

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Sistem / Satış',
      actionType: 'STOCK_RESERVE',
      entityType: 'ORDER',
      entityId: order.orderId,
      timestamp: DateTime.now(),
      reason: '${order.orderId} nolu sipariş için hammadde rezervasyonu yapıldı.',
    ));
  }

  /// Sipariş İptal Edildiğinde / Silindiğinde Rezerve Stoğu Serbest Bırak (Çoklu Ürün Destekli)
  void releaseRawMaterialsForOrder(OrderModel order) {
    for (final item in order.allItems) {
      final recipe = _recipes.where((r) => r.recipeId == item.recipeId || r.name == item.recipeName).firstOrNull;
      if (recipe == null || recipe.totalBatchKg <= 0 || item.targetAmountKg <= 0) continue;

      final factor = item.targetAmountKg / recipe.totalBatchKg;
      for (final rItem in recipe.items) {
        final neededKg = rItem.amountKg * factor;
        final matIdx = _rawMaterials.indexWhere((m) => m.materialId == rItem.materialId || m.name == rItem.name);
        if (matIdx != -1) {
          final mat = _rawMaterials[matIdx];
          final updatedMat = mat.copyWith(
            stock: mat.stock.copyWith(
              reservedKg: (mat.stock.reservedKg - neededKg).clamp(0.0, double.infinity),
            ),
            lastUpdated: DateTime.now(),
          );
          _rawMaterials[matIdx] = updatedMat;
          FirebaseFirestore.instance.collection('raw_materials').doc(mat.materialId).set(updatedMat.toMap()).catchError((e) {
            debugPrint('Firestore release stock error: $e');
          });
        }
      }
    }
    _saveRawMaterialsToLocal();
    notifyListeners();
  }

  void updateLot(LotModel lot) {
    final idx = _lots.indexWhere((l) => l.lotNumber == lot.lotNumber);
    if (idx != -1) {
      _lots[idx] = lot;
      _saveLotsToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('lots').doc(lot.lotNumber).set(lot.toMap()).catchError((e) {
        debugPrint('Firestore updateLot error: $e');
      });
    }
  }

  void revertLot(String lotNumber) {
    deleteLot(lotNumber);
  }

  void updateShipment(ShipmentModel shipment) {
    final idx = _shipments.indexWhere((s) => s.shipmentId == shipment.shipmentId);
    if (idx != -1) {
      _shipments[idx] = shipment;
      _saveShipmentsToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('shipments').doc(shipment.shipmentId).set(shipment.toMap()).catchError((e) {
        debugPrint('Firestore updateShipment error: $e');
      });
    }
  }

  void revertShipment(String shipmentId, {String? reason}) {
    deleteShipment(shipmentId);
  }

  void revertOrderToQuote(String orderId) {
    updateOrderStatus(orderId, 'QUOTE');
  }

  /// Tüm verileri hem yerel depolama hem de Firestore bulutundan temizler
  Future<void> clearAllData() async {
    _rawMaterials.clear();
    _recipes.clear();
    _orders.clear();
    _workOrders.clear();
    _lots.clear();
    _customers.clear();
    _shipments.clear();
    _auditLogs.clear();
    _stockCounts.clear();
    _machines.clear();

    await _saveAllToLocal();
    notifyListeners();

    final collections = [
      'raw_materials', 'recipes', 'orders', 'work_orders',
      'lots', 'customers', 'shipments', 'machines', 'stock_counts', 'audit_logs',
      'finance_accounts', 'cheques', 'expenses', 'finance_transactions'
    ];
    for (final col in collections) {
      try {
        final snap = await FirebaseFirestore.instance.collection(col).get();
        for (final doc in snap.docs) {
          await doc.reference.delete();
        }
      } catch (e) {
        debugPrint('Firestore $col temizleme hatası: $e');
      }
    }
  }

  // ==========================================
  // --- FİNANS & MUHASEBE MODÜLÜ METOTLARI ---
  // ==========================================

  // --- Kasa & Banka Hesapları ---
  Future<void> addFinanceAccount(FinanceAccountModel account) async {
    _financeAccounts.add(account);
    await _saveFinanceAccountsToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('finance_accounts').doc(account.id).set(account.toMap()).catchError((e) {
      debugPrint('Firestore addFinanceAccount error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Finans / Muhasebe',
      actionType: 'FINANCE_ACCOUNT_CREATED',
      entityType: 'FINANCE_ACCOUNT',
      entityId: account.id,
      timestamp: DateTime.now(),
      reason: '${account.name} hesabı oluşturuldu (İlk Bakiye: ${account.balance} ${account.currency}).',
    ));
  }

  Future<void> updateFinanceAccount(FinanceAccountModel account) async {
    final idx = _financeAccounts.indexWhere((a) => a.id == account.id);
    if (idx != -1) {
      _financeAccounts[idx] = account;
      await _saveFinanceAccountsToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('finance_accounts').doc(account.id).set(account.toMap()).catchError((e) {
        debugPrint('Firestore updateFinanceAccount error: $e');
      });
    }
  }

  Future<void> deleteFinanceAccount(String accountId) async {
    _financeAccounts.removeWhere((a) => a.id == accountId);
    await _saveFinanceAccountsToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('finance_accounts').doc(accountId).delete().catchError((e) {
      debugPrint('Firestore deleteFinanceAccount error: $e');
    });
  }

  // --- Hesaplar Arası Virman / Transfer ---
  Future<void> transferBetweenAccounts({
    required String sourceAccountId,
    required String targetAccountId,
    required double sourceAmount,
    required double targetAmount,
    required double exchangeRate,
    required String description,
  }) async {
    final srcIdx = _financeAccounts.indexWhere((a) => a.id == sourceAccountId);
    final tgtIdx = _financeAccounts.indexWhere((a) => a.id == targetAccountId);
    if (srcIdx == -1 || tgtIdx == -1) return;

    final src = _financeAccounts[srcIdx];
    final tgt = _financeAccounts[tgtIdx];

    final updatedSrc = src.copyWith(balance: src.balance - sourceAmount);
    final updatedTgt = tgt.copyWith(balance: tgt.balance + targetAmount);

    _financeAccounts[srcIdx] = updatedSrc;
    _financeAccounts[tgtIdx] = updatedTgt;
    await _saveFinanceAccountsToLocal();

    FirebaseFirestore.instance.collection('finance_accounts').doc(src.id).set(updatedSrc.toMap()).catchError((_) {});
    FirebaseFirestore.instance.collection('finance_accounts').doc(tgt.id).set(updatedTgt.toMap()).catchError((_) {});

    final now = DateTime.now();
    final txId = 'FTX-${now.millisecondsSinceEpoch}';

    final tx = FinanceTransactionModel(
      id: txId,
      date: now,
      type: 'TRANSFER',
      subType: 'ACCOUNT_TRANSFER',
      accountId: src.id,
      accountName: src.name,
      targetAccountId: tgt.id,
      amount: sourceAmount,
      currency: src.currency,
      exchangeRate: exchangeRate,
      description: description.isNotEmpty ? description : '${src.name} hesabından ${tgt.name} hesabına virman',
    );

    _financeTransactions.insert(0, tx);
    await _saveFinanceTransactionsToLocal();
    FirebaseFirestore.instance.collection('finance_transactions').doc(tx.id).set(tx.toMap()).catchError((_) {});

    notifyListeners();
  }

  // --- Çek İşlemleri & Ciro Zinciri ---
  Future<void> addCheque(ChequeModel cheque) async {
    _cheques.insert(0, cheque);
    await _saveChequesToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('cheques').doc(cheque.id).set(cheque.toMap()).catchError((e) {
      debugPrint('Firestore addCheque error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Finans / Çek',
      actionType: 'CHEQUE_ADDED',
      entityType: 'CHEQUE',
      entityId: cheque.id,
      timestamp: DateTime.now(),
      reason: '${cheque.chequeNumber} nolu çek portföye eklendi (${cheque.amount} ${cheque.currency}, Keşideci: ${cheque.drawerName ?? cheque.fromCustomerName}).',
    ));
  }

  Future<void> updateCheque(ChequeModel cheque) async {
    final idx = _cheques.indexWhere((c) => c.id == cheque.id);
    if (idx != -1) {
      _cheques[idx] = cheque;
      await _saveChequesToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('cheques').doc(cheque.id).set(cheque.toMap()).catchError((e) {
        debugPrint('Firestore updateCheque error: $e');
      });
    }
  }

  Future<void> deleteCheque(String chequeId) async {
    final toDelete = _cheques.where((c) => c.id == chequeId || c.chequeNumber == chequeId).toList();
    _cheques.removeWhere((c) => c.id == chequeId || c.chequeNumber == chequeId);
    _financeTransactions.removeWhere((t) => t.chequeId == chequeId || (toDelete.isNotEmpty && t.documentNo == toDelete.first.chequeNumber));
    await _saveChequesToLocal();
    await _saveFinanceTransactionsToLocal();
    notifyListeners();

    for (final ch in toDelete) {
      if (ch.id.isNotEmpty) {
        FirebaseFirestore.instance.collection('cheques').doc(ch.id).delete().catchError((e) {
          debugPrint('Firestore deleteCheque error: $e');
        });
      }
      if (ch.chequeNumber.isNotEmpty) {
        FirebaseFirestore.instance.collection('cheques').where('cheque_number', isEqualTo: ch.chequeNumber).get().then((snap) {
          for (final doc in snap.docs) {
            doc.reference.delete();
          }
        }).catchError((_) {});
      }
    }
  }

  /// Çeki Başka Bir Cari Firmaya veya Masrafa Cirola (Endorse)
  Future<void> endorseCheque({
    required String chequeId,
    required String endorsedToCustomerId,
    required String endorsedToCustomerName,
    required String endorsedDescription,
    double? currentUsdRate,
  }) async {
    final idx = _cheques.indexWhere((c) => c.id == chequeId);
    if (idx == -1) return;

    final oldCheque = _cheques[idx];
    final now = DateTime.now();

    final updatedCheque = oldCheque.copyWith(
      status: 'ENDORSED',
      endorsedToCustomerId: endorsedToCustomerId,
      endorsedToCustomerName: endorsedToCustomerName,
      endorsedDate: now,
      endorsedDescription: endorsedDescription,
    );

    _cheques[idx] = updatedCheque;
    await _saveChequesToLocal();
    FirebaseFirestore.instance.collection('cheques').doc(chequeId).set(updatedCheque.toMap()).catchError((_) {});

    // Cirolanan firmanın (Tedarikçinin) cari hesabına ödeme olarak yansıt
    if (endorsedToCustomerId.isNotEmpty) {
      final custIdx = _customers.indexWhere((c) => c.customerId == endorsedToCustomerId);
      if (custIdx != -1) {
        final cust = _customers[custIdx];
        final rate = currentUsdRate ?? usdTrySell;
        double originalAmount = oldCheque.amount;
        String origCurrency = oldCheque.currency;

        double debitAmount = 0.0;
        if (cust.defaultCurrency == origCurrency) {
          debitAmount = originalAmount;
        } else if (cust.defaultCurrency == 'USD' && origCurrency == 'TRY') {
          debitAmount = rate > 0 ? originalAmount / rate : 0.0;
        } else if (cust.defaultCurrency == 'TRY' && origCurrency == 'USD') {
          debitAmount = originalAmount * rate;
        } else {
          debitAmount = originalAmount;
        }

        final tx = CustomerTransaction(
          id: 'TX-CIRO-${now.millisecondsSinceEpoch}',
          date: now,
          type: 'SUPPLIER_PAYMENT',
          documentNo: oldCheque.chequeNumber,
          description: 'Çek Cirolama: ${oldCheque.bankName} - ${oldCheque.chequeNumber} nolu çek (${oldCheque.drawerName ?? oldCheque.fromCustomerName}). $endorsedDescription',
          debit: debitAmount,
          credit: 0.0,
          currency: cust.defaultCurrency,
          originalAmount: originalAmount,
          originalCurrency: origCurrency,
          exchangeRate: rate,
        );

        final updatedList = List<CustomerTransaction>.from(cust.transactions)..add(tx);
        final updatedCust = cust.copyWith(transactions: updatedList);
        _customers[custIdx] = updatedCust;
        await _saveCustomersToLocal();
        FirebaseFirestore.instance.collection('customers').doc(endorsedToCustomerId).set(updatedCust.toMap()).catchError((_) {});
      }
    }

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Finans / Ciro',
      actionType: 'CHEQUE_ENDORSED',
      entityType: 'CHEQUE',
      entityId: chequeId,
      timestamp: now,
      reason: '${oldCheque.chequeNumber} nolu çek $endorsedToCustomerName carisine cirolandı ($endorsedDescription).',
    ));

    notifyListeners();
  }

  /// Portföydeki Çeki Banka Hesabına veya Kasaya Tahsil Et
  Future<void> collectCheque({
    required String chequeId,
    required String targetAccountId,
    double? currentUsdRate,
  }) async {
    final cIdx = _cheques.indexWhere((c) => c.id == chequeId);
    final aIdx = _financeAccounts.indexWhere((a) => a.id == targetAccountId);
    if (cIdx == -1 || aIdx == -1) return;

    final chq = _cheques[cIdx];
    final acc = _financeAccounts[aIdx];
    final now = DateTime.now();
    final rate = currentUsdRate ?? (chq.currency == 'USD' ? usdTrySell : (1.0 / (usdTrySell > 0 ? usdTrySell : 1.0)));

    double amountToAdd = chq.amount;
    if (acc.currency != chq.currency) {
      if (acc.currency == 'TRY' && chq.currency == 'USD') {
        amountToAdd = chq.amount * usdTrySell;
      } else if (acc.currency == 'USD' && chq.currency == 'TRY') {
        amountToAdd = usdTrySell > 0 ? chq.amount / usdTrySell : 0.0;
      }
    }

    final updatedChq = chq.copyWith(
      status: 'COLLECTED',
      collectedDate: now,
      collectedAccountId: acc.id,
    );
    _cheques[cIdx] = updatedChq;

    final updatedAcc = acc.copyWith(balance: acc.balance + amountToAdd);
    _financeAccounts[aIdx] = updatedAcc;

    await _saveChequesToLocal();
    await _saveFinanceAccountsToLocal();

    FirebaseFirestore.instance.collection('cheques').doc(chq.id).set(updatedChq.toMap()).catchError((_) {});
    FirebaseFirestore.instance.collection('finance_accounts').doc(acc.id).set(updatedAcc.toMap()).catchError((_) {});

    // Finans hareketi oluştur
    final tx = FinanceTransactionModel(
      id: 'FTX-COLL-${now.millisecondsSinceEpoch}',
      date: now,
      type: 'INCOME',
      subType: 'CHEQUE_COLLECTION',
      accountId: acc.id,
      accountName: acc.name,
      amount: amountToAdd,
      currency: acc.currency,
      chequeId: chq.id,
      exchangeRate: rate,
      description: '${chq.bankName} - ${chq.chequeNumber} nolu çek tahsil edildi (${chq.drawerName ?? chq.fromCustomerName}).',
    );
    _financeTransactions.insert(0, tx);
    await _saveFinanceTransactionsToLocal();
    FirebaseFirestore.instance.collection('finance_transactions').doc(tx.id).set(tx.toMap()).catchError((_) {});

    notifyListeners();
  }

  // --- Gider & Masraf Faturaları / Tahakkuk & Ödemeleri ---
  Future<void> addExpense(ExpenseModel expense) async {
    _expenses.insert(0, expense);
    await _saveExpensesToLocal();
    notifyListeners();
    FirebaseFirestore.instance.collection('expenses').doc(expense.id).set(expense.toMap()).catchError((e) {
      debugPrint('Firestore addExpense error: $e');
    });

    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Finans / Gider',
      actionType: 'EXPENSE_ADDED',
      entityType: 'EXPENSE',
      entityId: expense.id,
      timestamp: DateTime.now(),
      reason: '${expense.category} kategorisinde masraf kaydedildi: ${expense.title} (${expense.amountOriginal} ${expense.currency}).',
    ));
  }

  Future<void> updateExpense(ExpenseModel expense) async {
    final idx = _expenses.indexWhere((e) => e.id == expense.id);
    if (idx != -1) {
      _expenses[idx] = expense;
      await _saveExpensesToLocal();
      notifyListeners();
      FirebaseFirestore.instance.collection('expenses').doc(expense.id).set(expense.toMap()).catchError((e) {
        debugPrint('Firestore updateExpense error: $e');
      });
    }
  }

  Future<void> deleteExpense(String expenseId) async {
    final toDelete = _expenses.where((e) => e.id == expenseId || e.documentNo == expenseId).toList();
    _expenses.removeWhere((e) => e.id == expenseId || e.documentNo == expenseId);
    _financeTransactions.removeWhere((t) => t.expenseId == expenseId || (toDelete.isNotEmpty && t.documentNo == toDelete.first.documentNo));
    await _saveExpensesToLocal();
    await _saveFinanceTransactionsToLocal();
    notifyListeners();

    for (final exp in toDelete) {
      if (exp.id.isNotEmpty) {
        FirebaseFirestore.instance.collection('expenses').doc(exp.id).delete().catchError((e) {
          debugPrint('Firestore deleteExpense error: $e');
        });
      }
      if (exp.documentNo.isNotEmpty) {
        FirebaseFirestore.instance.collection('expenses').where('document_no', isEqualTo: exp.documentNo).get().then((snap) {
          for (final doc in snap.docs) {
            doc.reference.delete();
          }
        }).catchError((_) {});
        FirebaseFirestore.instance.collection('finance_transactions').where('document_no', isEqualTo: exp.documentNo).get().then((snap) {
          for (final doc in snap.docs) {
            doc.reference.delete();
          }
        }).catchError((_) {});
      }
    }
  }

  Future<void> deleteFinanceTransaction(String transactionId) async {
    _financeTransactions.removeWhere((t) => t.id == transactionId);
    await _saveFinanceTransactionsToLocal();
    notifyListeners();

    if (transactionId.isNotEmpty) {
      FirebaseFirestore.instance.collection('finance_transactions').doc(transactionId).delete().catchError((e) {
        debugPrint('Firestore deleteFinanceTransaction error: $e');
      });
    }
  }

  /// Masrafı Kasa veya Bankadan Nakit Öde
  Future<void> payExpenseWithAccount({
    required String expenseId,
    required String accountId,
    required double paidAmount,
    double? currentUsdRate,
  }) async {
    final expIdx = _expenses.indexWhere((e) => e.id == expenseId);
    final accIdx = _financeAccounts.indexWhere((a) => a.id == accountId);
    if (expIdx == -1 || accIdx == -1) return;

    final exp = _expenses[expIdx];
    final acc = _financeAccounts[accIdx];
    final now = DateTime.now();

    // Hesaptan düşülecek tutar
    double deductAmount = paidAmount;
    if (acc.currency != exp.currency) {
      if (acc.currency == 'TRY' && exp.currency == 'USD') {
        deductAmount = paidAmount * usdTrySell;
      } else if (acc.currency == 'USD' && exp.currency == 'TRY') {
        deductAmount = usdTrySell > 0 ? paidAmount / usdTrySell : 0.0;
      }
    }

    final updatedAcc = acc.copyWith(balance: acc.balance - deductAmount);
    _financeAccounts[accIdx] = updatedAcc;

    final updatedExp = exp.copyWith(
      status: 'PAID',
      paidAmountOriginal: exp.paidAmountOriginal + paidAmount,
      paidAccountId: acc.id,
      paidAccountName: acc.name,
      paidDate: now,
    );
    _expenses[expIdx] = updatedExp;

    await _saveFinanceAccountsToLocal();
    await _saveExpensesToLocal();

    FirebaseFirestore.instance.collection('finance_accounts').doc(acc.id).set(updatedAcc.toMap()).catchError((_) {});
    FirebaseFirestore.instance.collection('expenses').doc(exp.id).set(updatedExp.toMap()).catchError((_) {});

    // Finans hareketi
    final tx = FinanceTransactionModel(
      id: 'FTX-EXP-${now.millisecondsSinceEpoch}',
      date: now,
      type: 'EXPENSE',
      subType: 'EXPENSE_PAYMENT',
      accountId: acc.id,
      accountName: acc.name,
      amount: deductAmount,
      currency: acc.currency,
      expenseId: exp.id,
      exchangeRate: exp.exchangeRate,
      description: 'Gider Ödemesi: ${exp.title} (${exp.category})',
    );
    _financeTransactions.insert(0, tx);
    await _saveFinanceTransactionsToLocal();
    FirebaseFirestore.instance.collection('finance_transactions').doc(tx.id).set(tx.toMap()).catchError((_) {});

    notifyListeners();
  }

  /// Masrafı Portföydeki Çek ile Öde (Çeki Cirolayarak)
  Future<void> payExpenseWithCheque({
    required String expenseId,
    required String chequeId,
    double? currentUsdRate,
  }) async {
    final expIdx = _expenses.indexWhere((e) => e.id == expenseId);
    final chqIdx = _cheques.indexWhere((c) => c.id == chequeId);
    if (expIdx == -1 || chqIdx == -1) return;

    final exp = _expenses[expIdx];
    final chq = _cheques[chqIdx];
    final now = DateTime.now();

    final updatedChq = chq.copyWith(
      status: 'ENDORSED',
      endorsedToCustomerName: 'Masraf Ödemesi: ${exp.title}',
      endorsedDate: now,
      endorsedDescription: 'Gider faturasına ödendi: ${exp.documentNo} - ${exp.title}',
    );
    _cheques[chqIdx] = updatedChq;

    final updatedExp = exp.copyWith(
      status: 'PAID',
      paidAmountOriginal: exp.paidAmountOriginal + chq.amount,
      paidChequeId: chq.id,
      paidDate: now,
    );
    _expenses[expIdx] = updatedExp;

    await _saveChequesToLocal();
    await _saveExpensesToLocal();

    FirebaseFirestore.instance.collection('cheques').doc(chq.id).set(updatedChq.toMap()).catchError((_) {});
    FirebaseFirestore.instance.collection('expenses').doc(exp.id).set(updatedExp.toMap()).catchError((_) {});

    notifyListeners();
  }

  // --- Cari Tahsilat & Ödeme Girişi (Kasa / Banka / Çek ile) ---
  Future<void> executeCustomerCollection({
    required String customerId,
    required String collectionMethod, // 'CASH', 'BANK', 'CHEQUE'
    required double amount,
    required String currency,
    String? accountId, // CASH veya BANK ise
    ChequeModel? newCheque, // CHEQUE ise
    required String documentNo,
    required String description,
    double? exchangeRate,
  }) async {
    final cIdx = _customers.indexWhere((c) => c.customerId == customerId);
    if (cIdx == -1) return;

    final cust = _customers[cIdx];
    final now = DateTime.now();
    final rate = exchangeRate ?? (currency == 'USD' ? usdTrySell : 1.0);

    // Cari alacaklanır (borcu azalır)
    double creditInCustCur = amount;
    if (cust.defaultCurrency != currency) {
      if (cust.defaultCurrency == 'USD' && currency == 'TRY') {
        creditInCustCur = rate > 0 ? amount / rate : 0.0;
      } else if (cust.defaultCurrency == 'TRY' && currency == 'USD') {
        creditInCustCur = amount * rate;
      }
    }

    final custTx = CustomerTransaction(
      id: 'TX-PAY-${now.millisecondsSinceEpoch}',
      date: now,
      type: 'PAYMENT',
      documentNo: documentNo,
      description: description.isNotEmpty ? description : 'Tahsilat Alındı ($collectionMethod)',
      debit: 0.0,
      credit: creditInCustCur,
      currency: cust.defaultCurrency,
      originalAmount: amount,
      originalCurrency: currency,
      exchangeRate: rate,
    );

    final updatedCustList = List<CustomerTransaction>.from(cust.transactions)..add(custTx);
    final updatedCust = cust.copyWith(transactions: updatedCustList);
    _customers[cIdx] = updatedCust;
    await _saveCustomersToLocal();
    FirebaseFirestore.instance.collection('customers').doc(customerId).set(updatedCust.toMap()).catchError((_) {});

    // Kasa / Banka veya Çek girişi
    if ((collectionMethod == 'CASH' || collectionMethod == 'BANK') && accountId != null) {
      final aIdx = _financeAccounts.indexWhere((a) => a.id == accountId);
      if (aIdx != -1) {
        final acc = _financeAccounts[aIdx];
        double addAmt = amount;
        if (acc.currency != currency) {
          if (acc.currency == 'TRY' && currency == 'USD') {
            addAmt = amount * rate;
          } else if (acc.currency == 'USD' && currency == 'TRY') {
            addAmt = rate > 0 ? amount / rate : 0.0;
          }
        }
        final updatedAcc = acc.copyWith(balance: acc.balance + addAmt);
        _financeAccounts[aIdx] = updatedAcc;
        await _saveFinanceAccountsToLocal();
        FirebaseFirestore.instance.collection('finance_accounts').doc(acc.id).set(updatedAcc.toMap()).catchError((_) {});

        final fTx = FinanceTransactionModel(
          id: 'FTX-COL-${now.millisecondsSinceEpoch}',
          date: now,
          type: 'INCOME',
          subType: 'CUSTOMER_COLLECTION',
          accountId: acc.id,
          accountName: acc.name,
          amount: addAmt,
          currency: acc.currency,
          customerId: cust.customerId,
          customerName: cust.name,
          documentNo: documentNo,
          exchangeRate: rate,
          description: 'Cari Tahsilat: ${cust.name} ($description)',
        );
        _financeTransactions.insert(0, fTx);
        await _saveFinanceTransactionsToLocal();
        FirebaseFirestore.instance.collection('finance_transactions').doc(fTx.id).set(fTx.toMap()).catchError((_) {});
      }
    } else if (collectionMethod == 'CHEQUE' && newCheque != null) {
      await addCheque(newCheque);
    }

    notifyListeners();
  }

  Future<void> executeCustomerPayment({
    required String customerId,
    required String paymentMethod, // 'CASH', 'BANK', 'ENDORSE_CHEQUE', 'OWN_CHEQUE'
    required double amount,
    required String currency,
    String? accountId, // CASH veya BANK ise
    String? endorseChequeId, // ENDORSE_CHEQUE ise
    ChequeModel? ownCheque, // OWN_CHEQUE ise
    required String documentNo,
    required String description,
    double? exchangeRate,
  }) async {
    final cIdx = _customers.indexWhere((c) => c.customerId == customerId);
    if (cIdx == -1) return;

    final cust = _customers[cIdx];
    final now = DateTime.now();
    final rate = exchangeRate ?? (currency == 'USD' ? usdTrySell : 1.0);

    // Cari borçlanır (alacağı azalır)
    double debitInCustCur = amount;
    if (cust.defaultCurrency != currency) {
      if (cust.defaultCurrency == 'USD' && currency == 'TRY') {
        debitInCustCur = rate > 0 ? amount / rate : 0.0;
      } else if (cust.defaultCurrency == 'TRY' && currency == 'USD') {
        debitInCustCur = amount * rate;
      }
    }

    final custTx = CustomerTransaction(
      id: 'TX-CUSTPAY-${now.millisecondsSinceEpoch}',
      date: now,
      type: 'SUPPLIER_PAYMENT',
      documentNo: documentNo,
      description: description.isNotEmpty ? description : 'Ödeme Yapıldı ($paymentMethod)',
      debit: debitInCustCur,
      credit: 0.0,
      currency: cust.defaultCurrency,
      originalAmount: amount,
      originalCurrency: currency,
      exchangeRate: rate,
    );

    final updatedCustList = List<CustomerTransaction>.from(cust.transactions)..add(custTx);
    final updatedCust = cust.copyWith(transactions: updatedCustList);
    _customers[cIdx] = updatedCust;
    await _saveCustomersToLocal();
    FirebaseFirestore.instance.collection('customers').doc(customerId).set(updatedCust.toMap()).catchError((_) {});

    if ((paymentMethod == 'CASH' || paymentMethod == 'BANK') && accountId != null) {
      final aIdx = _financeAccounts.indexWhere((a) => a.id == accountId);
      if (aIdx != -1) {
        final acc = _financeAccounts[aIdx];
        double deductAmt = amount;
        if (acc.currency != currency) {
          if (acc.currency == 'TRY' && currency == 'USD') {
            deductAmt = amount * rate;
          } else if (acc.currency == 'USD' && currency == 'TRY') {
            deductAmt = rate > 0 ? amount / rate : 0.0;
          }
        }
        final updatedAcc = acc.copyWith(balance: acc.balance - deductAmt);
        _financeAccounts[aIdx] = updatedAcc;
        await _saveFinanceAccountsToLocal();
        FirebaseFirestore.instance.collection('finance_accounts').doc(acc.id).set(updatedAcc.toMap()).catchError((_) {});

        final fTx = FinanceTransactionModel(
          id: 'FTX-PAY-${now.millisecondsSinceEpoch}',
          date: now,
          type: 'EXPENSE',
          subType: 'SUPPLIER_PAYMENT',
          accountId: acc.id,
          accountName: acc.name,
          amount: deductAmt,
          currency: acc.currency,
          customerId: cust.customerId,
          customerName: cust.name,
          documentNo: documentNo,
          exchangeRate: rate,
          description: 'Tedarikçi Ödemesi: ${cust.name} ($description)',
        );
        _financeTransactions.insert(0, fTx);
        await _saveFinanceTransactionsToLocal();
        FirebaseFirestore.instance.collection('finance_transactions').doc(fTx.id).set(fTx.toMap()).catchError((_) {});
      }
    } else if (paymentMethod == 'ENDORSE_CHEQUE' && endorseChequeId != null) {
      await endorseCheque(
        chequeId: endorseChequeId,
        endorsedToCustomerId: cust.customerId,
        endorsedToCustomerName: cust.name,
        endorsedDescription: description,
        currentUsdRate: rate,
      );
    } else if (paymentMethod == 'OWN_CHEQUE' && ownCheque != null) {
      await addCheque(ownCheque);
    }

    notifyListeners();
  }

  /// Üretim saha, sevkiyat irsaliye, finans muhasebe ve depo sayım zaiyat deneme verilerini kalıcı olarak temizler.
  /// DİKKAT: Cari kartlar, hammadde kartları ve reçeteler KESİNLİKLE KORUNUR, asla silinmez.
  Future<void> clearAllTrialProductionAndFinanceData() async {
    // 1. İş Emirleri
    for (final wo in _workOrders) {
      try {
        await FirebaseFirestore.instance.collection('work_orders').doc(wo.workOrderId).delete();
      } catch (_) {}
    }
    _workOrders.clear();
    await _saveWorkOrdersToLocal();

    // 2. Siparişler
    for (final o in _orders) {
      try {
        await FirebaseFirestore.instance.collection('orders').doc(o.orderId).delete();
      } catch (_) {}
    }
    _orders.clear();
    await _saveOrdersToLocal();

    // 3. Lotlar
    for (final l in _lots) {
      try {
        await FirebaseFirestore.instance.collection('lots').doc(l.lotNumber).delete();
      } catch (_) {}
    }
    _lots.clear();
    await _saveLotsToLocal();

    // 4. Sevkiyatlar / İrsaliyeler
    for (final s in _shipments) {
      try {
        await FirebaseFirestore.instance.collection('shipments').doc(s.shipmentId).delete();
      } catch (_) {}
    }
    _shipments.clear();
    await _saveShipmentsToLocal();

    // 5. Depo Sayımları
    for (final sc in _stockCounts) {
      try {
        await FirebaseFirestore.instance.collection('stock_counts').doc(sc.countId).delete();
      } catch (_) {}
    }
    _stockCounts.clear();
    await _saveStockCountsToLocal();

    // 6. Giderler
    for (final ex in _expenses) {
      try {
        await FirebaseFirestore.instance.collection('expenses').doc(ex.id).delete();
      } catch (_) {}
    }
    _expenses.clear();
    await _saveExpensesToLocal();

    // 7. Çekler
    for (final ch in _cheques) {
      try {
        await FirebaseFirestore.instance.collection('cheques').doc(ch.id).delete();
      } catch (_) {}
    }
    _cheques.clear();
    await _saveChequesToLocal();

    // 8. Finans Hareketleri
    for (final tx in _financeTransactions) {
      try {
        await FirebaseFirestore.instance.collection('finance_transactions').doc(tx.id).delete();
      } catch (_) {}
    }
    _financeTransactions.clear();
    await _saveFinanceTransactionsToLocal();

    // 9. Hesap Bakiyelerini Sıfırla (Temiz Kasa/Banka hesapları oluştur)
    for (final acc in _financeAccounts) {
      try {
        await FirebaseFirestore.instance.collection('finance_accounts').doc(acc.id).delete();
      } catch (_) {}
    }
    _financeAccounts.clear();
    _seedDefaultFinanceAccounts();
    await _saveFinanceAccountsToLocal();

    // 10. Hatları Boşa Çıkar (IDLE)
    for (int i = 0; i < _machines.length; i++) {
      final m = _machines[i];
      final idle = m.copyWith(status: 'IDLE', currentWorkOrderId: '');
      _machines[i] = idle;
      try {
        await FirebaseFirestore.instance.collection('machines').doc(m.id).set(idle.toMap());
      } catch (_) {}
    }
    await _saveMachinesToLocal();

    // 11. Carilerin Deneme Hareketlerini Sıfırla (Cari kartları KORUNUR, sadece bakiye sıfırlanır)
    for (int i = 0; i < _customers.length; i++) {
      final c = _customers[i];
      if (c.transactions.isNotEmpty) {
        final cleanCust = c.copyWith(transactions: []);
        _customers[i] = cleanCust;
        try {
          await FirebaseFirestore.instance.collection('customers').doc(c.customerId).set(cleanCust.toMap());
        } catch (_) {}
      }
    }
    await _saveCustomersToLocal();

    // Denetim Günlüğü
    addAuditLog(AuditLogModel(
      logId: 'LOG-${DateTime.now().millisecondsSinceEpoch}',
      userName: 'Sistem Yöneticisi',
      actionType: 'SYSTEM_TRIAL_DATA_PURGED',
      entityType: 'SYSTEM',
      entityId: 'ALL_TRIAL',
      timestamp: DateTime.now(),
      reason: 'Kullanıcı talebiyle üretim saha, sevkiyat, finans ve sayım deneme verileri sıfırlandı. Cari, hammadde ve reçeteler korundu.',
    ));

    notifyListeners();
  }
}
