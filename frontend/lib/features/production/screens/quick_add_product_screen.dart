import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/offline/connectivity_provider.dart';
import '../../../core/offline/offline_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/product.dart';
import '../../../services/auth_controller.dart';
import '../../../services/category_service.dart';
import '../../../services/product_service.dart';

/// A genuinely fast product entry: name, price, unit, quantity -- nothing
/// else. For a busy counter with customers waiting (or a Salesperson who
/// spots an unlisted item mid-sale), the full Add Product screen (image,
/// description, batch dates, reorder threshold) is too slow. Stock, if any,
/// gets a same-day batch with a 7-day default shelf life -- editable later
/// from the product's own detail screen -- since a bakery item usually
/// doesn't last long and typing an exact expiry date isn't worth the delay
/// here.
class QuickAddProductScreen extends ConsumerStatefulWidget {
  const QuickAddProductScreen({super.key});

  @override
  ConsumerState<QuickAddProductScreen> createState() => _QuickAddProductScreenState();
}

class _QuickAddProductScreenState extends ConsumerState<QuickAddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _unit = TextEditingController(text: 'pcs');
  final _quantity = TextEditingController();
  final _shelfLifeDays = TextEditingController(text: '7');
  String? _categoryId;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _price, _unit, _quantity, _shelfLifeDays]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final name = _name.text.trim();
    final unitPrice = double.parse(_price.text);
    final unit = _unit.text.trim().isEmpty ? 'pcs' : _unit.text.trim();
    final quantity = int.tryParse(_quantity.text);
    final shelfLifeDays = int.tryParse(_shelfLifeDays.text) ?? 7;
    final now = DateTime.now();
    final batch = (quantity != null && quantity > 0)
        ? PendingBatchInput(batchNo: 'B1', quantity: quantity, mfgDate: now, expDate: now.add(Duration(days: shelfLifeDays)))
        : null;

    try {
      final knownOffline = !ref.read(isOnlineProvider);
      Product created;
      if (knownOffline) {
        created = await _queueOffline(name, unitPrice, unit, batch);
      } else {
        try {
          final productService = ref.read(productServiceProvider);
          created = await productService.createProduct(
            name: name,
            categoryId: _categoryId,
            unitPrice: unitPrice,
            unit: unit,
          );
          if (batch != null) {
            await productService.createBatch(
              productId: created.id,
              batchNo: batch.batchNo,
              mfgDate: batch.mfgDate,
              expDate: batch.expDate,
              quantity: batch.quantity,
            );
          }
        } on ApiException catch (e) {
          if (!e.isConnectivityError) rethrow;
          created = await _queueOffline(name, unitPrice, unit, batch);
        }
      }
      ref.invalidate(productsProvider);
      if (mounted) Navigator.pop(context, created);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<Product> _queueOffline(String name, double unitPrice, String unit, PendingBatchInput? batch) {
    return OfflineRepository().queueProduct(
      name: name,
      categoryId: _categoryId,
      unitPrice: unitPrice,
      unit: unit,
      batch: batch,
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.quickAddProduct)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              style: const TextStyle(fontSize: 18),
              decoration: const InputDecoration(labelText: 'Product name'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    autofocus: false,
                    style: const TextStyle(fontSize: 18),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Price (₹)'),
                    validator: (v) => (double.tryParse(v ?? '') == null) ? 'Invalid' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _unit,
                    style: const TextStyle(fontSize: 18),
                    decoration: const InputDecoration(labelText: 'Unit'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            categoriesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const SizedBox.shrink(),
              data: (categories) => DropdownButtonFormField<String?>(
                initialValue: _categoryId,
                decoration: const InputDecoration(labelText: 'Category (optional)'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Uncategorized')),
                  ...categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
                ],
                onChanged: (value) => setState(() => _categoryId = value),
              ),
            ),
            const Divider(height: 32),
            Text('Stock now (optional)', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _quantity,
                    style: const TextStyle(fontSize: 18),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Quantity'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _shelfLifeDays,
                    style: const TextStyle(fontSize: 18),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Shelf life (days)'),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _submitting ? null : _submit,
                style: FilledButton.styleFrom(textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                child: _submitting
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.add),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
