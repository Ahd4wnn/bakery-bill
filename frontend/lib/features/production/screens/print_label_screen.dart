import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../services/label_generator.dart';

class PrintLabelScreen extends StatefulWidget {
  const PrintLabelScreen({
    super.key,
    required this.bakeryName,
    required this.productId,
    required this.productName,
    required this.unitPrice,
    required this.mfgDate,
    required this.expDate,
  });

  final String bakeryName;
  final String productId;
  final String productName;
  final double unitPrice;
  final DateTime mfgDate;
  final DateTime expDate;

  @override
  State<PrintLabelScreen> createState() => _PrintLabelScreenState();
}

class _PrintLabelScreenState extends State<PrintLabelScreen> {
  int _copies = 1;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Print Label'),
        actions: [
          PopupMenuButton<int>(
            initialValue: _copies,
            onSelected: (value) => setState(() => _copies = value),
            itemBuilder: (context) =>
                [1, 2, 4, 8, 12].map((n) => PopupMenuItem(value: n, child: Text('$n copies'))).toList(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(child: Text('$_copies copies')),
            ),
          ),
        ],
      ),
      body: PdfPreview(
        build: (format) async {
          final doc = await buildLabelSheet(
            bakeryName: widget.bakeryName,
            productId: widget.productId,
            productName: widget.productName,
            unitPrice: widget.unitPrice,
            mfgDate: widget.mfgDate,
            expDate: widget.expDate,
            copies: _copies,
          );
          return doc.save();
        },
      ),
    );
  }
}
