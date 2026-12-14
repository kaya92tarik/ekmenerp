import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import 'dashboard/dashboard_view.dart';
import 'customers/customers_view.dart';
import 'raw_materials/raw_materials_view.dart';
import 'recipes/recipes_view.dart';
import 'sales/sales_view.dart';
import 'production/production_view.dart';
import 'shipment/shipment_view.dart';
import 'stock_counting/stock_counting_view.dart';
import 'users/users_view.dart';
import 'reports/reports_view.dart';
import 'finance/finance_view.dart';
import 'finance/maturity_calculator_view.dart';
import 'telegram/telegram_view.dart';
import 'auth/login_view.dart';
import '../services/auth_service.dart';
import '../core/widgets/dark_card.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 0;

  final List<Map<String, dynamic>> _allNavItems = [
    {
      'key': 'dashboard',
      'title': 'Dashboard',
      'icon': Icons.dashboard_outlined,
      'selectedIcon': Icons.dashboard,
      'viewIndex': 0,
    },
    {
      'key': 'customers',
      'title': 'Cari Yönetimi',
      'icon': Icons.business_outlined,
      'selectedIcon': Icons.business,
      'viewIndex': 1,
    },
    {
      'key': 'raw_materials',
      'title': 'Hammadde & Stok',
      'icon': Icons.inventory_2_outlined,
      'selectedIcon': Icons.inventory_2,
      'viewIndex': 2,
    },
    {
      'key': 'recipes',
      'title': 'Reçete Kataloğu',
      'icon': Icons.science_outlined,
      'selectedIcon': Icons.science,
      'viewIndex': 3,
    },
    {
      'key': 'sales',
      'title': 'Satış & Teklif',
      'icon': Icons.point_of_sale_outlined,
      'selectedIcon': Icons.point_of_sale,
      'viewIndex': 4,
    },
    {
      'key': 'production',
      'title': 'Üretim & Saha',
      'icon': Icons.precision_manufacturing_outlined,
      'selectedIcon': Icons.precision_manufacturing,
      'viewIndex': 5,
    },
    {
      'key': 'shipment',
      'title': 'Sevkiyat & İrsaliye',
      'icon': Icons.local_shipping_outlined,
      'selectedIcon': Icons.local_shipping,
      'viewIndex': 6,
    },
    {
      'key': 'finance',
      'title': 'Finans & Muhasebe',
      'icon': Icons.account_balance_wallet_outlined,
      'selectedIcon': Icons.account_balance_wallet,
      'viewIndex': 7,
    },
    {
      'key': 'maturity_calculator',
      'title': 'Vade & Çek Sihirbazı',
      'icon': Icons.calculate_outlined,
      'selectedIcon': Icons.calculate,
      'viewIndex': 12,
    },
    {
      'key': 'stock_counting',
      'title': 'Depo Sayım & Zayiat',
      'icon': Icons.fact_check_outlined,
      'selectedIcon': Icons.fact_check,
      'viewIndex': 8,
    },
    {
      'key': 'users',
      'title': 'Kullanıcılar & Yetkiler',
      'icon': Icons.manage_accounts_outlined,
      'selectedIcon': Icons.manage_accounts,
      'viewIndex': 9,
    },
    {
      'key': 'reports',
      'title': 'Raporlar',
      'icon': Icons.analytics_outlined,
      'selectedIcon': Icons.analytics,
      'viewIndex': 10,
    },
    {
      'key': 'telegram',
      'title': 'Telegram AI Bot',
      'icon': Icons.smart_toy_outlined,
      'selectedIcon': Icons.smart_toy,
      'viewIndex': 11,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        if (!auth.isLoggedIn) {
          return LoginView(
            onLoginSuccess: () {
              setState(() => _currentIndex = 0);
            },
          );
        }

        final currentUser = auth.currentUser!;
        // Kullanıcının izinli olduğu menü öğeleri
        final permittedNavItems = _allNavItems.where((item) {
          final key = item['key'] as String;
          return currentUser.hasAccess(key);
        }).toList();

        final isMobile = MediaQuery.of(context).size.width < 900;
        final currentItem = _allNavItems.firstWhere(
          (item) => (item['viewIndex'] as int) == _currentIndex,
          orElse: () => _allNavItems.first,
        );

        if (isMobile) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              backgroundColor: AppColors.surface,
              elevation: 0,
              iconTheme: const IconThemeData(color: AppColors.accentCyan),
              title: Row(
                children: [
                  Image.asset(
                    'assets/images/icon_white.png',
                    width: 26,
                    height: 26,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(Icons.layers, color: AppColors.primaryBlue, size: 22),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      currentItem['title'] as String,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(height: 1, color: AppColors.border),
              ),
            ),
            drawer: Drawer(
              backgroundColor: AppColors.surface,
              child: SafeArea(
                child: _buildSidebar(currentUser, permittedNavItems, isDrawer: true),
              ),
            ),
            body: SafeArea(
              top: false,
              child: _buildCurrentView(),
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          body: Row(
            children: [
              // Sol Industrial Sidebar
              _buildSidebar(currentUser, permittedNavItems, isDrawer: false),

              // Sağ Ana İçerik
              Expanded(
                child: _buildCurrentView(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSidebar(dynamic currentUser, List<Map<String, dynamic>> navItems, {bool isDrawer = false}) {
    return Container(
      width: isDrawer ? double.infinity : 250,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: isDrawer ? null : const Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        children: [
          // Logo & Firma Başlığı
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Image.asset(
                  'assets/images/icon_white.png',
                  width: 32,
                  height: 32,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(Icons.layers, color: AppColors.primaryBlue, size: 28),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'EKMEN ERP',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          letterSpacing: 1.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const Text(
                        'PVC Granül Compound',
                        style: TextStyle(fontSize: 10, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.successGreen,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Text(
                            'Canlı Bulut Veritabanı',
                            style: TextStyle(
                              fontSize: 9,
                              color: AppColors.successGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Menü Öğeleri
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 12),
              itemCount: navItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 2),
              itemBuilder: (ctx, i) {
                final item = navItems[i];
                final targetIndex = item['viewIndex'] as int;
                final isSelected = _currentIndex == targetIndex;

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: InkWell(
                    onTap: () {
                      setState(() => _currentIndex = targetIndex);
                      if (isDrawer) {
                        Navigator.of(context).pop();
                      }
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primaryBlue.withOpacity(0.16) : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                        border: isSelected ? Border.all(color: AppColors.primaryBlue.withOpacity(0.4)) : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? (item['selectedIcon'] as IconData) : (item['icon'] as IconData),
                            size: 18,
                            color: isSelected ? AppColors.accentCyan : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item['title'] as String,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Alt Bilgi & Kullanıcı Profili & Çıkış Yap
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.primaryBlue,
                  child: Text(
                    currentUser.fullName.isNotEmpty ? currentUser.fullName[0].toUpperCase() : 'U',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentUser.fullName,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        currentUser.role,
                        style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.logout, size: 18, color: AppColors.dangerRed),
                  tooltip: 'Oturumu Kapat',
                  onPressed: () async {
                    await AuthService.instance.logout();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _navigateTo(int targetIndex) {
    final currentUser = AuthService.instance.currentUser;
    if (currentUser == null) return;

    final targetItem = _allNavItems.firstWhere(
      (item) => (item['viewIndex'] as int) == targetIndex,
      orElse: () => _allNavItems.first,
    );

    final targetKey = targetItem['key'] as String;
    if (currentUser.hasAccess(targetKey)) {
      setState(() => _currentIndex = targetIndex);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erişim Engellendi: "${targetItem['title']}" modülüne erişim yetkiniz bulunmamaktadır.',
          ),
          backgroundColor: AppColors.dangerRed,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Widget _buildCurrentView() {
    final currentUser = AuthService.instance.currentUser;
    if (currentUser != null) {
      final currentItem = _allNavItems.firstWhere(
        (item) => (item['viewIndex'] as int) == _currentIndex,
        orElse: () => _allNavItems.first,
      );
      final key = currentItem['key'] as String;
      if (!currentUser.hasAccess(key)) {
        return Center(
          child: DarkCard(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 48, color: AppColors.dangerRed),
                const SizedBox(height: 16),
                Text(
                  '${currentItem['title']} Sayfasına Erişim Yetkiniz Yok',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  'Mevcut rolünüz (${currentUser.role}) bu modüle erişmek için yetkilendirilmemiştir.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryBlue),
                  icon: const Icon(Icons.dashboard, size: 16),
                  label: const Text('Ana Ekrana Dön'),
                  onPressed: () => setState(() => _currentIndex = 0),
                ),
              ],
            ),
          ),
        );
      }
    }

    switch (_currentIndex) {
      case 0:
        return DashboardView(onNavigate: _navigateTo);
      case 1:
        return CustomersView(onNavigate: _navigateTo);
      case 2:
        return const RawMaterialsView();
      case 3:
        return const RecipesView();
      case 4:
        return SalesView(onNavigate: _navigateTo);
      case 5:
        return const ProductionView();
      case 6:
        return const ShipmentView();
      case 7:
        return FinanceView(onNavigate: _navigateTo);
      case 8:
        return const StockCountingView();
      case 9:
        return const UsersView();
      case 10:
        return const ReportsView();
      case 11:
        return const TelegramView();
      case 12:
        return const MaturityCalculatorView();
      default:
        return DashboardView(onNavigate: _navigateTo);
    }
  }
}
