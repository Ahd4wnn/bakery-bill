import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../l10n/app_localizations.dart';
import '../../../models/sale.dart';

/// The three shapes a bill might get printed on: a full-size sheet from a
/// desktop/office printer, or one of two thermal receipt-roll widths from a
/// pocket Bluetooth printer (58mm printers are sold labelled "58mm" but the
/// actual roll stock is 57mm; 80mm is the other common pocket/counter size).
/// `PdfPageFormat.roll57`/`roll80` are continuous-length pages (auto-sizes to
/// content), which is exactly what a receipt roll is.
enum ReceiptPaperSize {
  standard,
  pocket58mm,
  pocket80mm;

  PdfPageFormat get pageFormat => switch (this) {
    ReceiptPaperSize.standard => PdfPageFormat.a4,
    ReceiptPaperSize.pocket58mm => PdfPageFormat.roll57,
    ReceiptPaperSize.pocket80mm => PdfPageFormat.roll80,
  };

  bool get isNarrow => this != ReceiptPaperSize.standard;

  /// Caps how wide the on-screen preview renders relative to its actual
  /// print size -- without this, PdfPreview stretches the page to fill
  /// whatever width it's given (the full browser window on desktop/web),
  /// which zooms a receipt far past a size where the whole thing fits in
  /// view at once. These roughly match each format's real proportions.
  double get previewMaxWidth => switch (this) {
    ReceiptPaperSize.standard => 480,
    ReceiptPaperSize.pocket58mm => 220,
    ReceiptPaperSize.pocket80mm => 260,
  };
}

/// Script-specific fonts bundled for languages the app's PDF text needs to
/// render correctly -- the default PDF base fonts only cover Latin, so
/// Hindi/Kannada/Malayalam/Tamil text would otherwise show as blank boxes,
/// which also breaks item names the owner typed in their own script.
const _fontAssetForLanguage = {
  'hi': 'NotoSansDevanagari',
  'kn': 'NotoSansKannada',
  'ml': 'NotoSansMalayalam',
  'ta': 'NotoSansTamil',
};

Future<pw.Font> _loadFont(String assetPath) async {
  final ByteData data = await rootBundle.load(assetPath);
  return pw.Font.ttf(data);
}

/// Returns null for languages the default PDF font already covers (English),
/// so the standard receipt keeps its existing look untouched.
Future<pw.ThemeData?> _themeForLanguage(String languageCode) async {
  final family = _fontAssetForLanguage[languageCode];
  if (family == null) return null;
  final regular = await _loadFont('assets/fonts/$family-Regular.ttf');
  final bold = await _loadFont('assets/fonts/$family-Bold.ttf');
  return pw.ThemeData.withFont(base: regular, bold: bold);
}

Future<pw.Document> buildReceiptPdf(
  Sale sale, {
  ReceiptPaperSize paperSize = ReceiptPaperSize.standard,
  required AppLocalizations l10n,
}) async {
  final theme = await _themeForLanguage(l10n.localeName);
  // Noto's script fonts carry a real ₹ glyph; the default PDF base font
  // doesn't, so it falls back to plain "Rs" text (still correct, just less
  // polished) rather than rendering a broken tofu box.
  final currency = theme != null ? '₹' : 'Rs ';
  final doc = pw.Document(theme: theme);
  final format = paperSize.pageFormat;

  doc.addPage(
    pw.Page(
      pageFormat: format,
      build: (context) =>
          paperSize.isNarrow ? _buildNarrowReceipt(sale, l10n, currency) : _buildStandardReceipt(sale, l10n, currency),
    ),
  );

  return doc;
}

