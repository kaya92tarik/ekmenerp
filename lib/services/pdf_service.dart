import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/order_model.dart';
import '../models/recipe_model.dart';
import '../models/shipment_model.dart';
import '../models/lot_model.dart';
import '../models/customer_model.dart';
import '../models/stock_count_model.dart';
import '../models/work_order_model.dart';
import '../models/raw_material_model.dart';
import '../models/audit_log_model.dart';
import '../models/finance_account_model.dart';
import '../models/cheque_model.dart';
import '../models/expense_model.dart';
import '../models/finance_transaction_model.dart';
import '../models/proforma_settings_model.dart';
import 'database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../core/constants/app_colors.dart';
import '../core/widgets/app_button.dart';
import '../core/utils/formatters.dart';

class PdfService {
  /// Güvenli metin temizleme (Unicode sembollerini font-safe ASCII karşılıklarına dönüştürür)
  static String _sanitizePdfText(String text) {
    if (text.isEmpty) return '';
    return text
        .replaceAll('≥', '>=')
        .replaceAll('≤', '<=')
        .replaceAll('±', '+/-')
        .replaceAll('³', '3')
        .replaceAll('²', '2')
        .replaceAll('—', '-')
        .replaceAll('–', '-');
  }

  /// Türkçe karakter destekli Roboto yazı tipi teması
  static Future<pw.ThemeData> _getPdfTheme() async {
    try {
      final baseFont = await PdfGoogleFonts.robotoRegular();
      final boldFont = await PdfGoogleFonts.robotoBold();
      return pw.ThemeData(
        defaultTextStyle: pw.TextStyle(
          font: baseFont,
          fontNormal: baseFont,
          fontBold: boldFont,
          color: PdfColors.black,
        ),
      );
    } catch (_) {
      return pw.ThemeData.base().copyWith(
        defaultTextStyle: const pw.TextStyle(
          color: PdfColors.black,
        ),
      );
    }
  }

