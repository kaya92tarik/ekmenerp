import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../services/database_service.dart';
import '../../services/telegram_bot_service.dart';

class TelegramView extends StatefulWidget {
  const TelegramView({super.key});

  @override
  State<TelegramView> createState() => _TelegramViewState();
}

class _TelegramViewState extends State<TelegramView> with SingleTickerProviderStateMixin {
  final TelegramBotService _botService = TelegramBotService();
  final TextEditingController _msgController = TextEditingController();
  late TextEditingController _tokenController;
  late TextEditingController _chatIdController;
  final TextEditingController _newAllowedChatIdCtrl = TextEditingController();

  late TabController _tabController;
  bool _notifyProduction = true;
  bool _notifyShipment = true;
  bool _isSendingTest = false;

  final List<Map<String, dynamic>> _messages = [
    {
      'isBot': true,
      'text': '🤖 EKMEN ERP Telegram Asistanına Hoş Geldiniz!\nFabrika durumu, sipariş tonajları ve finansman nakit ihtiyaçlarını doğrudan buradan sorabilirsiniz.',
      'time': '12:00',
    }
  ];

  String _currentChatId = 'TARIK_PATRON_77'; // Yetkili patron hesabı

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final db = DatabaseService.instance;
    _tokenController = TextEditingController(text: db.telegramBotToken);
    _chatIdController = TextEditingController(text: db.telegramChatId);
    _notifyProduction = db.telegramNotifyProductionComplete;
    _notifyShipment = db.telegramNotifyShipment;

