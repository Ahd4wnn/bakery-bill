import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/offline/connectivity_provider.dart';
import '../../../core/offline/offline_repository.dart';
import '../../../models/product.dart';
import '../../../services/auth_controller.dart';
import '../../../services/category_service.dart';
import '../../../services/product_service.dart';

/// Add/Edit Product -- merges category selection, pricing, and (for new
/// products) an initial stock batch into a single form, so production staff
/// don't need three separate screens to get a product on the shelf.
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.existing});

  final Product? existing;

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _price = TextEditingController(text: widget.existing?.unitPrice.toString());
  late final _unit = TextEditingController(text: widget.existing?.unit ?? 'pcs');
  late final _reorderThreshold = TextEditingController(text: (widget.existing?.reorderThreshold ?? 5).toString());
  late final _description = TextEditingController(text: widget.existing?.description);
  final _batchNo = TextEditingController(text: 'B1');
  final _quantity = TextEditingController();
  String? _categoryId;
  DateTime? _mfgDate = DateTime.now();
  DateTime? _expDate;
  Uint8List? _imageBytes;
  String? _imageFilename;
  bool _submitting = false;
  String? _error;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.existing?.category?.id;
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1200);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() {
      _imageBytes = bytes;
      _imageFilename = file.name;
    });
  }

  Future<void> _pickDate({required bool isMfg}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isMfg) {
        _mfgDate = picked;
      } else {
        _expDate = picked;
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final productService = ref.read(productServiceProvider);
      if (_isNew) {
        final batch = (_quantity.text.isNotEmpty && _expDate != null)
            ? PendingBatchInput(
                batchNo: _batchNo.text.trim(),
                quantity: int.parse(_quantity.text),
                mfgDate: _mfgDate ?? DateTime.now(),
                expDate: _expDate!,
              )
            : null;

        final knownOffline = !ref.read(isOnlineProvider);
        if (knownOffline) {
          await _queueOffline(batch);
        } else {
          try {
            final created = await productService.createProduct(
              name: _name.text.trim(),
              categoryId: _categoryId,
              description: _description.text.trim(),
              unitPrice: double.parse(_price.text),
              unit: _unit.text.trim(),
              reorderThreshold: int.parse(_reorderThreshold.text),
              imageBytes: _imageBytes,
              imageFilename: _imageFilename,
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
            ref.invalidate(productsProvider);
          } on ApiException catch (e) {
            if (!e.isConnectivityError) rethrow;
            await _queueOffline(batch);
          }
        }
      } else {
        await productService.updateProduct(
          widget.existing!.id,
          name: _name.text.trim(),
          categoryId: _categoryId,
          description: _description.text.trim(),
          unitPrice: double.parse(_price.text),
          unit: _unit.text.trim(),
          reorderThreshold: int.parse(_reorderThreshold.text),
          imageBytes: _imageBytes,
          imageFilename: _imageFilename,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _queueOffline(PendingBatchInput? batch) {
    return OfflineRepository().queueProduct(
      name: _name.text.trim(),
      categoryId: _categoryId,
      description: _description.text.trim(),
      unitPrice: double.parse(_price.text),
      unit: _unit.text.trim(),
      reorderThreshold: int.parse(_reorderThreshold.text),
      imageBytes: _imageBytes,
      imageFilename: _imageFilename,
      batch: batch,
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'Add Product' : 'Edit Product')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                height: 160,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _imageBytes != null
                    ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(_imageBytes!, fit: BoxFit.cover))
                    : const Center(child: Icon(Icons.add_a_photo_outlined, size: 40)),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Product name'),
              validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            categoriesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const SizedBox.shrink(),
              data: (categories) => DropdownButtonFormField<String?>(
                initialValue: _categoryId,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Uncategorized')),
                  ...categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
                ],
                onChanged: (value) => setState(() => _categoryId = value),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Unit price (₹)'),
                    validator: (v) => (double.tryParse(v ?? '') == null) ? 'Invalid' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(controller: _unit, decoration: const InputDecoration(labelText: 'Unit (pcs, kg, …)')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reorderThreshold,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Reorder threshold'),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _description, maxLines: 2, decoration: const InputDecoration(labelText: 'Description (optional)')),
            if (_isNew) ...[
              const Divider(height: 32),
              Text('Initial stock batch (optional)', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextFormField(controller: _batchNo, decoration: const InputDecoration(labelText: 'Batch number')),
              const SizedBox(height: 12),
              TextFormField(
                controller: _quantity,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Quantity'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickDate(isMfg: true),
                      child: Text(_mfgDate == null ? 'Mfg date' : 'Mfg: ${_mfgDate!.toLocal().toString().split(' ').first}'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickDate(isMfg: false),
                      child: Text(_expDate == null ? 'Exp date' : 'Exp: ${_expDate!.toLocal().toString().split(' ').first}'),
                    ),
                  ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_isNew ? 'Add Product' : 'Save Changes'),
            ),
          ],
        ),
      ),
    );
  }
}
