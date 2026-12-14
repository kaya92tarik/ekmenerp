import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class CurrencyRates {
  final double usdTryBuy;
  final double usdTrySell;
  final double eurTryBuy;
  final double eurTrySell;
  final double eurUsd;
  final DateTime lastUpdated;
  final bool isLive;

  const CurrencyRates({
    required this.usdTryBuy,
    required this.usdTrySell,
    required this.eurTryBuy,
    required this.eurTrySell,
    required this.eurUsd,
    required this.lastUpdated,
    this.isLive = false,
  });
}

class CurrencyService {
  static final CurrencyService instance = CurrencyService._();
  CurrencyService._();

  static const List<String> _endpoints = [
    'https://open.er-api.com/v6/latest/USD',
    'https://api.exchangerate-api.com/v4/latest/USD',
  ];

  Future<CurrencyRates> fetchLiveRates() async {
    for (final url in _endpoints) {
      try {
        final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final rates = data['rates'] as Map<String, dynamic>?;

          if (rates != null && rates.containsKey('TRY')) {
            final usdTry = (rates['TRY'] as num).toDouble();
            final eurRate = rates.containsKey('EUR') ? (rates['EUR'] as num).toDouble() : 0.92;
            final eurUsd = eurRate > 0 ? (1.0 / eurRate) : 1.085;
            final eurTry = usdTry * eurUsd;

            // Banka alım/satım marjı simülasyonu (Alış/Satış serbest piyasa)
            final usdBuy = usdTry * 0.996;
            final usdSell = usdTry * 1.004;
            final eurBuy = eurTry * 0.996;
            final eurSell = eurTry * 1.004;

            debugPrint('Döviz kurları başarıyla güncellendi: USD=$usdTry, EUR=$eurTry');
            return CurrencyRates(
              usdTryBuy: double.parse(usdBuy.toStringAsFixed(2)),
              usdTrySell: double.parse(usdSell.toStringAsFixed(2)),
              eurTryBuy: double.parse(eurBuy.toStringAsFixed(2)),
              eurTrySell: double.parse(eurSell.toStringAsFixed(2)),
              eurUsd: double.parse(eurUsd.toStringAsFixed(4)),
              lastUpdated: DateTime.now(),
              isLive: true,
            );
          }
        }
      } catch (e) {
        debugPrint('Kur çekme denemesi başarısız ($url): $e');
      }
    }

    // Yedek / Çevrimdışı Varsayılan Kurlar
    return CurrencyRates(
      usdTryBuy: 38.40,
      usdTrySell: 38.65,
      eurTryBuy: 41.80,
      eurTrySell: 42.10,
      eurUsd: 1.088,
      lastUpdated: DateTime.now(),
      isLive: false,
    );
  }
}
