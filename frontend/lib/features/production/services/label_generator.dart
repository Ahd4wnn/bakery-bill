import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// QR payload encodes enough for the scan-to-bill flow in New Sale and for
/// manual verification: bakery, product, mfg/exp dates, and the product's
/// own id (so scanning resolves directly to a Product without a name lookup).
String buildLabelQrPayload({
  required String bakeryName,
  required String productId,
  required String productName,
  required DateTime mfgDate,
  required DateTime expDate,
}) {
  final df = DateFormat('yyyy-MM-dd');
  return 'BAKERY:$bakeryName|PRODUCT_ID:$productId|PRODUCT:$productName|MFG:${df.format(mfgDate)}|EXP:${df.format(expDate)}';
}

Future<pw.Document> buildLabelSheet({
  required String bakeryName,
  required String productId,
  required String productName,
  required double unitPrice,
  required DateTime mfgDate,
  required DateTime expDate,
  int copies = 1,
}) async {
  final doc = pw.Document();
  final payload = buildLabelQrPayload(
    bakeryName: bakeryName,
    productId: productId,
    productName: productName,
    mfgDate: mfgDate,
    expDate: expDate,
  );
  final df = DateFormat('d MMM yyyy');

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (context) => pw.Wrap(
        spacing: 8,
        runSpacing: 8,
        children: List.generate(
          copies,
          (_) => pw.Container(
            width: 180,
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(bakeryName, style: pw.TextStyle(fontSize: 8)),
                pw.Text(productName, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Row(
                  children: [
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: payload,
                      width: 60,
                      height: 60,
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('₹${unitPrice.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 10)),
                          pw.Text('Mfg: ${df.format(mfgDate)}', style: const pw.TextStyle(fontSize: 7)),
                          pw.Text('Exp: ${df.format(expDate)}', style: const pw.TextStyle(fontSize: 7)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  return doc;
}
