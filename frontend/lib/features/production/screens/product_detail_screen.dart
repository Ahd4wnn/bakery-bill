import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../models/stock_batch.dart';
import '../../../services/auth_controller.dart';
import '../../../services/product_service.dart';
import '../../../widgets/confirm_dialog.dart';
import 'print_label_screen.dart';
import 'product_form_screen.dart';

class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({super.key, required this.productId});

  final String productId;

  Future<void> _addBatch(BuildContext context, WidgetRef ref) async {
    final batchNoController = TextEditingController(text: 'B1');
    final quantityController = TextEditingController();
    DateTime mfgDate = DateTime.now();
    DateTime? expDate;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Add stock batch'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: batchNoController, decoration: const InputDecoration(labelText: 'Batch number')),
              TextField(
                controller: quantityController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Quantity'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: mfgDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) setState(() => mfgDate = picked);
                      },
                      child: Text('Mfg: ${DateFormat('d MMM').format(mfgDate)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) setState(() => expDate = picked);
                      },
                      child: Text(expDate == null ? 'Exp date' : DateFormat('d MMM').format(expDate!)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
          ],
        ),
      ),
    );

    if (confirmed != true || expDate == null || quantityController.text.isEmpty) return;
    try {
      await ref.read(productServiceProvider).createBatch(
            productId: productId,
            batchNo: batchNoController.text.trim(),
            mfgDate: mfgDate,
            expDate: expDate!,
            quantity: int.parse(quantityController.text),
          );
      ref.invalidate(batchesProvider(productId));
      ref.invalidate(productsProvider);
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider(const ProductsQuery(includeInactive: true)));
    final batchesAsync = ref.watch(batchesProvider(productId));

    return Scaffold(
      appBar: AppBar(title: const Text('Product')),
      body: productsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('$err')),
        data: (products) {
          final product = products.where((p) => p.id == productId).firstOrNull;
          if (product == null) return const Center(child: Text('Product not found.'));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(product.name, style: Theme.of(context).textTheme.headlineSmall),
              Text('₹${product.unitPrice.toStringAsFixed(2)} / ${product.unit}'),
              Text('${product.currentStock} in stock · reorder at ${product.reorderThreshold}'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ProductFormScreen(existing: product)),
                    ),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.qr_code_2),
                    label: const Text('Print Label'),
                    onPressed: () {
                      final batches = batchesAsync.valueOrNull ?? [];
                      final latest = batches.isNotEmpty ? batches.first : null;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PrintLabelScreen(
                            bakeryName: '',
                            productId: product.id,
                            productName: product.name,
                            unitPrice: product.unitPrice,
                            mfgDate: latest?.mfgDate ?? DateTime.now(),
                            expDate: latest?.expDate ?? DateTime.now().add(const Duration(days: 7)),
                          ),
                        ),
                      );
                    },
                  ),
                  OutlinedButton.icon(
                    icon: Icon(product.isActive ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                    label: Text(product.isActive ? 'Deactivate' : 'Reactivate'),
                    onPressed: () async {
                      await ref.read(productServiceProvider).setActive(product.id, !product.isActive);
                      ref.invalidate(productsProvider);
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                    onPressed: () async {
                      final ok = await showConfirmDialog(
                        context,
                        title: 'Delete product?',
                        message: 'This cannot be undone.',
                        confirmLabel: 'Delete',
                        destructive: true,
                      );
                      if (!ok) return;
                      try {
                        await ref.read(productServiceProvider).deleteProduct(product.id);
                        ref.invalidate(productsProvider);
                        if (context.mounted) Navigator.pop(context);
                      } on ApiException catch (e) {
                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    },
                  ),
                ],
              ),
              const Divider(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Stock batches (FEFO)', style: Theme.of(context).textTheme.titleMedium),
                  TextButton.icon(
                    onPressed: () => _addBatch(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('Add batch'),
                  ),
                ],
              ),
              batchesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Text('$err'),
                data: (batches) => batches.isEmpty
                    ? const Padding(padding: EdgeInsets.all(16), child: Text('No batches yet.'))
                    : Column(children: batches.map((b) => _BatchTile(batch: b, productId: productId)).toList()),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BatchTile extends ConsumerWidget {
  const _BatchTile({required this.batch, required this.productId});
  final StockBatch batch;
  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final df = DateFormat('d MMM yyyy');
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        title: Text('Batch ${batch.batchNo}'),
        subtitle: Text('Mfg ${df.format(batch.mfgDate)} · Exp ${df.format(batch.expDate)}'),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('${batch.remainingQty}/${batch.quantity} left'),
            if (batch.remainingQty == batch.quantity)
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: () async {
                  try {
                    await ref.read(productServiceProvider).deleteBatch(batch.id);
                    ref.invalidate(batchesProvider(productId));
                    ref.invalidate(productsProvider);
                  } on ApiException catch (e) {
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}