pw.Widget _buildStandardReceipt(Sale sale, AppLocalizations l10n, String currency) {
  final df = DateFormat('d MMM yyyy, h:mm a');
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(sale.bakeryName ?? 'Bakery', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
      pw.Divider(),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('${l10n.invoice} ${sale.invoiceNo}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.Text(df.format(sale.createdAt.toLocal())),
        ],
      ),
      if (sale.customerName != null) pw.Text('${l10n.customer}: ${sale.customerName}'),
      pw.Text('${l10n.servedBy}: ${sale.salespersonName}'),
      pw.SizedBox(height: 16),
      pw.Table(
        border: pw.TableBorder(bottom: pw.BorderSide(width: 0.5)),
        columnWidths: const {
          0: pw.FlexColumnWidth(3),
          1: pw.FlexColumnWidth(1),
          2: pw.FlexColumnWidth(1.5),
          3: pw.FlexColumnWidth(1.5),
        },
        children: [
          pw.TableRow(children: [
            pw.Padding(padding: const pw.EdgeInsets.only(bottom: 6), child: pw.Text(l10n.items, style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
            pw.Text('Qty', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.Text('Price', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.Text(l10n.subtotal, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          ]),
          ...sale.items.map(
            (item) => pw.TableRow(children: [
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 4),
                child: pw.Text('${item.productName} (${item.unit})'),
              ),
              pw.Text('${item.quantity}'),
              pw.Text('$currency${item.unitPrice.toStringAsFixed(2)}'),
              pw.Text('$currency${item.subtotal.toStringAsFixed(2)}'),
            ]),
          ),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            _totalsRow(l10n.subtotal, sale.subtotal, currency),
            if (sale.discount > 0) _totalsRow(l10n.discount, -sale.discount, currency),
            if (sale.tax > 0) _totalsRow(l10n.tax, sale.tax, currency),
            pw.SizedBox(height: 4),
            _totalsRow(l10n.total, sale.totalAmount, currency, bold: true),
            _totalsRow(l10n.payment, null, currency, label: _paymentLabel(sale.paymentMethod, l10n)),
          ],
        ),
      ),
      pw.SizedBox(height: 24),
      pw.Center(child: pw.Text(l10n.thankYou, style: const pw.TextStyle(color: PdfColors.grey700))),
    ],
  );
}

/// A pocket thermal printer's roll is only ~40-72mm printable, nowhere near
/// wide enough for the standard 4-column item table -- everything is
/// stacked vertically instead, one line per piece of information, the way an
/// actual till receipt reads.
pw.Widget _buildNarrowReceipt(Sale sale, AppLocalizations l10n, String currency) {
  final df = DateFormat('d MMM yyyy, h:mm a');
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.Text(
        sale.bakeryName ?? 'Bakery',
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 4),
      pw.Text('${l10n.invoice} ${sale.invoiceNo}', style: const pw.TextStyle(fontSize: 9)),
      pw.Text(df.format(sale.createdAt.toLocal()), style: const pw.TextStyle(fontSize: 9)),
      pw.Divider(),
      pw.Align(
        alignment: pw.Alignment.centerLeft,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (sale.customerName != null) pw.Text('${l10n.customer}: ${sale.customerName}', style: const pw.TextStyle(fontSize: 9)),
            pw.Text('${l10n.servedBy}: ${sale.salespersonName}', style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ),
      pw.Divider(),
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: sale.items.map((item) {
          return pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('${item.productName} (${item.unit})', style: const pw.TextStyle(fontSize: 9)),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('${item.quantity} x $currency${item.unitPrice.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 9)),
                    pw.Text('$currency${item.subtotal.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      ),
      pw.Divider(),
      _narrowTotalsRow(l10n.subtotal, sale.subtotal, currency),
      if (sale.discount > 0) _narrowTotalsRow(l10n.discount, -sale.discount, currency),
      if (sale.tax > 0) _narrowTotalsRow(l10n.tax, sale.tax, currency),
      pw.Divider(),
      _narrowTotalsRow(l10n.total, sale.totalAmount, currency, bold: true),
      _narrowTotalsRow(l10n.payment, null, currency, label: _paymentLabel(sale.paymentMethod, l10n)),
      pw.SizedBox(height: 16),
      pw.Text(l10n.thankYou, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
    ],
  );
}

pw.Widget _narrowTotalsRow(String key, double? value, String currency, {bool bold = false, String? label}) {
  final style = pw.TextStyle(fontSize: bold ? 11 : 9, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal);
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(key, style: style),
        pw.Text(label ?? '$currency${value!.toStringAsFixed(2)}', style: style),
      ],
    ),
  );
}

pw.Widget _totalsRow(String key, double? value, String currency, {bool bold = false, String? label}) {
  final style = pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, fontSize: bold ? 14 : 11);
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.SizedBox(width: 100, child: pw.Text(key, style: style)),
        pw.SizedBox(width: 100, child: pw.Text(label ?? '$currency${value!.toStringAsFixed(2)}', style: style, textAlign: pw.TextAlign.right)),
      ],
    ),
  );
}

String _paymentLabel(PaymentMethod method, AppLocalizations l10n) {
  switch (method) {
    case PaymentMethod.cash:
      return l10n.cash;
    case PaymentMethod.card:
      return l10n.card;
    case PaymentMethod.upi:
      return l10n.upi;
    case PaymentMethod.other:
      return l10n.other;
    case PaymentMethod.upiCash:
      return l10n.upiCash;
    case PaymentMethod.due:
      return l10n.due;
  }
}
