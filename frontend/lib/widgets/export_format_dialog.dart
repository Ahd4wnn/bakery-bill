import 'package:flutter/material.dart';

import '../models/export_format.dart';

extension ExportFormatPresentation on ExportFormat {
  String get label => switch (this) {
    ExportFormat.csv => 'CSV',
    ExportFormat.xlsx => 'Excel',
    ExportFormat.pdf => 'PDF',
    ExportFormat.docx => 'Word',
  };

  String get description => switch (this) {
    ExportFormat.csv => 'Plain text, opens in any spreadsheet app',
    ExportFormat.xlsx => 'Formatted workbook with totals and styling',
    ExportFormat.pdf => 'Print-ready report, easy to share as-is',
    ExportFormat.docx => 'Formatted document, opens in Microsoft Word',
  };

  IconData get icon => switch (this) {
    ExportFormat.csv => Icons.description_outlined,
    ExportFormat.xlsx => Icons.grid_on_outlined,
    ExportFormat.pdf => Icons.picture_as_pdf_outlined,
    ExportFormat.docx => Icons.article_outlined,
  };
}

/// Asks which format to export as before any download starts. Returns null
/// if the user backs out.
Future<ExportFormat?> showExportFormatDialog(BuildContext context, {String title = 'Export as…'}) {
  return showDialog<ExportFormat>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final format in ExportFormat.values)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(format.icon, color: Theme.of(context).colorScheme.onPrimaryContainer),
                ),
                title: Text(format.label, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(format.description),
                onTap: () => Navigator.pop(context, format),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      ],
    ),
  );
}
