import 'dart:convert';

import 'package:csv/csv.dart' as csv_pkg;
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/auth_controller.dart';
import '../../../services/product_service.dart';

class _ParsedRow {
  _ParsedRow({required this.name, required this.categoryName, required this.unitPrice, required this.unit, required this.initialStock, this.error});
  final String name;
  final String? categoryName;
  final double? unitPrice;
  final String? unit;
  final int? initialStock;
  final String? error;

  bool get isValid => error == null;

  Map<String, dynamic> toJson() => {
        'name': name,
        if (categoryName != null && categoryName!.isNotEmpty) 'categoryName': categoryName,
        'unitPrice': unitPrice,
        if (unit != null && unit!.isNotEmpty) 'unit': unit,
        if (initialStock != null && initialStock! > 0) 'initialStock': initialStock,
      };
}

/// Bulk-imports products from a CSV or Excel (.xlsx/.xls) file, entirely
/// parsed client-side -- expected columns (case-insensitive, any order):
/// name, price (or unitPrice), category (optional), unit (optional),
/// stock (or initialStock, optional).
class BulkUploadScreen extends ConsumerStatefulWidget {
  const BulkUploadScreen({super.key});

  @override
  ConsumerState<BulkUploadScreen> createState() => _BulkUploadScreenState();
}

class _BulkUploadScreenState extends ConsumerState<BulkUploadScreen> {
  String? _fileName;
  List<_ParsedRow> _rows = [];
  bool _uploading = false;
  String? _error;
  BulkUploadResult? _result;

  int get _validCount => _rows.where((r) => r.isValid).length;

  Future<void> _pickFile() async {
    setState(() {
      _error = null;
      _result = null;
    });
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'xlsx', 'xls'],
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    if (file?.bytes == null) return;

    try {
      final extension = (file!.extension ?? '').toLowerCase();
      final rows = extension == 'csv' ? _parseCsv(file.bytes!) : _parseExcel(file.bytes!);
      setState(() {
        _fileName = file.name;
        _rows = rows;
      });
    } catch (e) {
      setState(() => _error = 'Could not read this file: $e');
    }
  }

  List<_ParsedRow> _parseCsv(List<int> bytes) {
    final text = utf8.decode(bytes);
    final table = csv_pkg.csv.decode(text);
    return _rowsFromTable(table);
  }

  List<_ParsedRow> _parseExcel(List<int> bytes) {
    final workbook = Excel.decodeBytes(bytes);
    final sheet = workbook.tables[workbook.tables.keys.first]!;
    final table = sheet.rows.map((row) => row.map((cell) => cell?.value?.toString() ?? '').toList()).toList();
    return _rowsFromTable(table);
  }

  List<_ParsedRow> _rowsFromTable(List<List<dynamic>> table) {
    if (table.isEmpty) return [];
    final headers = table.first.map((h) => h.toString().trim().toLowerCase()).toList();
    int indexOf(List<String> names) => headers.indexWhere((h) => names.contains(h));

    final nameIdx = indexOf(['name', 'product', 'product name']);
    final priceIdx = indexOf(['price', 'unitprice', 'unit price']);
    final categoryIdx = indexOf(['category', 'categoryname', 'category name']);
    final unitIdx = indexOf(['unit']);
    final stockIdx = indexOf(['stock', 'initialstock', 'quantity', 'qty']);

    final parsed = <_ParsedRow>[];
    for (final row in table.skip(1)) {
      if (row.every((cell) => cell.toString().trim().isEmpty)) continue;

      String cellAt(int idx) => (idx >= 0 && idx < row.length) ? row[idx].toString().trim() : '';

      final name = nameIdx >= 0 ? cellAt(nameIdx) : '';
      final priceText = priceIdx >= 0 ? cellAt(priceIdx) : '';
      final price = double.tryParse(priceText);

      String? error;
      if (name.isEmpty) {
        error = 'Missing product name';
      } else if (price == null) {
        error = 'Invalid or missing price';
      }

      parsed.add(_ParsedRow(
        name: name,
        categoryName: categoryIdx >= 0 ? cellAt(categoryIdx) : null,
        unitPrice: price,
        unit: unitIdx >= 0 ? cellAt(unitIdx) : null,
        initialStock: stockIdx >= 0 ? int.tryParse(cellAt(stockIdx)) : null,
        error: error,
      ));
    }
    return parsed;
  }

  Future<void> _upload() async {
    final validRows = _rows.where((r) => r.isValid).map((r) => r.toJson()).toList();
    if (validRows.isEmpty) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final result = await ref.read(productServiceProvider).bulkCreateProducts(validRows);
      setState(() => _result = result);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.bulkUploadProducts)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Expected columns', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 6),
                  const Text(
                    'name (required), price (required), category, unit, stock — column names are '
                    'case-insensitive and can be in any order. Both .csv and .xlsx/.xls files work.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickFile,
            icon: const Icon(Icons.attach_file),
            label: Text(_fileName ?? 'Choose CSV or Excel file'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (_result != null) ...[
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_result!.created} product(s) created'
                      '${_result!.failed > 0 ? ', ${_result!.failed} failed' : ''}',
                    ),
                    ..._result!.rowResults.where((r) => r.status == 'error').map(
                          (r) => Text('Row ${r.row} (${r.name}): ${r.error}', style: Theme.of(context).textTheme.bodySmall),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Done')),
          ] else if (_rows.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('$_validCount of ${_rows.length} row(s) ready to upload', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _rows.length,
                itemBuilder: (context, index) {
                  final row = _rows[index];
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      row.isValid ? Icons.check_circle_outline : Icons.error_outline,
                      color: row.isValid ? Colors.green : Theme.of(context).colorScheme.error,
                    ),
                    title: Text(row.name.isEmpty ? '(no name)' : row.name),
                    subtitle: Text(
                      row.isValid
                          ? '₹${row.unitPrice} · ${row.unit ?? 'pcs'}${row.categoryName?.isNotEmpty == true ? ' · ${row.categoryName}' : ''}${row.initialStock != null ? ' · stock ${row.initialStock}' : ''}'
                          : row.error!,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: (_validCount == 0 || _uploading) ? null : _upload,
                child: _uploading
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text('Upload $_validCount product(s)'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
