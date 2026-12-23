import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/models/category.dart';
import '../../data/models/shopping_list.dart';
import '../../data/models/shopping_list_item.dart';
import '../constants/app_units.dart';

/// Service d'export & impression PDF — Modèle 03 (Cartes Couleur par Rayon).
class PdfExportService {
  PdfExportService._();

  static const _monthsShort = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
    'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
  ];
  static const _daysShort = ['Lun.', 'Mar.', 'Mer.', 'Jeu.', 'Ven.', 'Sam.', 'Dim.'];

  /// Nettoie les caractères non supportés par la police PDF standard (zéro carré noir).
  static String _safe(String input) {
    return input
        .replaceAll('œ', 'oe')
        .replaceAll('Œ', 'OE')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('…', '...')
        .replaceAll('•', '-')
        .replaceAll('·', '-')
        .replaceAll('€', 'EUR');
  }

  static String _formatDate(DateTime d) {
    final dayName = _daysShort[(d.weekday - 1).clamp(0, 6)];
    return '$dayName ${d.day} ${_monthsShort[d.month - 1]}';
  }

  static PdfColor _hexToPdfColor(String hex, {int fallback = 0xFF10B981}) {
    final clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return PdfColor.fromInt(parsed);
    }
    return PdfColor.fromInt(fallback);
  }

  static PdfColor _tintColor(PdfColor base, double factor) {
    final r = base.red + (1.0 - base.red) * factor;
    final g = base.green + (1.0 - base.green) * factor;
    final b = base.blue + (1.0 - base.blue) * factor;
    return PdfColor(r, g, b);
  }

  /// Génère les octets PDF A4 du Modèle 03 (Cartes Couleur par Rayon).
  static Future<Uint8List> buildModel3Pdf({
    required ShoppingList list,
    required String householdName,
    required List<ShoppingCategory> categories,
    required List<ShoppingListItem> items,
    bool includeChecked = false,
  }) async {
    final doc = pw.Document(
      title: 'Courses - ${list.name}',
      author: 'SmartPanier',
    );

    final visibleItems = items
        .where((i) => i.isApproved && (includeChecked || !i.isChecked))
        .toList();

    final grouped = <String, List<ShoppingListItem>>{};
    for (final item in visibleItems) {
      grouped.putIfAbsent(item.categoryId, () => []).add(item);
    }
    final orderedCats = categories
        .where((c) => (grouped[c.id]?.isNotEmpty ?? false))
        .toList();

    var totalPrice = 0.0;
    var pricedCount = 0;
    for (final it in visibleItems) {
      final t = AppUnits.lineTotal(it.quantity, it.unit, it.unitPrice);
      if (t != null) {
        totalPrice += t;
        pricedCount++;
      }
    }

    const emerald = PdfColor.fromInt(0xFF059669);
    const slateBg = PdfColor.fromInt(0xFFF8FAFC);
    const borderCol = PdfColor.fromInt(0xFFE2E8F0);
    const textDark = PdfColor.fromInt(0xFF0F172A);
    const textMuted = PdfColor.fromInt(0xFF64748B);
    const chipBg = PdfColor.fromInt(0xFFF1F5F9);

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          buildBackground: (_) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Container(color: slateBg),
          ),
        ),
        header: (context) {
          if (context.pageNumber > 1) {
            return pw.Container(
              color: emerald,
              padding: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 10),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    _safe(list.name),
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Page ${context.pageNumber}',
                    style: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
                  ),
                ],
              ),
            );
          }

          return pw.Container(
            color: emerald,
            padding: const pw.EdgeInsets.fromLTRB(28, 26, 28, 22),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        _safe(
                          list.isShared
                              ? 'LISTE PARTAGEE - ${householdName.toUpperCase()}'
                              : 'LISTE PERSONNELLE - SMARTPANIER',
                        ),
                        style: pw.TextStyle(
                          color: const PdfColor.fromInt(0xFFD1FAE5),
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        _safe(list.name),
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 24,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        _safe(
                          [
                            '${visibleItems.length} article${visibleItems.length > 1 ? 's' : ''}',
                            if (list.scheduledDate != null)
                              _formatDate(list.scheduledDate!),
                            if (list.isRecurring) list.recurrence.shortLabel,
                          ].join(' - '),
                        ),
                        style: const pw.TextStyle(
                          color: PdfColor.fromInt(0xFFECFDF5),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (pricedCount > 0)
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: pw.BoxDecoration(
                      color: const PdfColor.fromInt(0xFF047857),
                      borderRadius: pw.BorderRadius.circular(10),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'TOTAL ESTIME',
                          style: pw.TextStyle(
                            color: const PdfColor.fromInt(0xFFA7F3D0),
                            fontSize: 7.5,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          _safe(AppUnits.formatPrice(totalPrice)),
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(
                          '$pricedCount/${visibleItems.length} chiff.',
                          style: const pw.TextStyle(
                            color: PdfColor.fromInt(0xFFD1FAE5),
                            fontSize: 8,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.fromLTRB(28, 10, 28, 18),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                _safe('Genere avec SmartPanier - Bonnes courses !'),
                style: const pw.TextStyle(color: textMuted, fontSize: 8.5),
              ),
              pw.Text(
                'Page ${context.pageNumber} / ${context.pagesCount}',
                style: const pw.TextStyle(color: textMuted, fontSize: 8.5),
              ),
            ],
          ),
        ),
        build: (context) => [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(24, 18, 24, 10),
            child: visibleItems.isEmpty
                ? pw.Container(
                    padding: const pw.EdgeInsets.all(24),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      borderRadius: pw.BorderRadius.circular(12),
                      border: pw.Border.all(color: borderCol),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        'Aucun article a afficher dans cette liste.',
                        style: const pw.TextStyle(color: textMuted, fontSize: 12),
                      ),
                    ),
                  )
                : pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      for (final cat in orderedCats)
                        _buildCategoryCard(
                          category: cat,
                          items: grouped[cat.id]!,
                          borderCol: borderCol,
                          textDark: textDark,
                          textMuted: textMuted,
                          chipBg: chipBg,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildCategoryCard({
    required ShoppingCategory category,
    required List<ShoppingListItem> items,
    required PdfColor borderCol,
    required PdfColor textDark,
    required PdfColor textMuted,
    required PdfColor chipBg,
  }) {
    final accent = _hexToPdfColor(category.colorHex);
    final softBg = _tintColor(accent, 0.89);

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: borderCol, width: 0.9),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // En-tête teinté du rayon
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: pw.BoxDecoration(
              color: softBg,
              borderRadius: const pw.BorderRadius.vertical(
                top: pw.Radius.circular(9),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  _safe(category.name.toUpperCase()),
                  style: pw.TextStyle(
                    color: accent,
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 0.9,
                  ),
                ),
                pw.Text(
                  '${items.length}',
                  style: pw.TextStyle(
                    color: accent,
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          // Lignes articles avec case à cocher ronde colorée
          for (var i = 0; i < items.length; i++)
            _buildItemRow(
              item: items[i],
              accent: accent,
              textDark: textDark,
              textMuted: textMuted,
              chipBg: chipBg,
              isLast: i == items.length - 1,
              borderCol: borderCol,
            ),
        ],
      ),
    );
  }

  static pw.Widget _buildItemRow({
    required ShoppingListItem item,
    required PdfColor accent,
    required PdfColor textDark,
    required PdfColor textMuted,
    required PdfColor chipBg,
    required bool isLast,
    required PdfColor borderCol,
  }) {
    final lineTotal = AppUnits.lineTotal(item.quantity, item.unit, item.unitPrice);
    final metaParts = <String>[
      if (item.store != null && item.store!.isNotEmpty) item.store!,
      if (item.brand != null && item.brand!.isNotEmpty) item.brand!,
      if (item.note != null && item.note!.isNotEmpty) item.note!,
    ];

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: pw.BoxDecoration(
        border: isLast
            ? null
            : pw.Border(bottom: pw.BorderSide(color: borderCol, width: 0.5)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          // Case à cocher ronde (cochée si déjà pris)
          pw.Container(
            width: 14,
            height: 14,
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              color: item.isChecked ? accent : PdfColors.white,
              border: pw.Border.all(color: accent, width: 1.5),
            ),
            child: item.isChecked
                ? pw.Center(
                    child: pw.Text(
                      'v',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  )
                : null,
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  _safe(item.name),
                  style: pw.TextStyle(
                    color: item.isChecked ? textMuted : textDark,
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                    decoration: item.isChecked
                        ? pw.TextDecoration.lineThrough
                        : pw.TextDecoration.none,
                  ),
                ),
                if (metaParts.isNotEmpty)
                  pw.Text(
                    _safe(metaParts.join(' - ')),
                    style: pw.TextStyle(
                      color: textMuted,
                      fontSize: 8.5,
                      fontStyle: pw.FontStyle.italic,
                    ),
                  ),
              ],
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: pw.BoxDecoration(
              color: chipBg,
              borderRadius: pw.BorderRadius.circular(5),
            ),
            child: pw.Text(
              _safe(AppUnits.formatQtyWithUnit(item.quantity, item.unit)),
              style: pw.TextStyle(
                color: textDark,
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          if (lineTotal != null) ...[
            pw.SizedBox(width: 10),
            pw.SizedBox(
              width: 50,
              child: pw.Text(
                _safe(AppUnits.formatPrice(lineTotal)),
                textAlign: pw.TextAlign.right,
                style: pw.TextStyle(
                  color: textDark,
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _fileNameFor(ShoppingList list) {
    final safe = list.name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return 'smartpanier_${safe.isEmpty ? 'liste' : safe}.pdf';
  }

  /// Ouvre la boîte d'impression / aperçu PDF native (Web, Android, iOS).
  static Future<void> printList({
    required ShoppingList list,
    required String householdName,
    required List<ShoppingCategory> categories,
    required List<ShoppingListItem> items,
    bool includeChecked = false,
  }) async {
    await Printing.layoutPdf(
      name: _fileNameFor(list),
      onLayout: (_) => buildModel3Pdf(
        list: list,
        householdName: householdName,
        categories: categories,
        items: items,
        includeChecked: includeChecked,
      ),
    );
  }

  /// Génère et partage le fichier PDF (WhatsApp, Mail, AirDrop, Fichiers…).
  static Future<void> shareList({
    required ShoppingList list,
    required String householdName,
    required List<ShoppingCategory> categories,
    required List<ShoppingListItem> items,
    bool includeChecked = false,
  }) async {
    final bytes = await buildModel3Pdf(
      list: list,
      householdName: householdName,
      categories: categories,
      items: items,
      includeChecked: includeChecked,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: _fileNameFor(list),
    );
  }
}