  /// 1. TDS (Technical Data Sheet) PDF Çıktısı - Resmi Ekmen Compounds Şablonu
  static Future<Uint8List> generateTdsPdf(
    RecipeModel recipe, {
    String? language, // 'TR_EN', 'EN', 'TR'
    String? productGrade,
    String? overview,
    String? physicalForm,
    String? color,
    List<TdsPropertyItem>? characteristics,
    String? complianceNotes,
    String? revision,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    final lang = language ?? (recipe.tdsSpecs.language.isNotEmpty ? recipe.tdsSpecs.language : 'TR_EN');
    final rawGrade = (productGrade != null && productGrade.trim().isNotEmpty)
        ? productGrade.trim()
        : (recipe.tdsSpecs.productGrade.isNotEmpty ? recipe.tdsSpecs.productGrade : 'PVC COMPOUND');
    final pGrade = _sanitizePdfText(rawGrade);

    final rawCode = recipe.name.isNotEmpty ? recipe.name : recipe.recipeId;
    final pCode = _sanitizePdfText(rawCode);

    final rawForm = (physicalForm != null && physicalForm.trim().isNotEmpty)
        ? physicalForm.trim()
        : (recipe.tdsSpecs.physicalForm.isNotEmpty
            ? recipe.tdsSpecs.physicalForm
            : (lang == 'TR' ? 'Granül' : (lang == 'EN' ? 'Granule' : 'Granule')));
    final pForm = _sanitizePdfText(rawForm);

    final rawColor = (color != null && color.trim().isNotEmpty)
        ? color.trim()
        : (recipe.tdsSpecs.color.isNotEmpty
            ? recipe.tdsSpecs.color
            : (recipe.color.isNotEmpty ? recipe.color : (lang == 'TR' ? 'Doğal / Natürel' : 'Natural')));
    final pColor = _sanitizePdfText(rawColor);

    final pRev = _sanitizePdfText((revision != null && revision.trim().isNotEmpty)
        ? revision.trim()
        : (recipe.tdsSpecs.revision.isNotEmpty ? recipe.tdsSpecs.revision : '01'));

    // Default Overview
    String rawOverview = (overview != null && overview.trim().isNotEmpty)
        ? overview.trim()
        : recipe.tdsSpecs.overview;
    if (rawOverview.isEmpty) {
      if (lang == 'TR') {
        rawOverview = '$pCode, granül formda, ekstrüzyon ve enjeksiyon uygulamaları için özel olarak geliştirilmiş yüksek kaliteli PVC compound ürünüdür. RoHS ve REACH direktiflerine tam uyumludur.';
      } else {
        rawOverview = '$pCode is a high quality PVC compound in granule form, designed for extrusion and injection applications. RoHS and REACH compliance is stated in the original product technical data sheet.';
      }
    }
    final pOverview = _sanitizePdfText(rawOverview);

    // Default Compliance Notes
    String rawNotes = (complianceNotes != null && complianceNotes.trim().isNotEmpty)
        ? complianceNotes.trim()
        : recipe.tdsSpecs.complianceNotes;
    if (rawNotes.isEmpty) {
      if (lang == 'TR') {
        rawNotes = 'Orijinal $pCode TDS belgesinde belirtildiği üzere RoHS ve REACH uyumludur.\nİşleme sıcaklıkları ve ek test değerleri müşteri proses şartlarına göre optimize edilebilir.\nBelirtilen değerler ürünün tipik veri değerleridir; nihai uygulama için uygunluk teyit edilmelidir.';
      } else {
        rawNotes = 'RoHS and REACH compliant, as declared in the original $pCode TDS.\nProcessing temperatures and additional test values are not specified in the source.\nValues shown are product data; suitability for the final application should be verified.';
      }
    }
    final pNotes = _sanitizePdfText(rawNotes);

    // Characteristics List
    List<TdsPropertyItem> rawChars = characteristics ??
        (recipe.tdsSpecs.characteristics.isNotEmpty
            ? recipe.tdsSpecs.characteristics
            : TdsSpecs.createDefaultCharacteristics(
                density: recipe.measuredDensity > 0 ? recipe.measuredDensity : recipe.tdsSpecs.density,
                shore: recipe.measuredShore.isNotEmpty ? recipe.measuredShore : recipe.tdsSpecs.shoreHardness,
                tensileStrength: recipe.tdsSpecs.tensileStrengthMpa,
                elongation: recipe.tdsSpecs.elongationAtBreakPct,
                lang: lang,
              ));

    if (rawChars.isEmpty) {
      rawChars = TdsSpecs.createDefaultCharacteristics(
        density: recipe.measuredDensity > 0 ? recipe.measuredDensity : recipe.tdsSpecs.density,
        shore: recipe.measuredShore.isNotEmpty ? recipe.measuredShore : recipe.tdsSpecs.shoreHardness,
        tensileStrength: recipe.tdsSpecs.tensileStrengthMpa,
        elongation: recipe.tdsSpecs.elongationAtBreakPct,
        lang: lang,
      );
    }

    final pChars = rawChars.map((item) => TdsPropertyItem(
      property: _sanitizePdfText(item.property).isNotEmpty ? _sanitizePdfText(item.property) : '-',
      unit: _sanitizePdfText(item.unit).isNotEmpty ? _sanitizePdfText(item.unit) : '-',
      value: _sanitizePdfText(item.value).isNotEmpty ? _sanitizePdfText(item.value) : '-',
      testMethod: _sanitizePdfText(item.testMethod).isNotEmpty ? _sanitizePdfText(item.testMethod) : '-',
    )).toList();

    // Logo
    pw.MemoryImage? logoImage;
    try {
      final bytes = await rootBundle.load('assets/images/logo.png');
      final u8 = bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
      if (u8.isNotEmpty) {
        logoImage = pw.MemoryImage(u8);
      }
    } catch (_) {}

    final redColor = PdfColor.fromHex('#C02424');
    final darkHeaderColor = PdfColor.fromHex('#1A1D24');
    final greyBoxColor = PdfColor.fromHex('#F5F6F8');
    final greyRowColor = PdfColor.fromHex('#F8F9FA');
    final borderColor = PdfColor.fromHex('#E2E5EA');

    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 36, vertical: 28),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // 1. Header (Logo Sol, Belge Başlığı Sağ)
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (logoImage != null)
                    pw.Image(logoImage, height: 65, width: 180, fit: pw.BoxFit.contain)
                  else
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('EKMEN',
                            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                        pw.Text('PVC COMPOUNDS',
                            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: redColor)),
                      ],
                    ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      if (lang == 'TR') ...[
                        pw.Text('TEKNİK BİLGİ FORMU',
                            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: darkHeaderColor)),
                        pw.SizedBox(height: 1),
                        pw.Text('TECHNICAL DATA SHEET',
                            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700, letterSpacing: 0.5)),
                      ] else if (lang == 'EN') ...[
                        pw.Text('TECHNICAL DATA SHEET',
                            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: darkHeaderColor)),
                      ] else ...[
                        // TR_EN (Bilingual - default)
                        pw.Text('TECHNICAL DATA SHEET',
                            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: darkHeaderColor)),
                        pw.SizedBox(height: 1),
                        pw.Text('TEKNİK BİLGİ FORMU',
                            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700, letterSpacing: 0.5)),
                      ],
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Divider(thickness: 0.8, color: borderColor),
              pw.SizedBox(height: 8),

              // 2. Siyah Ürün Başlık Bandı (Örn: EKP-58  |  MEDICAL GRADE PVC)
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: pw.BoxDecoration(
                  color: darkHeaderColor,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      pCode,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 17,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    pw.Text(
                      pGrade.toUpperCase(),
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),

              // 3. PRODUCT OVERVIEW / ÜRÜN TANIMI
              pw.Text(
                lang == 'TR'
                    ? 'ÜRÜN TANIMI'
                    : (lang == 'EN' ? 'PRODUCT OVERVIEW' : 'PRODUCT OVERVIEW / ÜRÜN TANIMI'),
                style: pw.TextStyle(
                  color: redColor,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.3,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                pOverview,
                style: const pw.TextStyle(
                  fontSize: 9.5,
                  color: PdfColors.black,
                  lineSpacing: 2.5,
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Divider(thickness: 0.5, color: borderColor),
              pw.SizedBox(height: 10),

              // 4. PRODUCT INFORMATION / ÜRÜN BİLGİLERİ (Gri Kutu)
              pw.Text(
                lang == 'TR'
                    ? 'ÜRÜN BİLGİLERİ'
                    : (lang == 'EN' ? 'PRODUCT INFORMATION' : 'PRODUCT INFORMATION / ÜRÜN BİLGİLERİ'),
                style: pw.TextStyle(
                  color: redColor,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.3,
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: pw.BoxDecoration(
                  color: greyBoxColor,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            lang == 'TR'
                                ? 'FİZİKSEL FORM'
                                : (lang == 'EN' ? 'PHYSICAL FORM' : 'PHYSICAL FORM'),
                            style: pw.TextStyle(
                              color: PdfColors.grey700,
                              fontSize: 7.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            pForm,
                            style: pw.TextStyle(
                              color: PdfColors.black,
                              fontSize: 10.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            lang == 'TR'
                                ? 'RENK'
                                : (lang == 'EN' ? 'COLOR' : 'COLOR'),
                            style: pw.TextStyle(
                              color: PdfColors.grey700,
                              fontSize: 7.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            pColor,
                            style: pw.TextStyle(
                              color: PdfColors.black,
                              fontSize: 10.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),

              // 5. TECHNICAL CHARACTERISTICS / TEKNİK ÖZELLİKLER (Tablo)
              pw.Text(
                lang == 'TR'
                    ? 'TEKNİK ÖZELLİKLER'
                    : (lang == 'EN' ? 'TECHNICAL CHARACTERISTICS' : 'TECHNICAL CHARACTERISTICS / TEKNİK ÖZELLİKLER'),
                style: pw.TextStyle(
                  color: redColor,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.3,
                ),
              ),
              pw.SizedBox(height: 5),

              // Tablo Başlığı
              pw.Container(
                decoration: pw.BoxDecoration(
                  color: darkHeaderColor,
                  borderRadius: const pw.BorderRadius.vertical(top: pw.Radius.circular(3)),
                ),
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      flex: 4,
                      child: pw.Text(
                        lang == 'TR' ? 'ÖZELLİK' : (lang == 'EN' ? 'PROPERTY' : 'PROPERTY / ÖZELLİK'),
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Expanded(
                      flex: 2,
                      child: pw.Text(
                        lang == 'TR' ? 'BİRİM' : (lang == 'EN' ? 'UNIT' : 'UNIT'),
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Expanded(
                      flex: 2,
                      child: pw.Text(
                        lang == 'TR' ? 'DEĞER' : (lang == 'EN' ? 'VALUE' : 'VALUE'),
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Expanded(
                      flex: 3,
                      child: pw.Text(
                        lang == 'TR' ? 'TEST METODU' : (lang == 'EN' ? 'TEST METHOD' : 'TEST METHOD'),
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),

              // Tablo Satırları (Alternatif satır arka planı)
              ...List.generate(pChars.length, (idx) {
                final item = pChars[idx];
                final isEven = idx % 2 == 0;
                final isLast = idx == pChars.length - 1;

                return pw.Container(
                  decoration: pw.BoxDecoration(
                    color: isEven ? PdfColors.white : greyRowColor,
                    border: pw.Border(
                      bottom: pw.BorderSide(
                        color: borderColor,
                        width: isLast ? 0.8 : 0.5,
                      ),
                      left: pw.BorderSide(color: borderColor, width: 0.5),
                      right: pw.BorderSide(color: borderColor, width: 0.5),
                    ),
                  ),
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: pw.Row(
                    children: [
                      pw.Expanded(
                        flex: 4,
                        child: pw.Text(
                          item.property,
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.black),
                        ),
                      ),
                      pw.Expanded(
                        flex: 2,
                        child: pw.Text(
                          item.unit,
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800),
                        ),
                      ),
                      pw.Expanded(
                        flex: 2,
                        child: pw.Text(
                          item.value,
                          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                        ),
                      ),
                      pw.Expanded(
                        flex: 3,
                        child: pw.Text(
                          item.testMethod,
                          style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey800),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              pw.SizedBox(height: 14),

              // 6. COMPLIANCE & NOTES / UYGUNLUK VE NOTLAR
              pw.Text(
                lang == 'TR'
                    ? 'UYGUNLUK VE NOTLAR'
                    : (lang == 'EN' ? 'COMPLIANCE & NOTES' : 'COMPLIANCE & NOTES / UYGUNLUK VE NOTLAR'),
                style: pw.TextStyle(
                  color: redColor,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.3,
                ),
              ),
              pw.SizedBox(height: 5),
              ...pNotes.split('\n').where((line) => line.trim().isNotEmpty).map(
                (line) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 2.5),
                  child: pw.Text(
                    line.trim(),
                    style: const pw.TextStyle(
                      fontSize: 8.5,
                      color: PdfColors.grey700,
                      lineSpacing: 1.8,
                    ),
                  ),
                ),
              ),

              pw.SizedBox(height: 14),

              // 7. Alt Bilgi & Kurumsal İletişim (Footer)
              pw.Divider(thickness: 0.8, color: borderColor),
              pw.SizedBox(height: 4),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'EKMEN PLASTİK | PVC COMPOUNDS',
                        style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                      ),
                      pw.SizedBox(height: 1),
                      pw.Text(
                        'EKMEN PLASTİK SAN. VE TİC. LTD. ŞTİ.',
                        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        'İstanbul Deri OSB, Kazlıçeşme Cad. No:54 H-1 Özel Parsel, 34956 Tuzla / İstanbul',
                        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        'Tel: +90 216 394 25 50 | www.ekmenplastik.com',
                        style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                      ),
                    ],
                  ),
                  pw.Text(
                    '$pCode / $pRev',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey800,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  /// 2. Resmi Teklif & Proforma Fatura Formu PDF (Ekmen Compounds Resmi Şablonu)
  static Future<Uint8List> generateQuotePdf(
    OrderModel order, {
    CustomerModel? customer,
    List<ProformaBankTemplate>? selectedBanks,
    String? paymentTermsText,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    final redHeadingColor = PdfColor.fromHex('#A01515'); // Resmi şablon şarap kırmızısı
    final darkHeaderColor = PdfColor.fromHex('#181B20'); // Tablo ve toplam siyahı
    final lightBorderColor = PdfColor.fromHex('#E5E7EB');

    // Müşteri bilgisi
    final cust = customer ??
        DatabaseService.instance.customers.where((c) => c.customerId == order.customerId).firstOrNull;

    // Seçili Bankalar
    List<ProformaBankTemplate> banks = selectedBanks ?? [];
    if (banks.isEmpty) {
      if (order.selectedBankIds != null && order.selectedBankIds!.isNotEmpty) {
        banks = DatabaseService.instance.proformaBankTemplates
            .where((b) => order.selectedBankIds!.contains(b.id))
            .toList();
      }
      if (banks.isEmpty) {
        banks = DatabaseService.instance.proformaBankTemplates
            .where((b) => b.isSelected)
            .toList();
      }
      if (banks.isEmpty && DatabaseService.instance.proformaBankTemplates.isNotEmpty) {
        banks = [DatabaseService.instance.proformaBankTemplates.first];
      }
      if (banks.isEmpty) {
        banks = ProformaBankTemplate.defaultTemplates().where((b) => b.isSelected).toList();
      }
    }

    // Logo yükleme
    pw.MemoryImage? logoImage;
    try {
      final bytes = await rootBundle.load('assets/images/logo.png');
      final u8 = bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
      if (u8.isNotEmpty) {
        logoImage = pw.MemoryImage(u8);
      }
    } catch (_) {}

    // Kalemler
    final items = order.allItems;

    // Ödeme şekli metni
    final paymentTerm = (paymentTermsText != null && paymentTermsText.trim().isNotEmpty)
        ? paymentTermsText.trim()
        : (order.paymentTermsNote != null && order.paymentTermsNote!.trim().isNotEmpty)
            ? order.paymentTermsNote!.trim()
            : (order.paymentTermDays > 0 ? '${order.paymentTermDays} GÜN VADELİ ÇEK' : 'PEŞİN / BANKA HAVALESİ');

    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // 1. Üst Başlık: Sol Başta Büyütülmüş Ekmen Compounds Logosu, Sağda PROFORMA FATURA
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (logoImage != null)
                    pw.Image(logoImage, height: 85, width: 220, fit: pw.BoxFit.contain)
                  else
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('EKMEN',
                            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                        pw.Text('PVC COMPOUNDS',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: redHeadingColor)),
                      ],
                    ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'PROFORMA FATURA',
                        style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: darkHeaderColor),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'PROFORMA INVOICE',
                        style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600, letterSpacing: 0.5),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 14),

              // 2. İki Kolonlu Bilgi Bloğu: ALICI / BILL TO & BELGE BİLGİLERİ / DOCUMENT
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Sol: Alıcı Firma Bilgileri
                  pw.Expanded(
                    flex: 5,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('ALICI / BILL TO',
                            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: redHeadingColor)),
                        pw.SizedBox(height: 4),
                        _buildInfoRow('Firma Adı:', cust?.name.isNotEmpty == true ? cust!.name : order.customerName),
                        _buildInfoRow(
                          'Vergi No:',
                          '${cust?.taxOffice.isNotEmpty == true ? "${cust!.taxOffice} V.D. - " : ""}${cust?.taxNo.isNotEmpty == true ? cust!.taxNo : "-"}',
                        ),
                        _buildInfoRow(
                          'Adres:',
                          '${cust?.address.isNotEmpty == true ? cust!.address : ""}${cust?.city.isNotEmpty == true ? " / ${cust!.city}" : "-"}',
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 24),
                  // Sağ: Belge Bilgileri
                  pw.Expanded(
                    flex: 5,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('BELGE BİLGİLERİ / DOCUMENT',
                            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: redHeadingColor)),
                        pw.SizedBox(height: 4),
                        _buildDocRow('Proforma No:', order.orderId),
                        _buildDocRow('Düzenleme Tarihi:', Formatters.formatDate(order.createdAt ?? DateTime.now())),
                        _buildDocRow('Geçerlilik Tarihi:', Formatters.formatDate(order.validUntilDate)),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 12),

              // 3. Ürün Kalemleri Tablosu (Siyah Başlık, İnce Izgara Çizgileri)
              pw.Table(
                border: pw.TableBorder.all(color: lightBorderColor, width: 0.8),
                columnWidths: const {
                  0: pw.FixedColumnWidth(95),  // ÜRÜN KODU (Reçete Adı: EKP 10-60 vb.)
                  1: pw.FlexColumnWidth(),     // ÜRÜN AÇIKLAMASI
                  2: pw.FixedColumnWidth(80),  // MİKTAR (KG)
                  3: pw.FixedColumnWidth(80),  // BİRİM USD
                  4: pw.FixedColumnWidth(85),  // TUTAR USD
                },
                children: [
                  // Tablo Başlığı (Koyu Siyah Zemin, Beyaz Kalın Metin)
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: darkHeaderColor),
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: pw.Text('ÜRÜN KODU',
                            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: pw.Text('ÜRÜN AÇIKLAMASI',
                            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: pw.Text('MİKTAR (KG)',
                            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                            textAlign: pw.TextAlign.right),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: pw.Text('BİRİM ${order.currency}',
                            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                            textAlign: pw.TextAlign.right),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: pw.Text('TUTAR ${order.currency}',
                            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                            textAlign: pw.TextAlign.right),
                      ),
                    ],
                  ),

                  // Kalem Satırları
                  ...items.map((it) {
                    final lineSubtotal = it.targetAmountKg * it.unitPrice;
                    // Ürün kodu olarak reçete adı (örn: EKP 10-60)
                    final productCode = it.recipeName.isNotEmpty ? it.recipeName : it.recipeId;
                    // Ürün açıklaması olarak kullanıcının girdiği açıklama veya fallback
                    final productDesc = (it.productDescription != null &&
                            it.productDescription!.trim().isNotEmpty &&
                            it.productDescription!.trim() != it.recipeName)
                        ? it.productDescription!.trim()
                        : (it.productDescription != null && it.productDescription!.trim().isNotEmpty)
                            ? it.productDescription!.trim()
                            : 'PVC COMPOUND';

                    return pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
                          child: pw.Text(productCode,
                              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
                          child: pw.Text(productDesc,
                              style: const pw.TextStyle(fontSize: 8)),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
                          child: pw.Text(Formatters.formatInt(it.targetAmountKg.round()),
                              style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
                          child: pw.Text(Formatters.formatNumber3(it.unitPrice),
                              style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
                          child: pw.Text(Formatters.formatNumber(lineSubtotal),
                              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                              textAlign: pw.TextAlign.right),
                        ),
                      ],
                    );
                  }),

                  // Tablo yüksekliğini resmi şablondaki gibi dengede tutmak için boş satırlar
                  ...List.generate((4 - items.length).clamp(0, 4), (_) {
                    return pw.TableRow(
                      children: [
                        pw.Padding(padding: const pw.EdgeInsets.all(10), child: pw.Text('')),
                        pw.Padding(padding: const pw.EdgeInsets.all(10), child: pw.Text('')),
                        pw.Padding(padding: const pw.EdgeInsets.all(10), child: pw.Text('')),
                        pw.Padding(padding: const pw.EdgeInsets.all(10), child: pw.Text('')),
                        pw.Padding(padding: const pw.EdgeInsets.all(10), child: pw.Text('')),
                      ],
                    );
                  }),
                ],
              ),
              pw.SizedBox(height: 12),

              // 4. Teslimat Bilgileri (Sol) ve Toplamlar Kutusu (Sağ)
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  // Sol: TESLİMAT BİLGİLERİ
                  pw.Expanded(
                    flex: 5,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('TESLİMAT BİLGİLERİ',
                            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: redHeadingColor)),
                        pw.SizedBox(height: 5),
                        _buildInfoRow('Teslimat Şekli:', order.deliveryType),
                        _buildInfoRow('Teslimat Süresi:', order.deliveryLeadTime),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 24),
                  // Sağ: TOPLAMLAR KUTUSU (Görseldeki ile birebir siyah genel toplam kutulu)
                  pw.Container(
                    width: 215,
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: lightBorderColor, width: 0.8),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                    ),
                    child: pw.Column(
                      children: [
                        // ARA TOPLAM
                        pw.Container(
                          color: PdfColor.fromHex('#F9FAFB'),
                          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('ARA TOPLAM',
                                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                              pw.Text('${order.currency} ${Formatters.formatNumber(order.subtotal)}',
                                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                            ],
                          ),
                        ),
                        pw.Divider(color: lightBorderColor, height: 1, thickness: 0.8),
                        // KDV
                        pw.Container(
                          color: PdfColor.fromHex('#F9FAFB'),
                          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('KDV (%${order.taxRatePct.toInt()})',
                                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                              pw.Text('${order.currency} ${Formatters.formatNumber(order.taxAmount)}',
                                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                            ],
                          ),
                        ),
                        // GENEL TOPLAM (Siyah Zeminli Banner)
                        pw.Container(
                          decoration: pw.BoxDecoration(
                            color: darkHeaderColor,
                            borderRadius: const pw.BorderRadius.only(
                              bottomLeft: pw.Radius.circular(2.5),
                              bottomRight: pw.Radius.circular(2.5),
                            ),
                          ),
                          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('GENEL TOPLAM',
                                  style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                              pw.Text('${order.currency} ${Formatters.formatNumber(order.totalWithTax)}',
                                  style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),

              pw.Divider(color: lightBorderColor, thickness: 0.8, height: 1),
              pw.SizedBox(height: 8),

              // 5. ÖDEME KOŞULLARI
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('ÖDEME KOŞULLARI',
                      style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: redHeadingColor)),
                  pw.SizedBox(height: 3.5),
                  pw.Text('Ödeme şekli: $paymentTerm',
                      style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 2),
                  pw.Text('Tahsilat günündeki TCMB saat 12:00 döviz satış kuru baz alınacaktır.',
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey800)),
                  pw.SizedBox(height: 1.5),
                  pw.Text('Peşinat ödemesinden sonra siparişinizin üretimine başlanacaktır.',
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey800)),
                ],
              ),
              pw.SizedBox(height: 8),

              pw.Divider(color: lightBorderColor, thickness: 0.8, height: 1),
              pw.SizedBox(height: 8),

              // 6. BANKA BİLGİLERİ & KAŞE / İMZA
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  // Banka Detayları
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('BANKA BİLGİLERİ',
                            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: redHeadingColor)),
                        pw.SizedBox(height: 3.5),
                        ...banks.map((b) {
                          return pw.Padding(
                            padding: const pw.EdgeInsets.only(bottom: 3.5),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Text('Hesap Adı: ${b.accountTitle}', style: const pw.TextStyle(fontSize: 7.5)),
                                pw.Text('Banka: ${b.bankName}', style: const pw.TextStyle(fontSize: 7.5)),
                                pw.Text('Şube: ${b.branch}  |  Hesap No: ${b.accountNumber}  |  Para Birimi: ${b.currency}',
                                    style: const pw.TextStyle(fontSize: 7.5)),
                                pw.Text('IBAN: ${b.iban}',
                                    style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 24),
                  // Kaşe / İmza Alanı
                  pw.Container(
                    width: 130,
                    height: 50,
                    alignment: pw.Alignment.topCenter,
                    padding: const pw.EdgeInsets.all(3),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: lightBorderColor, width: 0.8),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                    ),
                    child: pw.Text('KAŞE / İMZA',
                        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey600)),
                  ),
                ],
              ),
              pw.SizedBox(height: 8),

              pw.Divider(color: lightBorderColor, thickness: 0.8, height: 1),
              pw.SizedBox(height: 6),

              // 7. ALT BİLGİ (Resmi Şirket ve Vergi Bilgileri)
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('EKMEN PLASTİK  |  PVC COMPOUNDS',
                          style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                      pw.Text('EKMEN PLASTİK SAN. VE TİC. LTD. ŞTİ.',
                          style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey800)),
                    ],
                  ),
                  pw.SizedBox(height: 1),
                  pw.Text('VKN: 3300007824  |  Vergi Dairesi: TUZLA VERGİ DAİRESİ',
                      style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700)),
                  pw.SizedBox(height: 1),
                  pw.Text(
                    'Adres: İstanbul Deri Organize Sanayi Bölgesi, Kazlıçeşme Caddesi No:54 H-1 Özel Parsel, 34956 Tuzla / İstanbul / Türkiye',
                    style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700),
                  ),
                  pw.SizedBox(height: 1),
                  pw.Text('Tel: +90 216 394 25 50  |  www.ekmenplastik.com',
                      style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey700)),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildInfoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 58,
            child: pw.Text(label, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
          ),
          pw.Expanded(
            child: pw.Text(value, style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildDocRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 78,
            child: pw.Text(label, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
          ),
          pw.Expanded(
            child: pw.Text(value, style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  /// 3. Resmi İrsaliye PDF (Lot dökümlü ve ekinde TDS sayfası olan)
  static Future<Uint8List> generateShipmentInvoicePdf({
    required ShipmentModel shipment,
    required OrderModel order,
    required List<LotModel> lots,
    RecipeModel? recipe,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    // 1. Sayfa: Sevk İrsaliyesi
    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('EKMEN GRANÜL COMPOUND SAN. VE TİC.',
                          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                      pw.Text('SEVK İRSALİYESİ / DELIVERY NOTE',
                          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('İrsaliye No: ${shipment.shipmentId}',
                          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                      pw.Text('Tarih: ${Formatters.formatDate(shipment.shipmentDate)}'),
                      pw.Text('Sipariş No: ${shipment.orderId}'),
                    ],
                  ),
                ],
              ),
              pw.Divider(thickness: 1.5, color: PdfColors.green800),
              pw.SizedBox(height: 12),

              // Alıcı & Araç
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('ALICI / SEVK EDİLEN FİRMA:',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                        pw.Text(shipment.customerName, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('NAKLİYE BİLGİLERİ:',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                        pw.Text('Araç Plaka: ${shipment.plateNumber}', style: const pw.TextStyle(fontSize: 10)),
                        pw.Text('Şoför: ${shipment.driverName.isNotEmpty ? shipment.driverName : 'Yetkili Şoför'}',
                            style: const pw.TextStyle(fontSize: 10)),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 16),

              // Lot Döküm Tablosu
              pw.Text('SEVK EDİLEN LOT VE AMBALAJ DÖKÜMÜ',
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      _cell('Sıra', isHeader: true),
                      _cell('Lot Numarası (Barkod)', isHeader: true),
                      _cell('Ambalaj Türü', isHeader: true),
                      _cell('Üretim Tarihi', isHeader: true),
                      _cell('Net Ağırlık (kg)', isHeader: true),
                    ],
                  ),
                  ...shipment.selectedLotNumbers.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final lotNo = entry.value;
                    final lotObj = lots.firstWhere(
                      (l) => l.lotNumber == lotNo,
                      orElse: () => LotModel(
                        lotNumber: lotNo,
                        workOrderId: '',
                        orderId: '',
                        recipeId: '',
                        netWeightKg: 0,
                        createdAt: DateTime.now(),
                      ),
                    );

                    return pw.TableRow(
                      children: [
                        _cell(idx.toString()),
                        _cell(lotNo),
                        _cell(lotObj.packageType),
                        _cell(Formatters.formatDate(lotObj.createdAt)),
                        _cell(Formatters.formatKg(lotObj.netWeightKg)),
                      ],
                    );
                  }),
                ],
              ),
              pw.SizedBox(height: 12),

              // Total Weight Box
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey100,
                      border: pw.Border.all(color: PdfColors.grey400),
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Text(
                      'TOPLAM SEVK TONAJI: ${Formatters.formatKg(shipment.totalKg)} (${shipment.selectedLotNumbers.length} Palet)',
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.green900),
                    ),
                  ),
                ],
              ),

              pw.Spacer(),
              pw.Divider(color: PdfColors.grey400),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('Teslim Eden / Depo Sorumlusu', style: const pw.TextStyle(fontSize: 9)),
                      pw.SizedBox(height: 24),
                      pw.Text('Serkan (Sevkiyat)', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('Teslim Alan / Taşıyıcı Şoför', style: const pw.TextStyle(fontSize: 9)),
                      pw.SizedBox(height: 24),
                      pw.Text(shipment.driverName, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    // 2. Sayfa: Eğer reçete varsa ekine otomatik TDS ekleme!
    if (recipe != null) {
      pdf.addPage(
        pw.Page(
          theme: theme,
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  padding: const pw.EdgeInsets.all(6),
                  color: PdfColors.grey200,
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text('İRSALİYE EKİ: KALİTE ANALİZ BELGESİ & TDS',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                      pw.Text('İrsaliye No: ${shipment.shipmentId}', style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Text('ÜRÜN TEKNİK VERİLERİ (TDS)',
                    style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                pw.SizedBox(height: 8),
                pw.Table(
                  border: pw.TableBorder.all(color: PdfColors.grey300),
                  children: [
                    _buildPdfTableRow('Ürün Adı', recipe.name),
                    _buildPdfTableRow('Reçete Kodu', recipe.recipeId),
                    _buildPdfTableRow('Sertlik Değeri', recipe.measuredShore),
                    _buildPdfTableRow('Özgül Ağırlık', '${recipe.measuredDensity} g/cm³'),
                    _buildPdfTableRow('Çekme Dayanımı', '${recipe.tdsSpecs.tensileStrengthMpa} MPa'),
                    _buildPdfTableRow('Kopma Uzaması', '%${recipe.tdsSpecs.elongationAtBreakPct}'),
                  ],
                ),
                pw.SizedBox(height: 16),
                pw.Text('Açıklama: Bu ürün müşteri talebine ve laboratuvar kalite standartlarına uygun üretilmiştir.',
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
              ],
            );
          },
        ),
      );
    }

    return pdf.save();
  }

  static pw.TableRow _buildPdfTableRow(String title, String val) {
    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Text(title, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(6),
          child: pw.Text(val, style: const pw.TextStyle(fontSize: 10)),
        ),
      ],
    );
  }

  static pw.Widget _cell(String text, {bool isHeader = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static Future<Uint8List> generateWaybillPdf(ShipmentModel shipment, OrderModel order) async {
    return generateShipmentInvoicePdf(
      shipment: shipment,
      order: order,
      lots: const [],
    );
  }

  static Future<Uint8List> generateLotLabelPdf(LotModel lot) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: const PdfPageFormat(100 * PdfPageFormat.mm, 80 * PdfPageFormat.mm),
        margin: const pw.EdgeInsets.all(10),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('EKMEN POLİMER & COMPOUND',
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  pw.Text(lot.packageType, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                ],
              ),
              pw.Divider(thickness: 1, color: PdfColors.blue900),
              pw.SizedBox(height: 2),
              pw.Text('ÜRÜN: ${lot.recipeName}',
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 2),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('LOT NO: ${lot.lotNumber}',
                      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                  pw.Text('TARİH: ${Formatters.formatDate(lot.productionTime)}',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                ],
              ),
              pw.SizedBox(height: 4),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: pw.BoxDecoration(
                  color: PdfColors.blue50,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                  border: pw.Border.all(color: PdfColors.blue800),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('NET AĞIRLIK:',
                        style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                    pw.Text('${lot.netWeightKg.toStringAsFixed(1)} KG',
                        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  ],
                ),
              ),
              pw.Spacer(),
              pw.Center(
                child: pw.BarcodeWidget(
                  barcode: pw.Barcode.code128(),
                  data: lot.lotNumber,
                  width: 190,
                  height: 34,
                ),
              ),
            ],
          );
        },
      ),
    );
    return pdf.save();
  }

  /// 5. Cari Hesap Ekstresi PDF
  static Future<Uint8List> generateCustomerStatementPdf(CustomerModel customer) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        build: (pw.Context context) {
          double runningBalance = customer.balanceUsd;

          pw.Widget cell(String text, {
            bool isHeader = false,
            pw.TextAlign align = pw.TextAlign.left,
            PdfColor? textColor,
            PdfColor? bgColor,
          }) {
            return pw.Container(
              color: bgColor,
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              alignment: align == pw.TextAlign.right
                  ? pw.Alignment.centerRight
                  : (align == pw.TextAlign.center ? pw.Alignment.center : pw.Alignment.centerLeft),
              child: pw.Text(
                text,
                textAlign: align,
                maxLines: 2,
                style: pw.TextStyle(
                  fontSize: isHeader ? 8.5 : 8,
                  fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
                  color: textColor ?? (isHeader ? PdfColors.white : PdfColors.black),
                ),
              ),
            );
          }

          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Üst Başlık & Şirket Bilgisi
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('EKMEN POLİMER & COMPOUND PLASTİK SAN. TİC. LTD. ŞTİ.',
                          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                      pw.SizedBox(height: 2),
                      pw.Text('RESMİ CARİ HESAP EKSTRESİ & MUTABAKAT FORMU',
                          style: pw.TextStyle(fontSize: 10, color: PdfColors.grey800, fontWeight: pw.FontWeight.bold)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Ekstre Tarihi: ${Formatters.formatDateTime(DateTime.now())}',
                          style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700)),
                      pw.Text('Cari Kodu: ${customer.customerId}',
                          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Divider(thickness: 1.5, color: PdfColors.blue900),
              pw.SizedBox(height: 6),

              // Cari Kart Bilgileri ve Çoklu Para Birimi Özeti
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Sol: Firma Bilgileri
                  pw.Expanded(
                    flex: 5,
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.grey100,
                        border: pw.Border.all(color: PdfColors.grey300),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('CARİ ÜNVANI: ${customer.name}',
                              style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            'Vergi No: ${customer.taxNo.isNotEmpty ? customer.taxNo : "-"} (${customer.taxOffice}) | Şehir: ${customer.city} | ${customer.countryType == "YURT_DISI" ? "İhracat / Yurt Dışı (%0 KDV)" : "Yurt İçi (%20 KDV)"}',
                            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                          ),
                          if (customer.address.isNotEmpty) ...[
                            pw.SizedBox(height: 2),
                            pw.Text('Adres: ${customer.address}', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 10),

                  // Sağ: Çoklu Para Birimi Bakiye Durumu (TRY, USD, EUR ve Konsolide)
                  pw.Expanded(
                    flex: 5,
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.blue50,
                        border: pw.Border.all(color: PdfColors.blue200),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('PARA BİRİMİ BAZINDA GÜNCEL BAKİYELER:',
                              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                          pw.SizedBox(height: 4),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('TRY: ${Formatters.formatCurrency(customer.balanceTry, symbol: "TRY")}',
                                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: customer.balanceTry > 0 ? PdfColors.orange900 : (customer.balanceTry < 0 ? PdfColors.red800 : PdfColors.grey700))),
                              pw.Text('USD: ${Formatters.formatCurrency(customer.balanceOnlyUsd, symbol: "USD")}',
                                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: customer.balanceOnlyUsd > 0 ? PdfColors.orange900 : (customer.balanceOnlyUsd < 0 ? PdfColors.red800 : PdfColors.grey700))),
                              pw.Text('EUR: ${Formatters.formatCurrency(customer.balanceEur, symbol: "EUR")}',
                                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: customer.balanceEur > 0 ? PdfColors.orange900 : (customer.balanceEur < 0 ? PdfColors.red800 : PdfColors.grey700))),
                            ],
                          ),
                          pw.SizedBox(height: 3),
                          pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text('KONSOLİDE NET DURUM (USD):',
                                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                              pw.Text(
                                Formatters.formatCurrency(customer.calculatedBalance, symbol: customer.defaultCurrency),
                                style: pw.TextStyle(
                                  fontSize: 10,
                                  fontWeight: pw.FontWeight.bold,
                                  color: customer.calculatedBalance > 0
                                      ? PdfColors.orange900
                                      : (customer.calculatedBalance < 0 ? PdfColors.red800 : PdfColors.green800),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 10),

              // Hareket Tablosu (Geniş Yatay Görünüm, Sabit Genişlikler)
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                columnWidths: const {
                  0: pw.FixedColumnWidth(65),  // Tarih
                  1: pw.FixedColumnWidth(75),  // İşlem Türü
                  2: pw.FixedColumnWidth(85),  // Belge No
                  3: pw.FlexColumnWidth(3.0),  // Açıklama
                  4: pw.FixedColumnWidth(110), // İşlem Döviz & Kur
                  5: pw.FixedColumnWidth(85),  // Borç (+)
                  6: pw.FixedColumnWidth(85),  // Alacak (-)
                  7: pw.FixedColumnWidth(95),  // Bakiye
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.blue900),
                    children: [
                      cell('TARİH', isHeader: true, align: pw.TextAlign.center),
                      cell('İŞLEM TÜRÜ', isHeader: true, align: pw.TextAlign.center),
                      cell('BELGE NO', isHeader: true, align: pw.TextAlign.center),
                      cell('AÇIKLAMA', isHeader: true),
                      cell('İŞLEM DÖVİZİ & KUR', isHeader: true, align: pw.TextAlign.center),
                      cell('BORÇ (${customer.defaultCurrency})', isHeader: true, align: pw.TextAlign.right),
                      cell('ALACAK (${customer.defaultCurrency})', isHeader: true, align: pw.TextAlign.right),
                      cell('BAKİYE (${customer.defaultCurrency})', isHeader: true, align: pw.TextAlign.right),
                    ],
                  ),
                  if (customer.transactions.isEmpty)
                    pw.TableRow(
                      children: [
                        cell('-', align: pw.TextAlign.center),
                        cell('-', align: pw.TextAlign.center),
                        cell('-', align: pw.TextAlign.center),
                        cell('Bu cariye ait henüz hesap hareketi bulunmuyor.'),
                        cell('-', align: pw.TextAlign.center),
                        cell('-', align: pw.TextAlign.right),
                        cell('-', align: pw.TextAlign.right),
                        cell(Formatters.formatNumber(runningBalance), align: pw.TextAlign.right),
                      ],
                    ),
                  ...customer.transactions.map((tx) {
                    runningBalance += (tx.debit - tx.credit);

                    final hasFx = tx.originalCurrency != tx.currency || tx.exchangeRate != 1.0;
                    final fxText = hasFx
                        ? '${Formatters.formatNumber(tx.originalAmount)} ${tx.originalCurrency} (Kur: ${tx.exchangeRate.toStringAsFixed(2)})'
                        : '${tx.currency} (1.00)';

                    final typeLabel = tx.type == 'PAYMENT'
                        ? 'TAHSİLAT'
                        : (tx.type == 'SUPPLIER_PAYMENT'
                            ? 'ÖDEME'
                            : (tx.type == 'INVOICE' ? 'FATURA' : 'MAL ALIMI'));

                    return pw.TableRow(
                      children: [
                        cell(Formatters.formatDate(tx.date), align: pw.TextAlign.center),
                        cell(typeLabel, align: pw.TextAlign.center),
                        cell(tx.documentNo, align: pw.TextAlign.center, textColor: PdfColors.blue800),
                        cell(tx.description),
                        cell(fxText, align: pw.TextAlign.center, textColor: PdfColors.grey700),
                        cell(tx.debit > 0 ? Formatters.formatNumber(tx.debit) : '-',
                            align: pw.TextAlign.right,
                            textColor: tx.debit > 0 ? PdfColors.orange900 : PdfColors.grey700),
                        cell(tx.credit > 0 ? Formatters.formatNumber(tx.credit) : '-',
                            align: pw.TextAlign.right,
                            textColor: tx.credit > 0 ? PdfColors.green800 : PdfColors.grey700),
                        cell(Formatters.formatNumber(runningBalance),
                            align: pw.TextAlign.right,
                            textColor: runningBalance > 0
                                ? PdfColors.orange900
                                : (runningBalance < 0 ? PdfColors.red800 : PdfColors.grey700)),
                      ],
                    );
                  }),
                ],
              ),
              pw.Spacer(),

              // Alt İmza & Mutabakat Bölümü
              pw.Divider(thickness: 1, color: PdfColors.grey400),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('İşbu hesap ekstresi sistem kayıtlarımıza göre düzenlenmiş olup mutabakat için gönderilmiştir.',
                          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                      pw.Text('Farklılık bulunması durumunda 7 iş günü içinde lütfen muhasebe birimimizle irtibata geçiniz.',
                          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                    ],
                  ),
                  pw.Row(
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: pw.BoxDecoration(
                          color: customer.calculatedBalance >= 0 ? PdfColors.blue50 : PdfColors.red50,
                          border: pw.Border.all(color: customer.calculatedBalance >= 0 ? PdfColors.blue800 : PdfColors.red800),
                          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                        ),
                        child: pw.Row(
                          children: [
                            pw.Text('GÜNCEL NET BAKİYE: ',
                                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.5)),
                            pw.Text(
                              Formatters.formatCurrency(customer.calculatedBalance, symbol: customer.defaultCurrency),
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: customer.calculatedBalance >= 0 ? PdfColors.blue900 : PdfColors.red900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  /// 6. Cari Siparişleri PDF
  static Future<Uint8List> generateCustomerOrdersPdf(CustomerModel customer, List<OrderModel> orders) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('EKMEN POLİMER - SİPARİŞ LİSTESİ',
                      style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Müşteri: ${customer.name}',
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                ],
              ),
              pw.Divider(thickness: 1.5, color: PdfColors.blue800),
              pw.SizedBox(height: 12),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      _cell('Sipariş No', isHeader: true),
                      _cell('Reçete / Ürün', isHeader: true),
                      _cell('Sipariş (kg)', isHeader: true),
                      _cell('Üretilen (kg)', isHeader: true),
                      _cell('Sevk (kg)', isHeader: true),
                      _cell('Birim Fiyat', isHeader: true),
                      _cell('Durum', isHeader: true),
                    ],
                  ),
                  if (orders.isEmpty)
                    pw.TableRow(
                      children: [
                        _cell('-'),
                        _cell('Kayıtlı sipariş bulunamadı.'),
                        _cell('-'),
                        _cell('-'),
                        _cell('-'),
                        _cell('-'),
                        _cell('-'),
                      ],
                    ),
                  ...orders.map((o) => pw.TableRow(
                    children: [
                      _cell(o.orderId),
                      _cell(o.recipeName),
                      _cell(Formatters.formatKg(o.targetAmountKg)),
                      _cell(Formatters.formatKg(o.producedAmountKg)),
                      _cell(Formatters.formatKg(o.shippedAmountKg)),
                      _cell('${Formatters.formatNumber(o.unitPrice)} ${o.currency}'),
                      _cell(o.status),
                    ],
                  )),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  /// 7. Cari Sevkiyatları PDF
  static Future<Uint8List> generateCustomerShipmentsPdf(CustomerModel customer, List<ShipmentModel> shipments) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          final totalKg = shipments.fold(0.0, (sum, s) => sum + s.totalKg);

          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('EKMEN POLİMER - SEVKİYAT GEÇMİŞİ',
                      style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Cari: ${customer.name}',
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                ],
              ),
              pw.Divider(thickness: 1.5, color: PdfColors.blue800),
              pw.SizedBox(height: 12),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      _cell('İrsaliye No', isHeader: true),
                      _cell('Tarih', isHeader: true),
                      _cell('Sipariş No', isHeader: true),
                      _cell('Araç Plaka', isHeader: true),
                      _cell('Şoför', isHeader: true),
                      _cell('Toplam Kg', isHeader: true),
                      _cell('Durum', isHeader: true),
                    ],
                  ),
                  if (shipments.isEmpty)
                    pw.TableRow(
                      children: [
                        _cell('-'),
                        _cell('Kayıtlı sevkiyat bulunamadı.'),
                        _cell('-'),
                        _cell('-'),
                        _cell('-'),
                        _cell('-'),
                        _cell('-'),
                      ],
                    ),
                  ...shipments.map((s) => pw.TableRow(
                    children: [
                      _cell(s.waybillNumber.isNotEmpty ? s.waybillNumber : s.shipmentId),
                      _cell(Formatters.formatDate(s.shipmentDate)),
                      _cell(s.orderId),
                      _cell(s.plateNumber),
                      _cell(s.driverName),
                      _cell(Formatters.formatKg(s.totalKg)),
                      _cell(s.status == 'CANCELLED' ? 'İPTAL EDİLDİ' : 'SEVK EDİLDİ'),
                    ],
                  )),
                ],
              ),
              pw.SizedBox(height: 12),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text('Toplam Sevk: ${Formatters.formatKg(totalKg)}',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  /// 8. Cari Özel Reçeteleri PDF
  static Future<Uint8List> generateCustomerRecipesPdf(CustomerModel customer, List<RecipeModel> recipes) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('EKMEN POLİMER - ÖZEL REÇETE LİSTESİ',
                      style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Cari: ${customer.name}',
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                ],
              ),
              pw.Divider(thickness: 1.5, color: PdfColors.blue800),
              pw.SizedBox(height: 12),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      _cell('Reçete Kodu', isHeader: true),
                      _cell('Reçete Adı', isHeader: true),
                      _cell('Sertlik (Shore)', isHeader: true),
                      _cell('Yoğunluk (g/cm³)', isHeader: true),
                      _cell('Renk', isHeader: true),
                      _cell('Özellikler', isHeader: true),
                    ],
                  ),
                  if (recipes.isEmpty)
                    pw.TableRow(
                      children: [
                        _cell('-'),
                        _cell('Kayıtlı reçete bulunamadı.'),
                        _cell('-'),
                        _cell('-'),
                        _cell('-'),
                        _cell('-'),
                      ],
                    ),
                  ...recipes.map((r) => pw.TableRow(
                    children: [
                      _cell(r.recipeId),
                      _cell(r.name),
                      _cell(r.measuredShore),
                      _cell('${r.measuredDensity}'),
                      _cell(r.color),
                      _cell(r.specialProperties),
                    ],
                  )),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  /// 7. Depo Sayım ve Teorik-Reel Stok Denetim Raporu PDF Çıktısı (Patron Raporu)
  static Future<Uint8List> generateStockAuditReportPdf({
    required StockCountModel count,
    StockCountModel? previousCount,
    DateTime? periodStart,
    DateTime? periodEnd,
    List<WorkOrderModel> workOrders = const [],
    List<LotModel> lots = const [],
    List<OrderModel> orders = const [],
    List<ShipmentModel> shipments = const [],
    List<AuditLogModel> receiptLogs = const [],
    List<RecipeModel> recipes = const [],
    List<RawMaterialModel> rawMaterials = const [],
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          final totalCounted = count.items.fold<double>(0.0, (s, it) => s + it.countedKg);
          final totalSystem = count.items.fold<double>(0.0, (s, it) => s + it.systemKg);
          final totalProduced = workOrders.fold<double>(0.0, (s, w) => s + w.currentProducedKg);
          double totalReceiptKg = 0.0;
          for (final rl in receiptLogs) {
            totalReceiptKg += (rl.payload['net_kg'] as num?)?.toDouble() ?? 0.0;
          }

          // Her hammadde için mutabakat hesaplama:
          // Stok + Mal Kabul - Üretimde Harcanan = Teori Kalması Gereken - Reel Sayım = Fark
          final rawMaterialRows = <Map<String, dynamic>>[];
          for (final it in count.items.where((i) => i.category == 'HAMMADDE')) {
            final mat = rawMaterials.where((m) => m.materialId == it.itemId).firstOrNull;
            final matName = it.itemName.isNotEmpty ? it.itemName : (mat?.name ?? it.itemId);

            // Dönem içi mal kabul
            double matReceiptKg = 0.0;
            for (final rl in receiptLogs) {
              if (rl.payload['material_id'] == it.itemId) {
                matReceiptKg += (rl.payload['net_kg'] as num?)?.toDouble() ?? 0.0;
              }
            }

            // Dönem içi üretim sarfiyatı
            double matConsumedKg = 0.0;
            for (final lot in lots) {
              final rec = recipes.where((r) => r.recipeId == lot.recipeId).firstOrNull;
              if (rec != null && rec.totalBatchKg > 0) {
                for (final ing in rec.items) {
                  if (ing.materialId == it.itemId) {
                    matConsumedKg += lot.netWeightKg * (ing.amountKg / rec.totalBatchKg);
                  }
                }
              }
            }

            // Başlangıç stoğu (Önceki sayım varsa o, yoksa geriye dönük hesaplama)
            double startStockKg = 0.0;
            if (previousCount != null) {
              final pIt = previousCount.items.where((pi) => pi.itemId == it.itemId).firstOrNull;
              startStockKg = pIt?.countedKg ?? (mat?.stock.physicalKg ?? it.systemKg);
            } else {
              startStockKg = it.systemKg - matReceiptKg + matConsumedKg;
            }

            final theoreticalKg = startStockKg + matReceiptKg - matConsumedKg;
            final countedKg = it.countedKg;
            final diffKg = countedKg - theoreticalKg;

            rawMaterialRows.add({
              'name': matName,
              'start': startStockKg,
              'receipt': matReceiptKg,
              'consumed': matConsumedKg,
              'theoretical': theoreticalKg,
              'counted': countedKg,
              'diff': diffKg,
            });
          }

          return [
            // Header
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('EKMEN POLİMER & GRANÜL COMPOUND',
                        style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    pw.Text('DEPO DENETİM & TEORİK-REEL STOK MUTABAKAT RAPORU',
                        style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                    pw.Text('Sayım Belge No: ${count.countId}', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: pw.BoxDecoration(
                    color: count.isApplied ? PdfColors.green100 : PdfColors.amber100,
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    border: pw.Border.all(color: count.isApplied ? PdfColors.green800 : PdfColors.amber800),
                  ),
                  child: pw.Text(
                    count.isApplied ? 'STOKLARA İŞLENDİ' : 'ONAY BEKLİYOR',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: count.isApplied ? PdfColors.green900 : PdfColors.amber900,
                    ),
                  ),
                ),
              ],
            ),
            pw.Divider(thickness: 1.5, color: PdfColors.blue900),
            pw.SizedBox(height: 10),

            // Sayım Üst Bilgileri & Dönem Aralığı
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: const pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Column(
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                        pw.Text('Sayım Tarihi: ${Formatters.formatDateTime(count.countDate)}', style: const pw.TextStyle(fontSize: 10)),
                        pw.Text('Sayımı Gerçekleştiren: ${count.countedBy}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                        if (periodStart != null)
                          pw.Text('Sayım Dönemi: ${Formatters.formatDate(periodStart)} → ${Formatters.formatDate(periodEnd ?? count.countDate)}',
                              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                      ]),
                      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                        pw.Text('Sayım Türü: ${count.countType}', style: const pw.TextStyle(fontSize: 10)),
                        pw.Text('Toplam Kalem Sayısı: ${count.items.length}', style: const pw.TextStyle(fontSize: 10)),
                        pw.Text('Dönem İçi Mal Kabul: ${Formatters.formatKg(totalReceiptKg)}',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
                      ]),
                      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                        pw.Text('Teorik Sistem Stoğu: ${Formatters.formatKg(totalSystem)}', style: const pw.TextStyle(fontSize: 10)),
                        pw.Text('Toplam Fiziki Sayılan: ${Formatters.formatKg(totalCounted)}', style: const pw.TextStyle(fontSize: 10)),
                        pw.Text('Dönem Toplam Üretim: ${Formatters.formatKg(totalProduced)}',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                        pw.Text('Net Fark: ${count.totalDifferenceKg > 0 ? "+" : ""}${Formatters.formatKg(count.totalDifferenceKg)}',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: count.totalDifferenceKg == 0 ? PdfColors.green800 : PdfColors.red800)),
                      ]),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),

            // Anlatımlı Senaryo ve Denetim Açıklaması
            pw.Text('DENETİM VE MUTABAKAT ÖZETİ', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
            pw.SizedBox(height: 4),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: const pw.BoxDecoration(
                border: pw.Border(left: pw.BorderSide(color: PdfColors.blue800, width: 3)),
              ),
              child: pw.Text(
                'Bu rapor iki sayım arasındaki tüm hareketleri kapsar: Önceki Sayım Stoğu + Kantar Onaylı Mal Kabul Alımları - Üretim Reçete Sarfiyatı = TEORİK OLMASI GEREKEN STOK.\n'
                'Net Fark = Depoda Sayılan Fiziki Miktar - Teorik Olması Gereken Stok.',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800),
              ),
            ),
            pw.SizedBox(height: 14),

            // FORMÜLLÜ HAMMADDE DENETİM TABLOSU (User Requirement #2)
            if (rawMaterialRows.isNotEmpty) ...[
              pw.Text('HAMMADDE BAZINDA DÖNEM MUTABAKAT FORMÜLÜ',
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
              pw.Text('Formül: Önceki Stok + Mal Kabul - Üretim Sarfiyatı = Teorik Stok vs Reel Sayım',
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
              pw.SizedBox(height: 6),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.blue100),
                    children: [
                      _cell('HAMMADDE TANIMI', isHeader: true),
                      _cell('ÖNCEKİ STOK', isHeader: true),
                      _cell('MAL KABUL (+)', isHeader: true),
                      _cell('SARFİYAT (-)', isHeader: true),
                      _cell('TEORİK STOK', isHeader: true),
                      _cell('REEL SAYIM', isHeader: true),
                      _cell('NET FARK', isHeader: true),
                    ],
                  ),
                  ...rawMaterialRows.map((r) {
                    final diff = r['diff'] as double;
                    return pw.TableRow(
                      children: [
                        _cell(r['name'] as String),
                        _cell(Formatters.formatKg(r['start'] as double)),
                        _cell(Formatters.formatKg(r['receipt'] as double)),
                        _cell(Formatters.formatKg(r['consumed'] as double)),
                        _cell(Formatters.formatKg(r['theoretical'] as double)),
                        _cell(Formatters.formatKg(r['counted'] as double)),
                        _cell('${diff > 0 ? "+" : ""}${Formatters.formatKg(diff)}'),
                      ],
                    );
                  }),
                ],
              ),
              pw.SizedBox(height: 14),
            ],

            // DÖNEM İÇİ KANTAR VE MAL KABUL HAREKETLERİ (User Requirement #2)
            if (receiptLogs.isNotEmpty) ...[
              pw.Text('İKİ SAYIM ARASINDA YAPILAN MAL KABUL GİRİŞLERİ (${receiptLogs.length} Adet - Toplam ${Formatters.formatKg(totalReceiptKg)})',
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900)),
              pw.SizedBox(height: 6),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.teal50),
                    children: [
                      _cell('TARİH / SAAT', isHeader: true),
                      _cell('TEDARİKÇİ', isHeader: true),
                      _cell('HAMMADDE', isHeader: true),
                      _cell('İRSALİYE / FİŞ', isHeader: true),
                      _cell('PLAKA', isHeader: true),
                      _cell('GİRİŞ (KG)', isHeader: true),
                    ],
                  ),
                  ...receiptLogs.map((l) {
                    final p = l.payload;
                    final matId = p['material_id'] as String? ?? '';
                    final mat = rawMaterials.where((m) => m.materialId == matId).firstOrNull;
                    final matName = p['material_name'] as String? ?? mat?.name ?? matId;
                    final sup = p['supplier_name'] as String? ?? '-';
                    final inv = p['invoice_no'] as String? ?? '-';
                    final plate = p['plate_number'] as String? ?? '-';
                    final netKg = (p['net_kg'] as num?)?.toDouble() ?? 0.0;

                    return pw.TableRow(
                      children: [
                        _cell(Formatters.formatDateTime(l.timestamp)),
                        _cell(sup),
                        _cell(matName),
                        _cell(inv),
                        _cell(plate),
                        _cell(Formatters.formatKg(netKg)),
                      ],
                    );
                  }),
                ],
              ),
              pw.SizedBox(height: 14),
            ],

            if (workOrders.isNotEmpty) ...[
              pw.Text('İKİ SAYIM ARASINDA ÜRETİLEN İŞ EMİRLERİ VE MAMUL LOTLARI (${lots.length} Lot)',
                  style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
              pw.SizedBox(height: 6),
              ...workOrders.map((wo) {
                final matchingOrder = orders.where((o) => o.orderId == wo.orderId).firstOrNull;
                final woLots = lots.where((l) => l.workOrderId == wo.workOrderId).toList();

                return pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 12),
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey50,
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    border: pw.Border.all(color: PdfColors.grey300),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      // İş Emri Üst Bilgisi
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('İş Emri: ${wo.workOrderId} | Müşteri: ${wo.customerName} | Ürün: ${wo.recipeName}',
                              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                          pw.Text('Hedef: ${Formatters.formatKg(wo.assignedTargetKg)} | Üretilen: ${Formatters.formatKg(wo.currentProducedKg)}',
                              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                        ],
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Sipariş No: ${wo.orderId} | '
                        'Sipariş Tarihi: ${matchingOrder != null ? Formatters.formatDate(matchingOrder.createdAt) : "-"} | '
                        'Teslim Tarihi: ${matchingOrder != null ? Formatters.formatDate(matchingOrder.dueDate) : "-"} | '
                        'Hat / Operatör: ${wo.lineId} / ${wo.assignedOperator}',
                        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                      ),
                      pw.SizedBox(height: 6),

                      // Bu iş emrinde basılan lotlar
                      if (woLots.isEmpty)
                        pw.Text('Bu iş emrine ait kayıtlı lot bulunmamaktadır.', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600))
                      else
                        pw.Table(
                          border: pw.TableBorder.all(color: PdfColors.grey200),
                          children: [
                            pw.TableRow(
                              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                              children: [
                                _cell('LOT NO', isHeader: true),
                                _cell('NET KG', isHeader: true),
                                _cell('AMBALAJ', isHeader: true),
                                _cell('ÜRETİM TARİHİ', isHeader: true),
                                _cell('OPERATÖR', isHeader: true),
                                _cell('SEVK DURUMU & İRSALİYE', isHeader: true),
                              ],
                            ),
                            ...woLots.map((l) {
                              final matchingShip = shipments.where((s) => s.shipmentId == l.shipmentId).firstOrNull;
                              final isShipped = l.status == 'SHIPPED';
                              final statusDesc = isShipped
                                  ? 'Sevk Edildi (İrs: ${l.shipmentId ?? "-"}${matchingShip != null ? " - ${Formatters.formatDate(matchingShip.shipmentDate)}" : ""})'
                                  : 'Mamul Depoda Hazır';

                              return pw.TableRow(
                                children: [
                                  _cell(l.lotNumber),
                                  _cell(Formatters.formatKg(l.netWeightKg)),
                                  _cell(l.packageType),
                                  _cell(Formatters.formatDateTime(l.createdAt)),
                                  _cell(l.operatorName),
                                  _cell(statusDesc),
                                ],
                              );
                            }),
                          ],
                        ),
                    ],
                  ),
                );
              }),
              pw.SizedBox(height: 14),
            ],

            // İmza Alanı
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  children: [
                    pw.Text('Sayımı Yapan Personel', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 30),
                    pw.Text(count.countedBy, style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('Depo Sorumlusu', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 30),
                    pw.Text('İmza / Kaşe', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('Fabrika / Üretim Müdürü', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 30),
                    pw.Text('Onay / İmza', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  /// 8. Detaylı İş Emri ve Üretim İzlenebilirlik Raporu PDF Çıktısı (Patron Raporu)
  static Future<Uint8List> generateDetailedWorkOrderReportPdf({
    required List<WorkOrderModel> workOrders,
    required List<LotModel> lots,
    required List<OrderModel> orders,
    required List<ShipmentModel> shipments,
    String customerFilter = 'Tümü',
    DateTimeRange? dateRange,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    final filteredWo = workOrders.where((w) {
      final matchesCustomer = customerFilter == 'Tümü' || w.customerName == customerFilter;
      final matchesDate = dateRange == null ||
          (w.startTime != null &&
              !w.startTime!.isBefore(dateRange.start) &&
              !w.startTime!.isAfter(dateRange.end.add(const Duration(days: 1))));
      return matchesCustomer && matchesDate;
    }).toList();

    final totalTarget = filteredWo.fold<double>(0.0, (s, w) => s + w.assignedTargetKg);
    final totalProduced = filteredWo.fold<double>(0.0, (s, w) => s + w.currentProducedKg);
    final totalWaste = filteredWo.fold<double>(0.0, (s, w) => s + w.currentWasteKg);

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            // Header
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('EKMEN POLİMER & GRANÜL COMPOUND',
                        style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    pw.Text('İŞ EMRİ, ÜRETİM VE LOT İZLENEBİLİRLİK DENETİM RAPORU',
                        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                    pw.Text('Rapor Tarihi: ${Formatters.formatDateTime(DateTime.now())} | Filtre: $customerFilter',
                        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.blue50,
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    border: pw.Border.all(color: PdfColors.blue800),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Toplam İş Emri: ${filteredWo.length} Adet', style: const pw.TextStyle(fontSize: 9)),
                      pw.Text('Toplam Hedef: ${Formatters.formatKg(totalTarget)}', style: const pw.TextStyle(fontSize: 9)),
                      pw.Text('Toplam Üretilen: ${Formatters.formatKg(totalProduced)}',
                          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                      pw.Text('Toplam Fire: ${Formatters.formatKg(totalWaste)}',
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.red800)),
                    ],
                  ),
                ),
              ],
            ),
            pw.Divider(thickness: 1.5, color: PdfColors.blue900),
            pw.SizedBox(height: 12),

            // İş Emirleri Listesi
            ...filteredWo.map((wo) {
              final matchingOrder = orders.where((o) => o.orderId == wo.orderId).firstOrNull;
              final woLots = lots.where((l) => l.workOrderId == wo.workOrderId).toList();

              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 14),
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey50,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('İş Emri: ${wo.workOrderId} • Müşteri: ${wo.customerName}',
                            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                        pw.Text('Hedef: ${Formatters.formatKg(wo.assignedTargetKg)} • Gerçekleşen: ${Formatters.formatKg(wo.currentProducedKg)}',
                            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                      ],
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Reçete: ${wo.recipeName} | Sipariş No: ${wo.orderId} | '
                      'Sipariş Tarihi: ${matchingOrder != null ? Formatters.formatDate(matchingOrder.createdAt) : "-"} | '
                      'Teslim Tarihi: ${matchingOrder != null ? Formatters.formatDate(matchingOrder.dueDate) : "-"} | '
                      'Hat / Operatör: ${wo.lineId} / ${wo.assignedOperator} | Durum: ${wo.status}',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                    ),
                    pw.SizedBox(height: 8),

                    if (woLots.isEmpty)
                      pw.Text('Kayıtlı lot üretimi bulunmuyor.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600))
                    else
                      pw.Table(
                        border: pw.TableBorder.all(color: PdfColors.grey200),
                        children: [
                          pw.TableRow(
                            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                            children: [
                              _cell('LOT NO', isHeader: true),
                              _cell('NET KG', isHeader: true),
                              _cell('AMBALAJ', isHeader: true),
                              _cell('ÜRETİM TARİHİ', isHeader: true),
                              _cell('OPERATÖR', isHeader: true),
                              _cell('SEVK DURUMU & SEVK TARİHİ', isHeader: true),
                            ],
                          ),
                          ...woLots.map((l) {
                            final matchingShip = shipments.where((s) => s.shipmentId == l.shipmentId).firstOrNull;
                            final isShipped = l.status == 'SHIPPED';
                            final statusStr = isShipped
                                ? 'Sevk Edildi (İrs: ${l.shipmentId ?? "-"}${matchingShip != null ? " - ${Formatters.formatDate(matchingShip.shipmentDate)}" : ""})'
                                : 'Mamul Depoda Hazır';

                            return pw.TableRow(
                              children: [
                                _cell(l.lotNumber),
                                _cell(Formatters.formatKg(l.netWeightKg)),
                                _cell(l.packageType),
                                _cell(Formatters.formatDateTime(l.createdAt)),
                                _cell(l.operatorName),
                                _cell(statusStr),
                              ],
                            );
                          }),
                        ],
                      ),
                  ],
                ),
              );
            }),
          ];
        },
      ),
    );

    return pdf.save();
  }

  /// 9. Güncel Mamul Depo Stoğu PDF Çıktısı
  static Future<Uint8List> generateWarehouseStockPdf({
    required List<LotModel> lots,
    String customerFilter = 'Tümü',
    DateTimeRange? dateRange,
    List<RecipeModel>? recipes,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    final filteredLots = lots.where((l) {
      final matchesCustomer = customerFilter == 'Tümü' || l.orderId.contains(customerFilter);
      final matchesDate = dateRange == null ||
          (!l.createdAt.isBefore(dateRange.start) &&
              !l.createdAt.isAfter(dateRange.end.add(const Duration(days: 1))));
      return matchesCustomer && matchesDate;
    }).toList();

    final totalKg = filteredLots.fold<double>(0.0, (s, l) => s + l.netWeightKg);

    String resolveProductName(LotModel l) {
      if (recipes != null && recipes.isNotEmpty) {
        final r = recipes.where((rc) => rc.recipeId == l.recipeId).firstOrNull;
        if (r != null && r.name.trim().isNotEmpty) {
          return r.name.trim();
        }
      }
      if (l.recipeName.trim().isNotEmpty && l.recipeName != 'Granül Compound') {
        return l.recipeName.trim();
      }
      return l.recipeId;
    }

    final productSummary = <String, ({int count, double totalKg})>{};
    for (final l in filteredLots) {
      final key = resolveProductName(l);
      final current = productSummary[key] ?? (count: 0, totalKg: 0.0);
      productSummary[key] = (count: current.count + 1, totalKg: current.totalKg + l.netWeightKg);
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text('EKMEN POLİMER & GRANÜL COMPOUND',
                      style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  pw.Text('GÜNCEL MAMUL DEPO STOK RAPORU (SEVK BEKLEYENLER)',
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                  pw.Text('Rapor Tarihi: ${Formatters.formatDateTime(DateTime.now())}',
                      style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                ]),
                pw.Text('Toplam Depo: ${Formatters.formatKg(totalKg)}',
                    style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
              ],
            ),
            pw.Divider(thickness: 1.5, color: PdfColors.blue900),
            pw.SizedBox(height: 12),

            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('LOT NO', isHeader: true),
                    _cell('SİPARİŞ NO', isHeader: true),
                    _cell('ÜRÜN / REÇETE', isHeader: true),
                    _cell('AMBALAJ', isHeader: true),
                    _cell('NET KG', isHeader: true),
                    _cell('ÜRETİM TARİHİ', isHeader: true),
                    _cell('OPERATÖR', isHeader: true),
                  ],
                ),
                ...filteredLots.map((l) => pw.TableRow(
                  children: [
                    _cell(l.lotNumber),
                    _cell(l.orderId),
                    _cell(resolveProductName(l)),
                    _cell(l.packageType),
                    _cell(Formatters.formatKg(l.netWeightKg)),
                    _cell(Formatters.formatDateTime(l.createdAt)),
                    _cell(l.operatorName),
                  ],
                )),
              ],
            ),
            pw.SizedBox(height: 16),

            // Mamul Bazında Dağılım ve Toplamlar
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfColors.blue50,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                border: pw.Border.all(color: PdfColors.blue800),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('MAMUL / ÜRÜN BAZINDA DAĞILIM VE TOPLAMLAR',
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  pw.SizedBox(height: 6),
                  pw.Table(
                    border: pw.TableBorder.all(color: PdfColors.blue200),
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.blue100),
                        children: [
                          _cell('MAMUL / ÜRÜN TANIMI', isHeader: true),
                          _cell('LOT ADEDİ', isHeader: true),
                          _cell('TOPLAM NET MİKTAR', isHeader: true),
                        ],
                      ),
                      ...productSummary.entries.map((e) => pw.TableRow(
                        children: [
                          _cell(e.key),
                          _cell('${e.value.count} Adet Lot'),
                          _cell(Formatters.formatKg(e.value.totalKg)),
                        ],
                      )),
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                        children: [
                          _cell('GENEL TOPLAM', isHeader: true),
                          _cell('${filteredLots.length} Adet Lot', isHeader: true),
                          _cell(Formatters.formatKg(totalKg), isHeader: true),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  /// 10. Geçmiş Sevk Edilen Mamuller PDF Çıktısı
  static Future<Uint8List> generateShippedLotsPdf({
    required List<LotModel> lots,
    String customerFilter = 'Tümü',
    DateTimeRange? dateRange,
    List<RecipeModel>? recipes,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    final filteredLots = lots.where((l) {
      final matchesCustomer = customerFilter == 'Tümü' || l.orderId.contains(customerFilter);
      final matchesDate = dateRange == null ||
          (!l.createdAt.isBefore(dateRange.start) &&
              !l.createdAt.isAfter(dateRange.end.add(const Duration(days: 1))));
      return matchesCustomer && matchesDate;
    }).toList();

    final totalKg = filteredLots.fold<double>(0.0, (s, l) => s + l.netWeightKg);

    String resolveProductName(LotModel l) {
      if (recipes != null && recipes.isNotEmpty) {
        final r = recipes.where((rc) => rc.recipeId == l.recipeId).firstOrNull;
        if (r != null && r.name.trim().isNotEmpty) {
          return r.name.trim();
        }
      }
      if (l.recipeName.trim().isNotEmpty && l.recipeName != 'Granül Compound') {
        return l.recipeName.trim();
      }
      return l.recipeId;
    }

    final productSummary = <String, ({int count, double totalKg})>{};
    for (final l in filteredLots) {
      final key = resolveProductName(l);
      final current = productSummary[key] ?? (count: 0, totalKg: 0.0);
      productSummary[key] = (count: current.count + 1, totalKg: current.totalKg + l.netWeightKg);
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text('EKMEN POLİMER & GRANÜL COMPOUND',
                      style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  pw.Text('GEÇMİŞ SEVK EDİLEN MAMULLER LİSTESİ',
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                  pw.Text('Rapor Tarihi: ${Formatters.formatDateTime(DateTime.now())}',
                      style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                ]),
                pw.Text('Toplam Sevk: ${Formatters.formatKg(totalKg)}',
                    style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
              ],
            ),
            pw.Divider(thickness: 1.5, color: PdfColors.blue900),
            pw.SizedBox(height: 12),

            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('LOT NO', isHeader: true),
                    _cell('İRSALİYE NO', isHeader: true),
                    _cell('SİPARİŞ NO', isHeader: true),
                    _cell('ÜRÜN / REÇETE', isHeader: true),
                    _cell('AMBALAJ', isHeader: true),
                    _cell('NET KG', isHeader: true),
                    _cell('ÜRETİM TARİHİ', isHeader: true),
                  ],
                ),
                ...filteredLots.map((l) => pw.TableRow(
                  children: [
                    _cell(l.lotNumber),
                    _cell(l.shipmentId ?? '-'),
                    _cell(l.orderId),
                    _cell(resolveProductName(l)),
                    _cell(l.packageType),
                    _cell(Formatters.formatKg(l.netWeightKg)),
                    _cell(Formatters.formatDateTime(l.createdAt)),
                  ],
                )),
              ],
            ),
            pw.SizedBox(height: 16),

            // Mamul Bazında Dağılım ve Toplamlar
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: PdfColors.blue50,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                border: pw.Border.all(color: PdfColors.blue800),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('MAMUL / ÜRÜN BAZINDA DAĞILIM VE TOPLAMLAR',
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  pw.SizedBox(height: 6),
                  pw.Table(
                    border: pw.TableBorder.all(color: PdfColors.blue200),
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.blue100),
                        children: [
                          _cell('MAMUL / ÜRÜN TANIMI', isHeader: true),
                          _cell('LOT ADEDİ', isHeader: true),
                          _cell('TOPLAM NET MİKTAR', isHeader: true),
                        ],
                      ),
                      ...productSummary.entries.map((e) => pw.TableRow(
                        children: [
                          _cell(e.key),
                          _cell('${e.value.count} Adet Lot'),
                          _cell(Formatters.formatKg(e.value.totalKg)),
                        ],
                      )),
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                        children: [
                          _cell('GENEL TOPLAM', isHeader: true),
                          _cell('${filteredLots.length} Adet Lot', isHeader: true),
                          _cell(Formatters.formatKg(totalKg), isHeader: true),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  /// 11. Hammadde Mal Kabul & Kantar Geçmişi PDF Çıktısı
  static Future<Uint8List> generateGoodsReceiptHistoryPdf({
    required List<AuditLogModel> logs,
    required List<RawMaterialModel> materials,
    String supplierFilter = 'Tümü',
    DateTimeRange? dateRange,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    final filteredLogs = logs.where((l) {
      final p = l.payload;
      final supName = p['supplier_name'] as String? ?? '';
      final matchesSup = supplierFilter == 'Tümü' || supName == supplierFilter;
      final matchesDate = dateRange == null ||
          (!l.timestamp.isBefore(dateRange.start) &&
              !l.timestamp.isAfter(dateRange.end.add(const Duration(days: 1))));
      return matchesSup && matchesDate;
    }).toList();

    double totalKg = 0;
    for (final l in filteredLogs) {
      totalKg += (l.payload['net_kg'] as num?)?.toDouble() ?? 0.0;
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text('EKMEN POLİMER & GRANÜL COMPOUND',
                      style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  pw.Text('HAMMADDE MAL KABUL & KANTAR GEÇMİŞİ RAPORU',
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                  pw.Text('Rapor Tarihi: ${Formatters.formatDateTime(DateTime.now())} | Tedarikçi: $supplierFilter',
                      style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                ]),
                pw.Text('Toplam Giriş: ${Formatters.formatKg(totalKg)}',
                    style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
              ],
            ),
            pw.Divider(thickness: 1.5, color: PdfColors.blue900),
            pw.SizedBox(height: 12),

            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('TARİH', isHeader: true),
                    _cell('HAMMADDE', isHeader: true),
                    _cell('TEDARİKÇİ', isHeader: true),
                    _cell('FİŞ / İRSALİYE', isHeader: true),
                    _cell('PLAKA', isHeader: true),
                    _cell('NET KG', isHeader: true),
                    _cell('BİRİM FİYAT', isHeader: true),
                  ],
                ),
                ...filteredLogs.map((l) {
                  final p = l.payload;
                  final matId = p['material_id'] as String? ?? l.entityId;
                  final mat = materials.where((m) => m.materialId == matId).firstOrNull;
                  final matName = p['material_name'] as String? ?? mat?.name ?? matId;
                  final supName = p['supplier_name'] as String? ?? '-';
                  final invNo = p['invoice_no'] as String? ?? '-';
                  final plate = p['plate_number'] as String? ?? '-';
                  final netKg = (p['net_kg'] as num?)?.toDouble() ?? 0.0;
                  final unitPrice = (p['unit_price'] as num?)?.toDouble() ?? 0.0;
                  final currency = p['currency'] as String? ?? 'USD';

                  return pw.TableRow(
                    children: [
                      _cell(Formatters.formatDateTime(l.timestamp)),
                      _cell(matName),
                      _cell(supName),
                      _cell(invNo),
                      _cell(plate),
                      _cell(Formatters.formatKg(netKg)),
                      _cell(Formatters.formatCurrency(unitPrice, symbol: currency)),
                    ],
                  );
                }),
              ],
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  /// 12. Üretim Hattı İçin Matbu İş Emri & İmalat Formu (Resmi Fabrika Şablonu - FR-UR-01)
  static Future<Uint8List> generateWorkOrderHardCopyPdf({
    WorkOrderModel? workOrder,
    RecipeModel? recipe,
    OrderModel? order,
    OrderItemModel? orderItem,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    // Logo yükleme
    pw.MemoryImage? logoImage;
    try {
      final bytes = await rootBundle.load('assets/images/logo.png');
      final u8 = bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
      if (u8.isNotEmpty) {
        logoImage = pw.MemoryImage(u8);
      }
    } catch (_) {}

    final redColor = PdfColor.fromHex('#C52828');
    final darkHeaderColor = PdfColor.fromHex('#1E293B');
    final borderColor = PdfColor.fromHex('#CBD5E1');
    final lightBg = PdfColor.fromHex('#F8FAFC');

    // Değerlerin tespiti (Hem WorkOrderModel hem OrderModel/OrderItemModel ile uyumlu)
    final woId = workOrder?.workOrderId ?? 'IE-${order?.orderId ?? DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    final ordId = order?.orderId ?? workOrder?.orderId ?? '-';
    final custName = order?.customerName.isNotEmpty == true
        ? order!.customerName
        : (workOrder?.customerName.isNotEmpty == true ? workOrder!.customerName : 'Standart / Genel Şablon');
    final recName = orderItem?.displayDescription ?? workOrder?.recipeName ?? recipe?.name ?? order?.recipeName ?? 'PVC COMPOUND';
    final recId = orderItem?.recipeId ?? workOrder?.recipeId ?? recipe?.recipeId ?? order?.recipeId ?? '-';
    final lineId = workOrder?.lineId.isNotEmpty == true ? workOrder!.lineId : 'ext1';
    final operatorName = workOrder?.assignedOperator.isNotEmpty == true ? workOrder!.assignedOperator : 'OGUZHAN EKMEN';
    final targetKg = orderItem?.targetAmountKg ?? workOrder?.assignedTargetKg ?? order?.targetAmountKg ?? 1000.0;
    final startDate = workOrder?.startTime ?? order?.createdAt ?? DateTime.now();
    final dueDate = order?.dueDate ?? workOrder?.endTime;

    // Reçete bileşenleri
    final effectiveRecipe = recipe ??
        (recId.isNotEmpty
            ? DatabaseService.instance.recipes.where((r) => r.recipeId == recId).firstOrNull
            : null);
    final totalBatchKg = (effectiveRecipe != null && effectiveRecipe.totalBatchKg > 0)
        ? effectiveRecipe.totalBatchKg
        : 100.0;

    pdf.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // ÜST HEADER: Sol Logo, Sağ Başlık
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (logoImage != null)
                    pw.Image(logoImage, width: 140)
                  else
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('EKMEN',
                            style: pw.TextStyle(
                                fontSize: 20,
                                fontWeight: pw.FontWeight.bold,
                                color: redColor,
                                letterSpacing: 1.5)),
                        pw.Text('PVC COMPOUNDS',
                            style: pw.TextStyle(
                                fontSize: 8,
                                fontWeight: pw.FontWeight.bold,
                                color: darkHeaderColor,
                                letterSpacing: 1.2)),
                      ],
                    ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('ÜRETİM İŞ EMRİ',
                          style: pw.TextStyle(
                              fontSize: 15,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.black)),
                      pw.SizedBox(height: 2),
                      pw.Text('ÜRETİM VE PROSES KONTROL KAYDI',
                          style: const pw.TextStyle(
                              fontSize: 7.5,
                              color: PdfColors.grey700,
                              letterSpacing: 0.8)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 8),

              // Kırmızı Ayırıcı Çizgi
              pw.Container(height: 2.2, color: redColor),
              pw.SizedBox(height: 12),

              // 01 | İŞ EMRİ VE İZLENEBİLİRLİK
              pw.Text('01 | İŞ EMRİ VE İZLENEBİLİRLİK',
                  style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: redColor)),
              pw.SizedBox(height: 4),

              // 6 Hücreli Bilgi Tablosu (2 satır x 3 sütun)
              pw.Table(
                border: pw.TableBorder.all(color: borderColor, width: 0.6),
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: lightBg),
                    children: [
                      _buildInfoCell('İş emri / Sipariş', '$woId / $ordId'),
                      _buildInfoCell('Tarih / Termin',
                          '${Formatters.formatDateTime(startDate)} / ${dueDate != null ? Formatters.formatDate(dueDate) : "-"}'),
                      _buildInfoCell('Ürün / Reçete', '$recName / $recId'),
                    ],
                  ),
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: lightBg),
                    children: [
                      _buildInfoCell('Müşteri', custName),
                      _buildInfoCell('Hat / Sorumlu operatör', '$lineId / $operatorName'),
                      _buildInfoCell('Hedef üretim', '${Formatters.formatNumber(targetKg)} kg'),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 6),

              // 4 Sütunlu Operatör İzlenebilirlik Alanı
              pw.Table(
                border: pw.TableBorder.all(color: borderColor, width: 0.6),
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: darkHeaderColor),
                    children: [
                      _buildHeaderCell('Üretim lot no'),
                      _buildHeaderCell('Reçete revizyonu'),
                      _buildHeaderCell('Vardiya / Başlangıç'),
                      _buildHeaderCell('Bitiş / İş emri durumu'),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      _buildFillableCell(),
                      _buildFillableCell(),
                      _buildFillableCell(),
                      _buildFillableCell(),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 14),

              // 02 | HAMMADDE REÇETESİ VE TARTIM DOĞRULAMASI
              pw.Text('02 | HAMMADDE REÇETESİ VE TARTIM DOĞRULAMASI',
                  style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: redColor)),
              pw.SizedBox(height: 4),

              // Hammadde Tablosu
              pw.Table(
                border: pw.TableBorder.all(color: borderColor, width: 0.6),
                columnWidths: const {
                  0: pw.FlexColumnWidth(2.6), // Hammadde
                  1: pw.FlexColumnWidth(1.0), // Oran
                  2: pw.FlexColumnWidth(1.3), // 1 Batch
                  3: pw.FlexColumnWidth(1.4), // Toplam (kg)
                  4: pw.FlexColumnWidth(1.8), // Hammadde Lot No
                  5: pw.FlexColumnWidth(1.2), // Tartım / Onay
                },
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: darkHeaderColor),
                    children: [
                      _buildHeaderCell('HAMMADDE', align: pw.TextAlign.left),
                      _buildHeaderCell('ORAN', align: pw.TextAlign.center),
                      _buildHeaderCell('1 BATCH (KG)', align: pw.TextAlign.right),
                      _buildHeaderCell('TOPLAM (KG)', align: pw.TextAlign.right),
                      _buildHeaderCell('HAMMADDE LOT NO', align: pw.TextAlign.center),
                      _buildHeaderCell('TARTIM / ONAY', align: pw.TextAlign.center),
                    ],
                  ),
                  if (effectiveRecipe != null && effectiveRecipe.items.isNotEmpty) ...[
                    ...effectiveRecipe.items.map((it) {
                      final ratioPct = (it.amountKg / totalBatchKg) * 100.0;
                      final totalReqKg = targetKg * (it.amountKg / totalBatchKg);
                      return pw.TableRow(
                        children: [
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
                            child: pw.Text(_sanitizePdfText(it.name),
                                style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4.5),
                            child: pw.Text('%${ratioPct.toStringAsFixed(ratioPct % 1 == 0 ? 1 : 2).replaceAll('.', ',')}',
                                style: const pw.TextStyle(fontSize: 8),
                                textAlign: pw.TextAlign.center),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
                            child: pw.Text(it.amountKg.toStringAsFixed(2).replaceAll('.', ','),
                                style: const pw.TextStyle(fontSize: 8),
                                textAlign: pw.TextAlign.right),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
                            child: pw.Text(totalReqKg.toStringAsFixed(3).replaceAll('.', ','),
                                style: const pw.TextStyle(fontSize: 8),
                                textAlign: pw.TextAlign.right),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4.5),
                            child: pw.Text('___________',
                                style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey500),
                                textAlign: pw.TextAlign.center),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4.5),
                            child: pw.Text('[ ]',
                                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                                textAlign: pw.TextAlign.center),
                          ),
                        ],
                      );
                    }),
                    // TOPLAM SATIRI
                    pw.TableRow(
                      decoration: const pw.BoxDecoration(color: PdfColors.white),
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                          child: pw.Text('TOPLAM',
                              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                          child: pw.Text('%100,0',
                              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                              textAlign: pw.TextAlign.center),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                          child: pw.Text(totalBatchKg.toStringAsFixed(1).replaceAll('.', ','),
                              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                              textAlign: pw.TextAlign.right),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                          child: pw.Text(Formatters.formatNumber(targetKg),
                              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                              textAlign: pw.TextAlign.right),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                          child: pw.Text('-',
                              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                              textAlign: pw.TextAlign.center),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                          child: pw.Text('[ ]',
                              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                              textAlign: pw.TextAlign.center),
                        ),
                      ],
                    ),
                  ] else ...[
                    pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text('Standart granül compound formülasyonu uygulanacaktır.',
                              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                        ),
                        _emptyCell(),
                        _emptyCell(),
                        _emptyCell(),
                        _emptyCell(),
                        _emptyCell(),
                      ],
                    ),
                  ],
                ],
              ),
              pw.SizedBox(height: 4),

              // Reçete Alt Notu
              pw.Text(
                'Not: Oran ve miktarlar kaynak iş emrinden aktarılmıştır; üretime geçmeden önce onaylı reçete ve hesaplamalarla karşılaştırılmalıdır.',
                style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
              ),
              pw.SizedBox(height: 14),

              // 03 | ÜRETİM SONUÇLARI
              pw.Text('03 | ÜRETİM SONUÇLARI',
                  style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: redColor)),
              pw.SizedBox(height: 4),

              // Üretim Sonuçları Tablosu
              pw.Table(
                border: pw.TableBorder.all(color: borderColor, width: 0.6),
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(color: darkHeaderColor),
                    children: [
                      _buildHeaderCell('Üretilen (kg)'),
                      _buildHeaderCell('Fire (kg)'),
                      _buildHeaderCell('Net üretim (kg)'),
                      _buildHeaderCell('Mamul lot no'),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      _buildFillableCell(),
                      _buildFillableCell(),
                      _buildFillableCell(),
                      _buildFillableCell(),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 8),

              // Üretim Bitiş Saati ve Ambalaj Adedi Satırı
              pw.Row(
                children: [
                  pw.Text('Üretim bitiş saati: ',
                      style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                  pw.Text('__________', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600)),
                  pw.SizedBox(width: 36),
                  pw.Text('Ambalaj / big-bag adedi: ',
                      style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800)),
                  pw.Text('__________', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600)),
                ],
              ),
              pw.Spacer(),

              // FOOTER: Sol Ekmen Plastik, Sağ Doküman Kodu
              pw.Container(height: 0.6, color: borderColor),
              pw.SizedBox(height: 4),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('EKMEN PLASTİK | PVC COMPOUNDS',
                      style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
                  pw.Text('FR-UR-01 | Rev: 00 (Taslak) | Sayfa 1',
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  // İş Emri Şablonu İçin Yardımcı Hücre Üreticiler
  static pw.Widget _buildInfoCell(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700)),
          pw.SizedBox(height: 1.5),
          pw.Text(_sanitizePdfText(value),
              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
        ],
      ),
    );
  }

  static pw.Widget _buildHeaderCell(String title, {pw.TextAlign align = pw.TextAlign.center}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
      child: pw.Text(
        title,
        style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
        textAlign: align,
      ),
    );
  }

  static pw.Widget _buildFillableCell() {
    return pw.Container(
      height: 26,
      alignment: pw.Alignment.bottomCenter,
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Text('___________',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey400)),
    );
  }

  static pw.Widget _emptyCell() {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text('', style: const pw.TextStyle(fontSize: 8)),
    );
  }

  /// 13. Kurumsal Hammadde İhtiyaç & Reçete Analiz Raporu PDF (Teklif & Sipariş Kalemleri İçin)
  static Future<Uint8List> generateMaterialRequirementsPdf({
    required String title,
    required String documentNo,
    required String customerName,
    DateTime? date,
    required List<OrderItemModel> items,
    required DatabaseService db,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    pw.MemoryImage? logoImage;
    try {
      final bytes = await rootBundle.load('assets/images/logo.png');
      final u8 = bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
      if (u8.isNotEmpty) {
        logoImage = pw.MemoryImage(u8);
      }
    } catch (_) {}

    final redColor = PdfColor.fromHex('#C52828');
    final darkHeaderColor = PdfColor.fromHex('#1E293B');
    final borderColor = PdfColor.fromHex('#CBD5E1');
    final lightBg = PdfColor.fromHex('#F8FAFC');

    final docDate = date ?? DateTime.now();
    final totalTargetKg = items.fold(0.0, (s, i) => s + i.targetAmountKg);

    // 1. Konsolide Hammadde İhtiyaçlarının Hesaplanması
    final Map<String, double> consolidatedRequirements = {};
    final Map<String, String> materialNames = {};
    final Map<String, String> materialCategories = {};

    for (final it in items) {
      final recipe = db.recipes.where((r) => r.recipeId == it.recipeId).firstOrNull;
      if (recipe == null || recipe.items.isEmpty) continue;
      final totalBatch = recipe.totalBatchKg > 0 ? recipe.totalBatchKg : 100.0;

      for (final matItem in recipe.items) {
        final reqKg = it.targetAmountKg * (matItem.amountKg / totalBatch);
        consolidatedRequirements[matItem.materialId] = (consolidatedRequirements[matItem.materialId] ?? 0.0) + reqKg;
        materialNames[matItem.materialId] = matItem.name;

        if (!materialCategories.containsKey(matItem.materialId)) {
          final rawMat = db.rawMaterials.where((m) => m.materialId == matItem.materialId).firstOrNull;
          materialCategories[matItem.materialId] = rawMat?.category ?? 'HAMMADDE';
        }
      }
    }

    // Sıralama (En yüksek ihtiyaçtan aza doğru)
    final sortedMatIds = consolidatedRequirements.keys.toList()
      ..sort((a, b) => (consolidatedRequirements[b] ?? 0).compareTo(consolidatedRequirements[a] ?? 0));

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        header: (pw.Context context) {
          return pw.Column(
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (logoImage != null)
                    pw.Image(logoImage, width: 140)
                  else
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('EKMEN',
                            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: redColor, letterSpacing: 1.5)),
                        pw.Text('PVC COMPOUNDS',
                            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: darkHeaderColor, letterSpacing: 1.2)),
                      ],
                    ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('HAMMADDE İHTİYAÇ LİSTESİ',
                          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                      pw.SizedBox(height: 2),
                      pw.Text('PLANLAMA VE SATINALMA ANALİZ RAPORU',
                          style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700, letterSpacing: 0.8)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Container(height: 2.2, color: redColor),
              pw.SizedBox(height: 10),
            ],
          );
        },
        footer: (pw.Context context) {
          return pw.Column(
            children: [
              pw.SizedBox(height: 6),
              pw.Container(height: 0.6, color: borderColor),
              pw.SizedBox(height: 4),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('EKMEN PLASTİK | PVC COMPOUNDS',
                      style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
                  pw.Text('FR-PL-02 | Sayfa ${context.pageNumber} / ${context.pagesCount}',
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                ],
              ),
            ],
          );
        },
        build: (pw.Context context) {
          return [
            // 01 | BELGE VE MÜŞTERİ BİLGİLERİ
            pw.Text('01 | BELGE VE MÜŞTERİ BİLGİLERİ',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: redColor)),
            pw.SizedBox(height: 4),
            pw.Table(
              border: pw.TableBorder.all(color: borderColor, width: 0.6),
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightBg),
                  children: [
                    _buildInfoCell('Referans / Belge No', documentNo),
                    _buildInfoCell('Tarih', Formatters.formatDateTime(docDate)),
                    _buildInfoCell('Müşteri (Cari)', customerName.isNotEmpty ? customerName : 'Standart / Genel'),
                  ],
                ),
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightBg),
                  children: [
                    _buildInfoCell('Kapsam', '$title (${items.length} Kalem)'),
                    _buildInfoCell('Toplam Üretim Miktarı', '${Formatters.formatNumber(totalTargetKg)} kg (${Formatters.formatTon(totalTargetKg)})'),
                    _buildInfoCell('Rapor Türü', 'Kaynak Reçete Oranlarına Göre Hammadde Dağılımı'),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 14),

            // 02 | SEÇİLEN ÜRÜN KALEMLERİ
            pw.Text('02 | SEÇİLEN ÜRÜN KALEMLERİ',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: redColor)),
            pw.SizedBox(height: 4),
            pw.Table(
              border: pw.TableBorder.all(color: borderColor, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(25),
                1: pw.FlexColumnWidth(3.0),
                2: pw.FlexColumnWidth(1.5),
                3: pw.FlexColumnWidth(1.2),
                4: pw.FlexColumnWidth(1.2),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: darkHeaderColor),
                  children: [
                    _buildHeaderCell('No'),
                    _buildHeaderCell('Ürün / Reçete Tanımı', align: pw.TextAlign.left),
                    _buildHeaderCell('Reçete Kodu', align: pw.TextAlign.center),
                    _buildHeaderCell('Miktar (KG)', align: pw.TextAlign.right),
                    _buildHeaderCell('Sepet Payı', align: pw.TextAlign.right),
                  ],
                ),
                ...List.generate(items.length, (idx) {
                  final it = items[idx];
                  final sharePct = totalTargetKg > 0 ? (it.targetAmountKg / totalTargetKg) * 100.0 : 0.0;
                  return pw.TableRow(
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text('${idx + 1}', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(_sanitizePdfText(it.displayDescription), style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                            if (it.recipeName != it.displayDescription)
                              pw.Text('Reçete: ${_sanitizePdfText(it.recipeName)}', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                          ],
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(_sanitizePdfText(it.recipeId), style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(Formatters.formatNumber(it.targetAmountKg), style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text('%${sharePct.toStringAsFixed(1).replaceAll('.', ',')}', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
                      ),
                    ],
                  );
                }),
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightBg),
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('', style: const pw.TextStyle(fontSize: 8))),
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('TOPLAM', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold))),
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('${items.length} Kalem', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center)),
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(Formatters.formatNumber(totalTargetKg), style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right)),
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('%100,0', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 14),

            // 03 | KONSOLİDE TOPLAM HAMMADDE İHTİYAÇLARI VE DEPO STOK ANALİZİ
            pw.Text('03 | KONSOLİDE TOPLAM HAMMADDE İHTİYAÇLARI VE DEPO STOK ANALİZİ',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: redColor)),
            pw.SizedBox(height: 4),
            pw.Table(
              border: pw.TableBorder.all(color: borderColor, width: 0.6),
              columnWidths: const {
                0: pw.FixedColumnWidth(25),
                1: pw.FlexColumnWidth(2.8),
                2: pw.FlexColumnWidth(1.4),
                3: pw.FlexColumnWidth(1.4),
                4: pw.FlexColumnWidth(1.4),
                5: pw.FlexColumnWidth(1.4),
                6: pw.FlexColumnWidth(1.4),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: darkHeaderColor),
                  children: [
                    _buildHeaderCell('No'),
                    _buildHeaderCell('HAMMADDE BİLEŞENİ', align: pw.TextAlign.left),
                    _buildHeaderCell('KATEGORİ', align: pw.TextAlign.center),
                    _buildHeaderCell('İHTİYAÇ (KG)', align: pw.TextAlign.right),
                    _buildHeaderCell('MEVCUT STOK', align: pw.TextAlign.right),
                    _buildHeaderCell('NET TEDARİK', align: pw.TextAlign.right),
                    _buildHeaderCell('DURUM', align: pw.TextAlign.center),
                  ],
                ),
                ...List.generate(sortedMatIds.length, (i) {
                  final matId = sortedMatIds[i];
                  final matName = materialNames[matId] ?? matId;
                  final category = materialCategories[matId] ?? 'HAMMADDE';
                  final reqKg = consolidatedRequirements[matId] ?? 0.0;

                  final rawMat = db.rawMaterials.where((m) => m.materialId == matId).firstOrNull;
                  final stockKg = rawMat?.stock.physicalKg ?? 0.0;
                  final deficitKg = (reqKg - stockKg) > 0 ? (reqKg - stockKg) : 0.0;
                  final isSufficient = stockKg >= reqKg;

                  return pw.TableRow(
                    children: [
                      pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('${i + 1}', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center)),
                      pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(_sanitizePdfText(matName), style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold))),
                      pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(_sanitizePdfText(category), style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700), textAlign: pw.TextAlign.center)),
                      pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(Formatters.formatNumber(reqKg), style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right)),
                      pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text(Formatters.formatNumber(stockKg), style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right)),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          deficitKg > 0 ? Formatters.formatNumber(deficitKg) : '0,0',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: deficitKg > 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
                            color: deficitKg > 0 ? redColor : PdfColors.grey700,
                          ),
                          textAlign: pw.TextAlign.right,
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: pw.BoxDecoration(
                            color: isSufficient ? PdfColors.green50 : PdfColors.red50,
                            border: pw.Border.all(color: isSufficient ? PdfColors.green400 : redColor, width: 0.5),
                            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
                          ),
                          child: pw.Text(
                            isSufficient ? 'Yeterli' : 'Tedarik Şart',
                            style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: isSufficient ? PdfColors.green900 : redColor),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  );
                }),
                // TOPLAM
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightBg),
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('', style: const pw.TextStyle(fontSize: 8))),
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('TOPLAM HAMMADDE İHTİYACI', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold))),
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('${sortedMatIds.length} Kalem', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center)),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(5),
                      child: pw.Text(
                        Formatters.formatNumber(consolidatedRequirements.values.fold(0.0, (s, v) => s + v)),
                        style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('-', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center)),
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('-', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center)),
                    pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Text('-', style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 20),

            // ONAY & İMZA BLOKLARI
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Raporu Hazırlayan', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 2),
                    pw.Text('Satış & Teklif Planlama', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                    pw.SizedBox(height: 26),
                    pw.Text('İmza: __________________', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Depo & Satınalma Onayı', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 2),
                    pw.Text('Hammadde Stok Kontrol', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                    pw.SizedBox(height: 26),
                    pw.Text('İmza: __________________', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text('Üretim Müdürü Onayı', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(height: 2),
                    pw.Text('Fabrika Proses Kabulü', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                    pw.SizedBox(height: 26),
                    pw.Text('İmza: __________________', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey600)),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  // ==========================================
  // --- FİNANS & MUHASEBE PDF RAPORLARI ---
  // ==========================================

  /// 1. Kasa / Banka Hesap Ekstresi PDF Raporu
  static Future<Uint8List> generateAccountStatementPdf({
    required FinanceAccountModel account,
    required List<FinanceTransactionModel> transactions,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('EKMEN POLİMER & GRANÜL ERP', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                    pw.Text('FİNANS & KASA / BANKA HESAP EKSTRESİ', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Rapor Tarihi: ${Formatters.formatDateTime(DateTime.now())}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    pw.Text('Para Birimi: ${account.currency}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ],
            ),
            pw.Divider(thickness: 1, color: PdfColors.blue800),
            pw.SizedBox(height: 6),
          ],
        ),
        build: (context) => [
          // Hesap Bilgi Kartı
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(account.name, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Hesap Türü: ${account.type == "CASH" ? "Nakit Kasa" : "Banka Hesabı"} ${account.bankName != null ? "(${account.bankName})" : ""}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    if (account.iban != null && account.iban!.isNotEmpty)
                      pw.Text('IBAN: ${account.iban}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('GÜNCEL BAKİYE', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    pw.Text('${Formatters.formatNumber(account.balance)} ${account.currency}', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          pw.Text('HESAP HAREKETLERİ LİSTESİ (${transactions.length} Kayıt)', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),

          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            headers: ['Tarih', 'İşlem Tipi', 'Açıklama / Belge No', 'İlgili Cari / Çek', 'Tutar'],
            data: transactions.map((t) {
              final isIncome = t.type == 'INCOME';
              final isTransfer = t.type == 'TRANSFER';
              final sign = isIncome ? '+' : (isTransfer ? '' : '-');
              return [
                Formatters.formatDate(t.date),
                t.subType,
                '${t.description} ${t.documentNo.isNotEmpty ? "(${t.documentNo})" : ""}',
                t.customerName ?? (t.targetAccountId != null ? "Virman -> ${t.targetAccountId}" : "-"),
                '$sign ${Formatters.formatNumber(t.amount)} ${t.currency}',
              ];
            }).toList(),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  /// 2. Çek Portföyü & Ciro Raporu PDF
  static Future<Uint8List> generateChequePortfolioPdf({
    required List<ChequeModel> cheques,
    String filterTitle = 'Tüm Çekler Portföy & Ciro Raporu',
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    double totalTl = 0;
    double totalUsd = 0;
    for (final c in cheques) {
      if (c.currency == 'TRY') totalTl += c.amount;
      if (c.currency == 'USD') totalUsd += c.amount;
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('EKMEN POLİMER & GRANÜL ERP', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                    pw.Text(filterTitle.toUpperCase(), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Rapor Tarihi: ${Formatters.formatDateTime(DateTime.now())}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    pw.Text('Toplam Tutar: ${Formatters.formatNumber(totalTl)} ₺ | \$${Formatters.formatNumber(totalUsd)}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                  ],
                ),
              ],
            ),
            pw.Divider(thickness: 1, color: PdfColors.blue800),
            pw.SizedBox(height: 6),
          ],
        ),
        build: (context) => [
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            headers: [
              'Çek No', 'Banka', 'Keşideci', 'Alınan Cari', 'Vade', 'Tutar', 'Durum', 'Cirolanan Cari / Masraf', 'Ciro Tarihi & Açıklama'
            ],
            data: cheques.map((c) {
              String statusTxt = c.status;
              if (c.status == 'PORTFOLIO') statusTxt = 'Portföyde';
              if (c.status == 'ENDORSED') statusTxt = 'Cirolandı';
              if (c.status == 'COLLECTED') statusTxt = 'Tahsil Edildi';
              if (c.status == 'PAID') statusTxt = 'Ödendi';

              return [
                c.chequeNumber,
                c.bankName,
                c.drawerName ?? c.fromCustomerName,
                c.fromCustomerName.isNotEmpty ? c.fromCustomerName : 'Kendi Çekimiz',
                Formatters.formatDate(c.dueDate),
                '${Formatters.formatNumber(c.amount)} ${c.currency}',
                statusTxt,
                c.endorsedToCustomerName ?? '-',
                c.endorsedDate != null ? '${Formatters.formatDate(c.endorsedDate!)} - ${c.endorsedDescription ?? ""}' : '-',
              ];
            }).toList(),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  /// 3. Gider & Masraflar PDF Raporu
  static Future<Uint8List> generateExpensesReportPdf({
    required List<ExpenseModel> expenses,
    String filterTitle = 'Fabrika Gider & Masraf Raporu',
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    double totalTry = 0;
    double totalUsd = 0;
    for (final e in expenses) {
      totalTry += e.amountTry;
      totalUsd += e.amountUsd;
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('EKMEN POLİMER & GRANÜL ERP', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                    pw.Text(filterTitle.toUpperCase(), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Rapor Tarihi: ${Formatters.formatDateTime(DateTime.now())}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    pw.Text('Toplam Masraf: ${Formatters.formatNumber(totalTry)} ₺ (\$${Formatters.formatNumber(totalUsd)})', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
                  ],
                ),
              ],
            ),
            pw.Divider(thickness: 1, color: PdfColors.blue800),
            pw.SizedBox(height: 6),
          ],
        ),
        build: (context) => [
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            headers: ['Tarih', 'Kategori', 'Gider Başlığı', 'Belge No', 'Tedarikçi / Kurum', 'Tutar', 'USD Karşılığı', 'Durum'],
            data: expenses.map((e) {
              return [
                Formatters.formatDate(e.date),
                e.category,
                e.title,
                e.documentNo.isNotEmpty ? e.documentNo : '-',
                e.supplierName ?? '-',
                '${Formatters.formatNumber(e.amountOriginal)} ${e.currency}',
                '\$${Formatters.formatNumber(e.amountUsd)}',
                e.status == 'PAID' ? 'Ödendi' : 'Borç',
              ];
            }).toList(),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  /// 4. Ay Sonu Genel Gider / Tonaj Maliyet Analiz Raporu PDF
  static Future<Uint8List> generateMonthlyOverheadAnalysisPdf({
    required int year,
    required int month,
    required List<ExpenseModel> monthExpenses,
    required double totalProducedKg,
    required int totalLotsCount,
    required double overheadPerKgUsd,
    required double overheadPerKgTry,
    required Map<String, double> categoryTotalsUsd,
  }) async {
    final pdf = pw.Document();
    final theme = await _getPdfTheme();

    final monthNames = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
    final periodName = '${monthNames[month - 1]} $year';

    double totalExpTry = 0;
    double totalExpUsd = 0;
    for (final e in monthExpenses) {
      totalExpTry += e.amountTry;
      totalExpUsd += e.amountUsd;
    }

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('EKMEN POLİMER & GRANÜL ERP', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                    pw.Text('AY SONU FABRİKA GENEL GİDER / TONAJ MALİYET ANALİZ RAPORU', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Dönem: $periodName', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    pw.Text('Rapor Tarihi: ${Formatters.formatDateTime(DateTime.now())}', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700)),
                  ],
                ),
              ],
            ),
            pw.Divider(thickness: 1, color: PdfColors.blue800),
            pw.SizedBox(height: 8),
          ],
        ),
        build: (context) => [
          // 3'lü Ana Metrik Kartı
          pw.Row(
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(color: PdfColors.red50, borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)), border: pw.Border.all(color: PdfColors.red200)),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('TOPLAM GENEL GİDER', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.SizedBox(height: 4),
                      pw.Text('\$${Formatters.formatNumber(totalExpUsd)}', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
                      pw.Text('${Formatters.formatNumber(totalExpTry)} ₺ (${monthExpenses.length} Fatura)', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(color: PdfColors.blue50, borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)), border: pw.Border.all(color: PdfColors.blue200)),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('TOPLAM ÜRETİLEN TONAJ', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.SizedBox(height: 4),
                      pw.Text('${Formatters.formatNumber(totalProducedKg)} KG', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
                      pw.Text('${(totalProducedKg / 1000).toStringAsFixed(2)} Ton ($totalLotsCount Lot Granül)', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(color: PdfColors.green50, borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)), border: pw.Border.all(color: PdfColors.green200)),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('KG BAŞINA GENEL MASRAF', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.SizedBox(height: 4),
                      pw.Text('\$${overheadPerKgUsd.toStringAsFixed(4)} / kg', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                      pw.Text('${overheadPerKgTry.toStringAsFixed(4)} ₺ / kg Overhead', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          // Kategori Dağılım Tablosu
          pw.Text('MASRAF KATEGORİ DAĞILIMI VE PAYLARI', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            headers: ['Gider Kategorisi', 'Tutar (USD)', 'Kategori Payı (%)', 'Birim KG Başına Pay (\$/kg)'],
            data: categoryTotalsUsd.entries.map((entry) {
              final pct = totalExpUsd > 0 ? (entry.value / totalExpUsd) * 100 : 0.0;
              final perKg = totalProducedKg > 0 ? (entry.value / totalProducedKg) : 0.0;
              return [
                entry.key,
                '\$${Formatters.formatNumber(entry.value)}',
                '%${pct.toStringAsFixed(1)}',
                '\$${perKg.toStringAsFixed(4)} / kg',
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 16),

          // Detaylı Fatura Listesi
          pw.Text('DÖNEME AİT GİDER FATURALARI LİSTESİ (${monthExpenses.length} Adet)', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey700),
            cellStyle: const pw.TextStyle(fontSize: 8),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
            headers: ['Tarih', 'Kategori', 'Gider Başlığı', 'Belge No', 'Kurum / Tedarikçi', 'Tutar (TL)', 'Tutar (USD)'],
            data: monthExpenses.map((e) {
              return [
                Formatters.formatDate(e.date),
                e.category,
                e.title,
                e.documentNo.isNotEmpty ? e.documentNo : '-',
                e.supplierName ?? '-',
                '${Formatters.formatNumber(e.amountTry)} ₺',
                '\$${Formatters.formatNumber(e.amountUsd)}',
              ];
            }).toList(),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  /// Programın kendi içinde açılan interaktif PDF önizleme ve işlem modalı
  static Future<void> showPdfViewerDialog(
    BuildContext context, {
    required String title,
    required Future<Uint8List> Function() buildPdf,
    String? saveButtonText,
    VoidCallback? onSave,
    String? convertButtonText,
    VoidCallback? onConvert,
    Widget? extraAction,
  }) async {
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final isMobile = MediaQuery.of(ctx).size.width < 900;
        return Dialog(
          backgroundColor: AppColors.surface,
          insetPadding: EdgeInsets.all(isMobile ? 8 : 24),
          child: Container(
            width: isMobile ? double.infinity : 980,
            height: isMobile ? double.infinity : 840,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                // Başlık & Hızlı Aksiyon Barı
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.picture_as_pdf, color: AppColors.accentCyan, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (saveButtonText != null && onSave != null) ...[
                        const SizedBox(width: 8),
                        AppButton(
                          text: saveButtonText,
                          icon: Icons.save_outlined,
                          variant: ButtonVariant.success,
                          height: 34,
                          fontSize: 12,
                          onPressed: () {
                            Navigator.pop(ctx);
                            onSave();
                          },
                        ),
                      ],
                      if (convertButtonText != null && onConvert != null) ...[
                        const SizedBox(width: 8),
                        AppButton(
                          text: convertButtonText,
                          icon: Icons.check_circle_outline,
                          variant: ButtonVariant.primary,
                          height: 34,
                          fontSize: 12,
                          onPressed: () {
                            Navigator.pop(ctx);
                            onConvert();
                          },
                        ),
                      ],
                      if (extraAction != null) ...[
                        const SizedBox(width: 8),
                        extraAction,
                      ],
                      const SizedBox(width: 8),
                      // Doğrudan Tarayıcı Yazdırma Butonu
                      AppButton(
                        text: isMobile ? '' : 'Yazdır / Aç',
                        icon: Icons.print_rounded,
                        variant: ButtonVariant.secondary,
                        height: 34,
                        fontSize: 12,
                        width: isMobile ? 38 : null,
                        onPressed: () async {
                          try {
                            final bytes = await buildPdf();
                            await Printing.layoutPdf(onLayout: (_) async => bytes, name: title);
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(backgroundColor: Colors.red, content: Text('Hata: $e')),
                              );
                            }
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      // Doğrudan İndirme / Paylaşma Butonu
                      AppButton(
                        text: isMobile ? '' : 'PDF İndir',
                        icon: Icons.download_rounded,
                        variant: ButtonVariant.primary,
                        height: 34,
                        fontSize: 12,
                        width: isMobile ? 38 : null,
                        onPressed: () async {
                          try {
                            final bytes = await buildPdf();
                            await Printing.sharePdf(bytes: bytes, filename: '$title.pdf');
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(backgroundColor: Colors.red, content: Text('Hata: $e')),
                              );
                            }
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.close, size: 22, color: Colors.white70),
                        tooltip: 'Kapat',
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),

                // İnteraktif PDF Görüntüleyici (Zoom, Sayfa Gezinme, Yazdır ve İndir Butonları ile)
                Expanded(
                  child: PdfPreview(
                    initialPageFormat: PdfPageFormat.a4,
                    pageFormats: const {'A4': PdfPageFormat.a4},
                    build: (format) async {
                      try {
                        return await buildPdf();
                      } catch (e, stack) {
                        debugPrint('PDF build error: $e\n$stack');
                        rethrow;
                      }
                    },
                    canChangeOrientation: false,
                    canChangePageFormat: false,
                    canDebug: false,
                    dynamicLayout: false,
                    pdfFileName: '$title.pdf',
                    loadingWidget: const Center(
                      child: CircularProgressIndicator(),
                    ),
                    onError: (context, error) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.info_outline, color: Colors.amberAccent, size: 38),
                              const SizedBox(height: 12),
                              SelectableText(
                                'Önizleme oluşturulamadı: $error\nBelgeyi doğrudan tarayıcıda veya yazıcı penceresinde görüntüleyebilirsiniz.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                              ),
                              const SizedBox(height: 16),
                              AppButton(
                                text: 'Tarayıcıda / Yazıcıda Doğrudan Aç',
                                icon: Icons.open_in_new,
                                variant: ButtonVariant.primary,
                                onPressed: () async {
                                  try {
                                    final bytes = await buildPdf();
                                    await Printing.layoutPdf(onLayout: (_) async => bytes, name: title);
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(backgroundColor: Colors.red, content: Text('Hata: $e')),
                                      );
                                    }
                                  }
                                },
                              ),
                            ],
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
  }

  /// Doğrudan yazdırma modalını açar (Geriye dönük uyumluluk)
  static Future<void> showPdfPreview(String title, Future<Uint8List> Function() build) async {
    await Printing.layoutPdf(onLayout: (format) => build(), name: title);
  }
}

