import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/sale.dart';
import '../services/receipt_generator.dart';

class ReceiptPreviewScreen extends StatefulWidget {
  const ReceiptPreviewScreen({super.key, required this.sale});

  final Sale sale;

  @override
  State<ReceiptPreviewScreen> createState() => _ReceiptPreviewScreenState();
}

class _ReceiptPreviewScreenState extends State<ReceiptPreviewScreen> {
  ReceiptPaperSize _paperSize = ReceiptPaperSize.standard;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Receipt · ${widget.sale.invoiceNo}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SegmentedButton<ReceiptPaperSize>(
              segments: const [
                ButtonSegment(
                  value: ReceiptPaperSize.standard,
                  label: Text('Standard printer'),
                  icon: Icon(Icons.description_outlined),
                ),
                ButtonSegment(
                  value: ReceiptPaperSize.pocket58mm,
                  label: Text('Pocket 58mm'),
                  icon: Icon(Icons.receipt_long_outlined),
                ),
                ButtonSegment(
                  value: ReceiptPaperSize.pocket80mm,
                  label: Text('Pocket 80mm'),
                  icon: Icon(Icons.receipt_long_outlined),
                ),
              ],
              selected: {_paperSize},
              onSelectionChanged: (selection) => setState(() => _paperSize = selection.first),
            ),
          ),
          Expanded(
            child: PdfPreview(
              key: ValueKey(_paperSize),
              build: (format) async =>
                  (await buildReceiptPdf(widget.sale, paperSize: _paperSize, l10n: AppLocalizations.of(context)!)).save(),
              initialPageFormat: _paperSize.pageFormat,
              // Without this, the preview stretches to fill the full
              // available width (the whole browser window on desktop/web),
              // which zooms the receipt far past a size where it all fits
              // in view at once.
              maxPageWidth: _paperSize.previewMaxWidth,
              canChangePageFormat: false,
              canChangeOrientation: false,
              allowPrinting: true,
              allowSharing: true,
            ),
          ),
        ],
      ),
    );
  }
}