    db.addListener(_onDbChanged);
  }

  void _onDbChanged() {
    if (!mounted) return;
    final db = DatabaseService.instance;
    if (_tokenController.text.isEmpty && db.telegramBotToken.isNotEmpty) {
      _tokenController.text = db.telegramBotToken;
    }
    if (_chatIdController.text.isEmpty && db.telegramChatId.isNotEmpty) {
      _chatIdController.text = db.telegramChatId;
    }
    setState(() {});
  }

  @override
  void dispose() {
    DatabaseService.instance.removeListener(_onDbChanged);
    _tabController.dispose();
    _msgController.dispose();
    _tokenController.dispose();
    _chatIdController.dispose();
    _newAllowedChatIdCtrl.dispose();
    super.dispose();
  }

  void _sendQuery(String text) {
    if (text.trim().isEmpty) return;

    setState(() {
      _messages.add({
        'isBot': false,
        'text': text,
        'time': 'Şimdi',
      });
    });

    _msgController.clear();

    final response = _botService.processQuery(
      chatId: _currentChatId,
      queryText: text,
    );

    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _messages.add({
            'isBot': true,
            'text': response.message,
            'time': 'Şimdi',
          });
        });
      }
    });
  }

  Future<void> _sendLiveTestMessage(DatabaseService db) async {
    final token = _tokenController.text.trim();
    final chatId = _chatIdController.text.trim();

    if (token.isEmpty || chatId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen önce Telegram Bot Token ve Chat ID alanlarını doldurunuz!')),
      );
      return;
    }

    setState(() => _isSendingTest = true);

    final success = await db.sendTelegramMessage(
      '🔔 *EKMEN ERP - Canlı Test Bildirimi*\n\n'
      'Telegram entegrasyonu başarıyla kuruldu ve çalışıyor!\n'
      '• Sistem: EKMEN ERP Cloud\n'
      '• Zaman: ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}\n'
      '• Bildirimler: Üretim Tamamlandı & Sevkiyat Çıktı olayları aktif.',
    );

    if (mounted) {
      setState(() => _isSendingTest = false);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.successGreen,
            content: Text('✅ Telegram test mesajı başarıyla Telegram grubunuza/hesabınıza iletildi!'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.dangerRed,
            content: Text('⚠️ Telegram mesajı gönderilemedi! Lütfen Bot Token ve Chat ID değerlerinizi kontrol edin.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;
    final isMobile = MediaQuery.of(context).size.width < 900;

    return Padding(
      padding: EdgeInsets.all(isMobile ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header & Sekmeler
          if (isMobile) ...[
            const Text(
              'TELEGRAM BOTU & CANLI BİLDİRİM',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicatorColor: AppColors.primaryBlue,
              labelColor: AppColors.primaryBlue,
              unselectedLabelColor: AppColors.textSecondary,
              tabs: const [
                Tab(
                  child: Row(
                    children: [
                      Icon(Icons.settings_cell, size: 16),
                      SizedBox(width: 6),
                      Text('Bot Ayarları'),
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    children: [
                      Icon(Icons.chat_bubble_outline, size: 16),
                      SizedBox(width: 6),
                      Text('Asistan Simülatörü'),
                    ],
                  ),
                ),
              ],
            ),
          ] else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TELEGRAM BOTU & CANLI BİLDİRİM MERKEZİ',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Canlı Bildirim Olayları, Bot Ayarları ve Yapay Zekalı Patron Yönetim Asistanı',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
                TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  indicatorColor: AppColors.primaryBlue,
                  labelColor: AppColors.primaryBlue,
                  unselectedLabelColor: AppColors.textSecondary,
                  tabs: const [
                    Tab(
                      child: Row(
                        children: [
                          Icon(Icons.settings_cell, size: 16),
                          SizedBox(width: 6),
                          Text('Bot Ayarları & Canlı Bildirimler'),
                        ],
                      ),
                    ),
                    Tab(
                      child: Row(
                        children: [
                          Icon(Icons.chat_bubble_outline, size: 16),
                          SizedBox(width: 6),
                          Text('Yönetim Asistanı Simülatörü'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          const Divider(height: 20),

          // Tab Bar Görünümleri
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // 1. SEKME: Canlı Bot Ayarları, Bildirimler ve İşlevsellik Rehberi
                _buildBotSettingsTab(db),

                // 2. SEKME: Chat Simülatörü
                _buildBotChatSimulatorTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 1. Bot Ayarları & Bildirim Olayları Sekmesi
  Widget _buildBotSettingsTab(DatabaseService db) {
    final isMobile = MediaQuery.of(context).size.width < 900;

    final settingsCard = DarkCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
                      const Row(
                        children: [
                          Icon(Icons.vpn_key_outlined, color: AppColors.accentCyan),
                          SizedBox(width: 8),
                          Text('TELEGRAM BOT API BAĞLANTISI',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.accentCyan)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _tokenController,
                        decoration: const InputDecoration(
                          labelText: 'Telegram Bot Token (BotFather\'dan alınan)',
                          hintText: 'örn: 7123456789:AAHk...',
                          prefixIcon: Icon(Icons.token_outlined, size: 18),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _chatIdController,
                        decoration: const InputDecoration(
                          labelText: 'Telegram Chat ID / Grup ID',
                          hintText: 'örn: -100123456789 (Grup) veya 12345678 (Kullanıcı)',
                          prefixIcon: Icon(Icons.forum_outlined, size: 18),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // CANLI İKİ YÖNLÜ DİNLİYİCİ VE YANIT MOTORU
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: db.telegramIsPolling
                              ? AppColors.successGreen.withOpacity(0.12)
                              : AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: db.telegramIsPolling
                                ? AppColors.successGreen
                                : AppColors.border,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              db.telegramIsPolling ? Icons.radio_button_checked : Icons.radio_button_off,
                              color: db.telegramIsPolling ? AppColors.successGreen : AppColors.textMuted,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    db.telegramIsPolling
                                        ? '🟢 CANLI BOT DİNLEYİCİSİ AKTİF'
                                        : '⚪ CANLI BOT DİNLEYİCİSİ DURDURULDU',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: db.telegramIsPolling ? AppColors.successGreen : AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    db.telegramIsPolling
                                        ? 'Yetkili yöneticiler Telegram üzerinden soru sorduğunda anında canlı yanıt verilmektedir.'
                                        : 'Botun sorulara cevap verebilmesi için dinleyiciyi başlatınız.',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            AppButton(
                              text: db.telegramIsPolling ? 'Durdur' : 'Dinleyiciyi Başlat',
                              icon: db.telegramIsPolling ? Icons.stop : Icons.play_arrow,
                              variant: db.telegramIsPolling ? ButtonVariant.danger : ButtonVariant.success,
                              height: 36,
                              fontSize: 12,
                              onPressed: () {
                                if (db.telegramIsPolling) {
                                  db.stopTelegramListener();
                                } else {
                                  if (_tokenController.text.trim().isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Lütfen önce Bot Token giriniz!')),
                                    );
                                    return;
                                  }
                                  db.saveTelegramSettings(
                                    botToken: _tokenController.text.trim(),
                                    chatId: _chatIdController.text.trim(),
                                    notifyCriticalStock: true,
                                    notifyProductionComplete: _notifyProduction,
                                    notifyShipment: _notifyShipment,
                                    notifyStockCountDiff: true,
                                  );
                                  db.startTelegramListener();
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 12),

                      // GÜVENLİK VE YETKİLİ TELEGRAM KULLANICILARI (WHITELIST)
                      const Row(
                        children: [
                          Icon(Icons.shield_outlined, color: AppColors.accentCyan, size: 18),
                          SizedBox(width: 8),
                          Text('GÜVENLİK & YETKİLİ TELEGRAM KULLANICILARI',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentCyan)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'DİKKAT: Yalnızca bu listede tanımlı Chat ID sahipleri bot ile konuşabilir. Listede olmayan herhangi biri bota yazdığında sistem verileri gizler ve erişimi engeller.',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 10),

                      // Ana Yönetici Chat ID Kartı
                      if (_chatIdController.text.trim().isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.primaryBlue.withOpacity(0.4)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.star, color: AppColors.warningOrange, size: 16),
                              const SizedBox(width: 8),
                              Text('Ana Yönetici / Patron: ${_chatIdController.text.trim()}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryBlue.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text('Ana Yetkili', style: TextStyle(fontSize: 10, color: AppColors.accentCyan)),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Ek Yetkili Kullanıcılar
                      ...db.telegramAllowedChatIds.map((cid) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.person_outline, size: 16, color: AppColors.textSecondary),
                              const SizedBox(width: 8),
                              Text('Yetkili Chat ID: $cid', style: const TextStyle(fontSize: 12)),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.dangerRed),
                                tooltip: 'Yetkiyi Kaldır',
                                onPressed: () => db.removeAllowedChatId(cid),
                              ),
                            ],
                          ),
                        );
                      }),

                      const SizedBox(height: 6),
                      // Yeni Chat ID Ekleme Alanı
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _newAllowedChatIdCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Ek yetkili Telegram Chat ID yazın...',
                                isDense: true,
                                prefixIcon: Icon(Icons.add_moderator_outlined, size: 16),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppButton(
                            text: '+ Yetkili Ekle',
                            variant: ButtonVariant.secondary,
                            height: 36,
                            fontSize: 11,
                            onPressed: () {
                              final text = _newAllowedChatIdCtrl.text.trim();
                              if (text.isNotEmpty) {
                                db.addAllowedChatId(text);
                                _newAllowedChatIdCtrl.clear();
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 10),

                      const Text('OTOMATİK BİLDİRİM TETİKLEYİCİLERİ',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textPrimary)),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Üretim Tamamlandığında Telegram\'a Bildir', style: TextStyle(fontSize: 13)),
                        subtitle: const Text('Saha operatörü iş emrini tamamlayıp arşive aldığında tonaj ve lot detayı gruba iletilir.',
                            style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                        value: _notifyProduction,
                        onChanged: (val) => setState(() => _notifyProduction = val),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Sevkiyat Çıktığında Telegram\'a Bildir', style: TextStyle(fontSize: 13)),
                        subtitle: const Text('Araç yüklenip sevk irsaliyesi kesildiğinde araç, şoför ve sevk tonajı anında bildirilir.',
                            style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                        value: _notifyShipment,
                        onChanged: (val) => setState(() => _notifyShipment = val),
                      ),
                      const SizedBox(height: 16),

                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              text: 'Ayarları Kaydet',
                              icon: Icons.save_outlined,
                              variant: ButtonVariant.primary,
                              height: 40,
                              onPressed: () {
                                db.saveTelegramSettings(
                                  botToken: _tokenController.text.trim(),
                                  chatId: _chatIdController.text.trim(),
                                  notifyCriticalStock: true,
                                  notifyProductionComplete: _notifyProduction,
                                  notifyShipment: _notifyShipment,
                                  notifyStockCountDiff: true,
                                  allowedChatIds: db.telegramAllowedChatIds,
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Telegram bot ayarları başarıyla kaydedildi!')),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AppButton(
                              text: _isSendingTest ? 'Gönderiliyor...' : 'Canlı Test Mesajı Gönder',
                              icon: Icons.send,
                              variant: ButtonVariant.secondary,
                              height: 40,
                              onPressed: _isSendingTest ? null : () => _sendLiveTestMessage(db),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );

    final featuresCard = DarkCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lightbulb_outline, color: AppColors.warningOrange),
              SizedBox(width: 8),
              Text('TELEGRAM BOTU İŞLEVLERİ',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.warningOrange)),
            ],
          ),
          const SizedBox(height: 14),
          _buildFeatureTile(
            icon: Icons.notifications_active_outlined,
            title: '1. Canlı Üretim & Sevkiyat Alarmları',
            description:
                'Fabrikada ekstrüder üretimi bittiğinde veya kamyon yüklendiğinde patronun cep telefonuna anlık Telegram mesajı gider.',
          ),
          const SizedBox(height: 12),
          _buildFeatureTile(
            icon: Icons.warning_amber_rounded,
            title: '2. Kritik Hammadde Stoğu Uyarıları',
            description:
                'PVC K-67, DOTP veya Kalsit stoğu belirlenen kritik sınırın altına düştüğünde satın alma grubuna otomatik bildirim düşer.',
          ),
          const SizedBox(height: 12),
          _buildFeatureTile(
            icon: Icons.smart_toy_outlined,
            title: '3. Doğal Dille Patron Asistanı',
            description:
                'Patron Telegram\'dan "Delta Hortum siparişi bitti mi?" veya "Gelecek hafta nakit ihtiyacı ne kadar?" diye sorduğunda bot ERP\'den anında cevaplar.',
          ),
          const SizedBox(height: 12),
          _buildFeatureTile(
            icon: Icons.security,
            title: '4. Yetkili Chat ID Doğrulaması',
            description:
                'Yetkisiz kişilerin veya yabancı Telegram hesaplarının şirket finansal ve stok verilerine erişmesi engellenir.',
          ),
        ],
      ),
    );

    return SingleChildScrollView(
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                settingsCard,
                const SizedBox(height: 16),
                featuresCard,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: settingsCard),
                const SizedBox(width: 20),
                Expanded(flex: 2, child: featuresCard),
              ],
            ),
    );
  }

  Widget _buildFeatureTile({required IconData icon, required String title, required String description}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF131D2E),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.accentCyan),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text(description, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 2. Chat Simülatörü Sekmesi
  Widget _buildBotChatSimulatorTab() {
    final isMobile = MediaQuery.of(context).size.width < 900;
    return Column(
      children: [
        // Chat ID Seçici & Hızlı Sorular
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF131D2E),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.primaryBlue.withOpacity(0.5)),
          ),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.flash_on, color: AppColors.accentCyan, size: 18),
                            SizedBox(width: 6),
                            Text('Hızlı Sorular', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ],
                        ),
                        DropdownButton<String>(
                          value: _currentChatId,
                          dropdownColor: AppColors.surfaceElevated,
                          underline: const SizedBox(),
                          items: const [
                            DropdownMenuItem(value: 'TARIK_PATRON_77', child: Text('Yetkili Kullanıcı', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: 'YABANCI_USER_99', child: Text('Yetkisiz Kişi', style: TextStyle(fontSize: 11))),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _currentChatId = val);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildQuickQueryBtn('1'),
                        _buildQuickQueryBtn('2'),
                        _buildQuickQueryBtn('3'),
                        _buildQuickQueryBtn('4'),
                        _buildQuickQueryBtn('5'),
                        _buildQuickQueryBtn('6'),
                        _buildQuickQueryBtn('F1 1.85'),
                        _buildQuickQueryBtn('K-67 maliyeti nedir?'),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    const Icon(Icons.flash_on, color: AppColors.accentCyan, size: 20),
                    const SizedBox(width: 8),
                    const Text('Hızlı Soru Kalıpları: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                    const SizedBox(width: 8),
                    _buildQuickQueryBtn('1 (Stok)'),
                    const SizedBox(width: 6),
                    _buildQuickQueryBtn('2 (Üretim)'),
                    const SizedBox(width: 6),
                    _buildQuickQueryBtn('3 (Sipariş/Sevk)'),
                    const SizedBox(width: 6),
                    _buildQuickQueryBtn('4 (Maliyet)'),
                    const SizedBox(width: 6),
                    _buildQuickQueryBtn('5 (Cari)'),
                    const SizedBox(width: 6),
                    _buildQuickQueryBtn('6 (Fiyatlar)'),
                    const SizedBox(width: 6),
                    _buildQuickQueryBtn('F1 1.85'),
                    const Spacer(),
                    Row(
                      children: [
                        const Text('Simüle Chat ID: ', style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                        const SizedBox(width: 6),
                        DropdownButton<String>(
                          value: _currentChatId,
                          dropdownColor: AppColors.surfaceElevated,
                          underline: const SizedBox(),
                          items: const [
                            DropdownMenuItem(value: 'TARIK_PATRON_77', child: Text('Tarık Bey (Patron - Yetkili)', style: TextStyle(fontSize: 11))),
                            DropdownMenuItem(value: 'YABANCI_USER_99', child: Text('Yabancı Kişi (Yetkisiz)', style: TextStyle(fontSize: 11))),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _currentChatId = val);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 14),

        // Chat Penceresi
        Expanded(
          child: DarkCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: _messages.length,
                    itemBuilder: (ctx, i) {
                      final msg = _messages[i];
                      final isBot = msg['isBot'] as bool;
                      final text = msg['text'] as String;

                      return Align(
                        alignment: isBot ? Alignment.centerLeft : Alignment.centerRight,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          padding: const EdgeInsets.all(12),
                          constraints: const BoxConstraints(maxWidth: 600),
                          decoration: BoxDecoration(
                            color: isBot ? const Color(0xFF243247) : AppColors.primaryBlue,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isBot ? AppColors.border : Colors.transparent,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(isBot ? Icons.smart_toy : Icons.person, size: 14, color: AppColors.accentCyan),
                                  const SizedBox(width: 6),
                                  Text(
                                    isBot ? 'EKMEN Bot' : 'Tarık Bey',
                                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.accentCyan),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                text,
                                style: const TextStyle(fontSize: 13, height: 1.4, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const Divider(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgController,
                        decoration: const InputDecoration(
                          hintText: 'Bota doğal dille bir soru yazın (örn: "Delta Hortum siparişi ne durumda?")...',
                        ),
                        onSubmitted: _sendQuery,
                      ),
                    ),
                    const SizedBox(width: 12),
                    AppButton(
                      text: 'Gönder',
                      icon: Icons.send,
                      variant: ButtonVariant.primary,
                      onPressed: () => _sendQuery(_msgController.text),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickQueryBtn(String query) {
    return InkWell(
      onTap: () => _sendQuery(query),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF243247),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(query, style: const TextStyle(fontSize: 11, color: AppColors.accentCyan)),
      ),
    );
  }
}
