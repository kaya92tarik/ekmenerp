import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class FirebaseSyncService {
  static final FirebaseSyncService instance = FirebaseSyncService._internal();
  FirebaseSyncService._internal();

  FirebaseFirestore get firestore => FirebaseFirestore.instance;

  bool isOnline = true;
  DateTime? lastSyncTime;
  String syncStatus = 'Canlı Bulut Veritabanı Bağlı';

  Future<bool> checkFirestoreConnection() async {
    try {
      await firestore.collection('_health').doc('status').set({
        'ping': DateTime.now().toIso8601String(),
      });
      isOnline = true;
      lastSyncTime = DateTime.now();
      syncStatus = 'Canlı Bulut Veritabanı Bağlı';
      return true;
    } catch (e) {
      debugPrint('Firestore bağlantı kontrol hatası: $e');
      isOnline = false;
      syncStatus = 'Çevrimdışı';
      return false;
    }
  }
}
