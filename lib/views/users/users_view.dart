import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/dark_card.dart';
import '../../core/widgets/app_button.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';

class UsersView extends StatefulWidget {
  const UsersView({super.key});

  @override
  State<UsersView> createState() => _UsersViewState();
}

class _UsersViewState extends State<UsersView> {
  static const Map<String, String> _moduleLabels = {
    'dashboard': 'Dashboard & Genel Bakış',
    'customers': 'Cari Yönetimi (Müşteri & Tedarikçi)',
    'raw_materials': 'Hammadde & Stok Yönetimi',
    'recipes': 'Reçete Kataloğu & Formülasyon',
    'sales': 'Satış & Teklif Masası',
    'production': 'Üretim & Saha Ekstrüder',
    'shipment': 'Sevkiyat & İrsaliye',
    'finance': 'Finans & Muhasebe',
    'stock_counting': 'Depo Sayım & Zayiat',
    'users': 'Kullanıcılar & Yetkiler',
    'reports': 'Raporlar',
    'telegram': 'Telegram AI Bot',
  };

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;
    final isMobile = MediaQuery.of(context).size.width < 900;

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final users = auth.users;

        return Padding(
          padding: EdgeInsets.all(isMobile ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              if (isMobile) ...[
                const Text(
                  'KULLANICI VE YETKİ YÖNETİMİ',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                AppButton(
                  text: '+ Yeni Kullanıcı Oluştur',
                  icon: Icons.person_add,
                  variant: ButtonVariant.primary,
                  height: 38,
                  onPressed: () => _showAddUserDialog(context, auth),
                ),
              ] else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'KULLANICI VE YETKİ YÖNETİMİ',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Sistem Kullanıcıları, Şifreler ve Sayfa Erişim Yetkileri',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    AppButton(
                      text: '+ Yeni Kullanıcı Oluştur',
                      icon: Icons.person_add,
                      variant: ButtonVariant.primary,
                      onPressed: () => _showAddUserDialog(context, auth),
                    ),
                  ],
                ),
              const SizedBox(height: 20),

