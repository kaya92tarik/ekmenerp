import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';

class AuthService extends ChangeNotifier {
  static final AuthService instance = AuthService._internal();
  AuthService._internal();

  UserModel? _currentUser;
  bool _isInitialized = false;

  final List<UserModel> _users = [
    UserModel(
      id: 'USR-001',
      username: 'admin',
      password: '123',
      fullName: 'Sistem Yöneticisi',
      role: 'YÖNETİCİ',
      allowedModules: const ['all'],
      createdAt: DateTime.now(),
    ),
  ];

  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isInitialized => _isInitialized;
  List<UserModel> get users => List.unmodifiable(_users);

  static const String _prefUserKey = 'ekmen_erp_saved_user';
  static const String _prefRememberKey = 'ekmen_erp_remember_me';
  static const String _prefUsersListKey = 'ekmen_erp_all_users';

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Yerel hafızadan anında yükle (hızlı açılış)
      final storedUsersJson = prefs.getString(_prefUsersListKey);
      if (storedUsersJson != null && storedUsersJson.isNotEmpty) {
        try {
          final list = jsonDecode(storedUsersJson) as List<dynamic>;
          if (list.isNotEmpty) {
            _users.clear();
            for (final item in list) {
              _users.add(UserModel.fromMap(item as Map<String, dynamic>));
            }
          }
        } catch (e) {
          debugPrint('Kayıtlı kullanıcılar yüklenemedi: $e');
        }
      }

      _ensureAdminExists();

      // "Oturumu Açık Tut" kontrolü
      final rememberMe = prefs.getBool(_prefRememberKey) ?? false;
      if (rememberMe) {
        final savedUserJson = prefs.getString(_prefUserKey);
        if (savedUserJson != null) {
          try {
            final map = jsonDecode(savedUserJson) as Map<String, dynamic>;
            _currentUser = UserModel.fromMap(map);
          } catch (e) {
            debugPrint('Oturum geri yüklenemedi: $e');
          }
        }
      }

      // 2. Canlı Firestore Gerçek Zamanlı Dinleyicisi
      _initFirestoreUsersListener();
    } catch (e) {
      debugPrint('AuthService initialize hatası: $e');
    } finally {
      _ensureAdminExists();
      _isInitialized = true;
      notifyListeners();
    }
  }

  void _ensureAdminExists() {
    if (!_users.any((u) => u.username.toLowerCase() == 'admin')) {
      _users.insert(0, UserModel(
        id: 'USR-001',
        username: 'admin',
        password: '123',
        fullName: 'Sistem Yöneticisi',
        role: 'YÖNETİCİ',
        allowedModules: const ['all'],
        createdAt: DateTime.now(),
      ));
    }
  }

  void _initFirestoreUsersListener() {
    try {
      FirebaseFirestore.instance.collection('users').snapshots().listen((snapshot) async {
        if (snapshot.docs.isNotEmpty) {
          _users.clear();
          for (final doc in snapshot.docs) {
            try {
              _users.add(UserModel.fromMap(doc.data()));
            } catch (e) {
              debugPrint('Kullanıcı parse hatası (${doc.id}): $e');
            }
          }
          _ensureAdminExists();
          await _saveUsersListToLocal();
          notifyListeners();
        } else {
          // Firestore users koleksiyonu henüz boş ise varsayılan admin kullanıcısını oluştur
          _ensureAdminInFirestore();
        }
      }, onError: (e) {
        debugPrint('Firestore users dinleyici hatası: $e');
      });
    } catch (e) {
      debugPrint('Firestore users listener init hatası: $e');
    }
  }

  Future<void> _ensureAdminInFirestore() async {
    try {
      _ensureAdminExists();
      final admin = _users.firstWhere((u) => u.username.toLowerCase() == 'admin');
      await FirebaseFirestore.instance.collection('users').doc(admin.id).set(admin.toMap());
    } catch (e) {
      debugPrint('_ensureAdminInFirestore hatası: $e');
    }
  }

  Future<bool> login({
    required String username,
    required String password,
    required bool rememberMe,
  }) async {
    final cleanUsername = username.trim().toLowerCase();
    final cleanPassword = password.trim();

    UserModel? matchedUser;
    for (final u in _users) {
      if (u.username.trim().toLowerCase() == cleanUsername && u.password.trim() == cleanPassword) {
        matchedUser = u;
        break;
      }
    }

    // Ana Master Giriş Garantisi
    if (matchedUser == null && cleanUsername == 'admin' && cleanPassword == '123') {
      matchedUser = UserModel(
        id: 'USR-001',
        username: 'admin',
        password: '123',
        fullName: 'Sistem Yöneticisi',
        role: 'YÖNETİCİ',
        allowedModules: const ['all'],
        createdAt: DateTime.now(),
      );
      _users.add(matchedUser);
      _ensureAdminInFirestore();
    }

    if (matchedUser == null) {
      return false;
    }

    _currentUser = matchedUser;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefRememberKey, rememberMe);

      if (rememberMe) {
        await prefs.setString(_prefUserKey, jsonEncode(matchedUser.toMap()));
      } else {
        await prefs.remove(_prefUserKey);
      }
    } catch (e) {
      debugPrint('Oturum yerel kaydetme hatası: $e');
    }

    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUserKey);
    await prefs.setBool(_prefRememberKey, false);
    notifyListeners();
  }

  Future<void> addUser(UserModel user) async {
    _users.removeWhere((u) => u.username.toLowerCase() == user.username.toLowerCase() || u.id == user.id);
    _users.add(user);
    await _saveUsersListToLocal();
    notifyListeners();

    try {
      await FirebaseFirestore.instance.collection('users').doc(user.id).set(user.toMap());
    } catch (e) {
      debugPrint('Firestore addUser hatası: $e');
    }
  }

  Future<void> updateUser(UserModel user) async {
    final idx = _users.indexWhere((u) => u.id == user.id);
    if (idx != -1) {
      _users[idx] = user;
      if (_currentUser?.id == user.id) {
        _currentUser = user;
      }
      await _saveUsersListToLocal();
      notifyListeners();

      try {
        await FirebaseFirestore.instance.collection('users').doc(user.id).set(user.toMap());
      } catch (e) {
        debugPrint('Firestore updateUser hatası: $e');
      }
    }
  }

  Future<void> deleteUser(String userId) async {
    _users.removeWhere((u) => u.id == userId);
    await _saveUsersListToLocal();
    notifyListeners();

    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).delete();
    } catch (e) {
      debugPrint('Firestore deleteUser hatası: $e');
    }
  }

  Future<void> _saveUsersListToLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(_users.map((u) => u.toMap()).toList());
      await prefs.setString(_prefUsersListKey, raw);
    } catch (e) {
      debugPrint('_saveUsersListToLocal hatası: $e');
    }
  }
}
