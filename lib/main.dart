import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'core/constants/app_theme.dart';
import 'views/main_layout.dart';
import 'services/auth_service.dart';
import 'services/database_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    debugPrint('Firebase init warning: $e');
  }
  try {
    await AuthService.instance.initialize();
    await DatabaseService.instance.initialize();
  } catch (e) {
    debugPrint('Initialization warning: $e');
  }
  runApp(const EkmenErpApp());
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

class EkmenErpApp extends StatelessWidget {
  const EkmenErpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EKMEN ERP - PVC Granül Compound',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.industrialDark,
      scrollBehavior: const AppScrollBehavior(),
      home: const MainLayout(),
    );
  }
}