              // Users List Card
              Expanded(
                child: DarkCard(
                  padding: EdgeInsets.zero,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SingleChildScrollView(
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('KULLANICI')),
                          DataColumn(label: Text('KULLANICI ADI')),
                          DataColumn(label: Text('UNVAN / ROL')),
                          DataColumn(label: Text('ERİŞEBİLDİĞİ SAYFALAR')),
                          DataColumn(label: Text('İŞLEM')),
                        ],
                        rows: users.map((u) {
                          final isSuperAdmin = u.role == 'YÖNETİCİ' || u.allowedModules.contains('all');
                          return DataRow(
                            cells: [
                              DataCell(Row(
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundColor: isSuperAdmin ? AppColors.accentCyan : AppColors.primaryBlue,
                                    child: Text(
                                      u.fullName.isNotEmpty ? u.fullName[0].toUpperCase() : 'U',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(u.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                ],
                              )),
                              DataCell(Text(u.username, style: const TextStyle(color: AppColors.accentCyan))),
                              DataCell(Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: (isSuperAdmin ? AppColors.accentCyan : AppColors.primaryBlue).withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  u.role,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isSuperAdmin ? AppColors.accentCyan : AppColors.primaryBlue,
                                  ),
                                ),
                              )),
                              DataCell(Text(
                                isSuperAdmin ? 'Tüm Sayfalar (Tam Yetki)' : '${u.allowedModules.length} Sayfa İzinli',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              )),
                              DataCell(Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 18, color: AppColors.primaryBlue),
                                    tooltip: 'Yetkileri Düzenle',
                                    onPressed: () => _showEditUserDialog(context, auth, u),
                                  ),
                                  if (u.username != 'admin')
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerRed),
                                      tooltip: 'Kullanıcıyı Sil',
                                      onPressed: () => _confirmDeleteUser(context, auth, u),
                                    ),
                                ],
                              )),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAddUserDialog(BuildContext context, AuthService auth) {
    final formKey = GlobalKey<FormState>();
    final usernameCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    final fullNameCtrl = TextEditingController();
    String selectedRole = 'OPERATÖR';
    final selectedModules = <String>{'production', 'lots'};

    final isMobile = MediaQuery.of(context).size.width < 600;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 40, vertical: 24),
          title: const Row(
            children: [
              Icon(Icons.person_add, color: AppColors.primaryBlue),
              SizedBox(width: 8),
              Text('Yeni Kullanıcı Oluştur'),
            ],
          ),
          content: SizedBox(
            width: isMobile ? double.infinity : 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: fullNameCtrl,
                      decoration: const InputDecoration(labelText: 'Ad Soyad *'),
                      validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: usernameCtrl,
                            decoration: const InputDecoration(labelText: 'Kullanıcı Adı *'),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: passwordCtrl,
                            decoration: const InputDecoration(labelText: 'Şifre *'),
                            validator: (v) => v?.trim().isEmpty == true ? 'Zorunlu alan' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedRole,
                      decoration: const InputDecoration(labelText: 'Rol / Unvan'),
                      dropdownColor: AppColors.surfaceElevated,
                      items: const [
                        DropdownMenuItem(value: 'YÖNETİCİ', child: Text('Yönetici (Tam Yetkili)')),
                        DropdownMenuItem(value: 'SATIŞ', child: Text('Satış / Pazarlama')),
                        DropdownMenuItem(value: 'ÜRETİM', child: Text('Üretim / Saha Şefi')),
                        DropdownMenuItem(value: 'DEPO', child: Text('Depo / Sevkiyat Sorumlusu')),
                        DropdownMenuItem(value: 'OPERATÖR', child: Text('Operatör / Saha Personeli')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            selectedRole = val;
                            selectedModules.clear();
                            if (val == 'YÖNETİCİ') {
                              selectedModules.addAll(_moduleLabels.keys);
                            } else if (val == 'SATIŞ') {
                              selectedModules.addAll(['dashboard', 'customers', 'orders', 'recipes', 'reports']);
                            } else if (val == 'ÜRETİM') {
                              selectedModules.addAll(['dashboard', 'production', 'work_orders', 'raw_materials', 'stock_count']);
                            } else if (val == 'DEPO') {
                              selectedModules.addAll(['dashboard', 'raw_materials', 'lots', 'shipments', 'stock_count']);
                            } else if (val == 'OPERATÖR') {
                              selectedModules.addAll(['production', 'lots']);
                            }
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'SAYFA VE MODÜL ERİŞİM YETKİLERİ:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 8),
                    ..._moduleLabels.entries.map((entry) {
                      final isChecked = selectedRole == 'YÖNETİCİ' || selectedModules.contains(entry.key);
                      return CheckboxListTile(
                        dense: true,
                        value: isChecked,
                        enabled: selectedRole != 'YÖNETİCİ',
                        title: Text(entry.value, style: const TextStyle(fontSize: 12)),
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              selectedModules.add(entry.key);
                            } else {
                              selectedModules.remove(entry.key);
                            }
                          });
                        },
                      );
                    }),
                  ],
                ),
              ),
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
                if (formKey.currentState?.validate() == true) {
                  try {
                    final messenger = ScaffoldMessenger.of(context);
                    final newUser = UserModel(
                      id: 'USR-${DateTime.now().millisecondsSinceEpoch}',
                      username: usernameCtrl.text.trim(),
                      password: passwordCtrl.text.trim(),
                      fullName: fullNameCtrl.text.trim(),
                      role: selectedRole,
                      allowedModules: selectedRole == 'YÖNETİCİ' ? ['all'] : selectedModules.toList(),
                      createdAt: DateTime.now(),
                    );
                    Navigator.pop(ctx);
                    await auth.addUser(newUser);
                    messenger.showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.successGreen,
                        content: Text('Kullanıcı (${newUser.fullName}) başarıyla buluta ve sisteme kaydedildi!'),
                      ),
                    );
                  } catch (e) {
                    debugPrint('Kullanıcı kayıt hatası: $e');
                  }
                }
              },
              child: const Text('Kullanıcıyı Kaydet', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditUserDialog(BuildContext context, AuthService auth, UserModel user) {
    final formKey = GlobalKey<FormState>();
    final fullNameCtrl = TextEditingController(text: user.fullName);
    final passwordCtrl = TextEditingController(text: user.password);
    String selectedRole = user.role;
    final selectedModules = Set<String>.from(user.allowedModules);

    final isMobile = MediaQuery.of(context).size.width < 600;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          insetPadding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 40, vertical: 24),
          title: Text('${user.username} Kullanıcısını Düzenle'),
          content: SizedBox(
            width: isMobile ? double.infinity : 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: fullNameCtrl,
                      decoration: const InputDecoration(labelText: 'Ad Soyad'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: passwordCtrl,
                      decoration: const InputDecoration(labelText: 'Şifre'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedRole,
                      decoration: const InputDecoration(labelText: 'Rol'),
                      dropdownColor: AppColors.surfaceElevated,
                      items: const [
                        DropdownMenuItem(value: 'YÖNETİCİ', child: Text('Yönetici (Tam Yetkili)')),
                        DropdownMenuItem(value: 'SATIŞ', child: Text('Satış / Pazarlama')),
                        DropdownMenuItem(value: 'ÜRETİM', child: Text('Üretim / Saha Şefi')),
                        DropdownMenuItem(value: 'DEPO', child: Text('Depo / Sevkiyat Sorumlusu')),
                        DropdownMenuItem(value: 'OPERATÖR', child: Text('Operatör / Saha Personeli')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() {
                            selectedRole = val;
                            if (val == 'YÖNETİCİ') selectedModules.add('all');
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    ..._moduleLabels.entries.map((entry) {
                      final isChecked = selectedRole == 'YÖNETİCİ' || selectedModules.contains('all') || selectedModules.contains(entry.key);
                      return CheckboxListTile(
                        dense: true,
                        value: isChecked,
                        enabled: selectedRole != 'YÖNETİCİ',
                        title: Text(entry.value, style: const TextStyle(fontSize: 12)),
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              selectedModules.add(entry.key);
                            } else {
                              selectedModules.remove(entry.key);
                            }
                          });
                        },
                      );
                    }),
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
                try {
                  final messenger = ScaffoldMessenger.of(context);
                  final updated = user.copyWith(
                    fullName: fullNameCtrl.text.trim(),
                    password: passwordCtrl.text.trim(),
                    role: selectedRole,
                    allowedModules: selectedRole == 'YÖNETİCİ' ? ['all'] : selectedModules.toList(),
                  );
                  Navigator.pop(ctx);
                  await auth.updateUser(updated);
                  messenger.showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.successGreen,
                      content: Text('${updated.fullName} başarıyla güncellendi!'),
                    ),
                  );
                } catch (e) {
                  debugPrint('Kullanıcı güncelleme hatası: $e');
                }
              },
              child: const Text('Güncelle', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteUser(BuildContext context, AuthService auth, UserModel user) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Kullanıcıyı Sil'),
        content: Text('${user.fullName} (${user.username}) kullanıcısını silmek istediğinize emin misiniz?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.pop(ctx);
              await auth.deleteUser(user.id);
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.dangerRed,
                  content: Text('${user.fullName} kullanıcısı silindi.'),
                ),
              );
            },
            child: const Text('Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
