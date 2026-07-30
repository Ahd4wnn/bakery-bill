import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../models/app_user.dart';
import '../../../models/sale.dart';
import '../../../services/auth_controller.dart';
import '../../../services/sale_service.dart';
import '../../../widgets/bounded_content.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/top_banner.dart';
import 'receipt_preview_screen.dart';

/// Shown when a bill is tapped from a sales list -- an at-a-glance summary
/// (items, totals, customer, payment) before committing to the print flow,
/// rather than dropping straight into the printable PDF. Owners additionally
/// get edit (header fields only -- see `_EditBillSheet`) and delete actions;
/// other roles get the read-only view + print, matching what the backend
/// actually allows.
class SaleDetailScreen extends ConsumerStatefulWidget {
  const SaleDetailScreen({super.key, required this.sale});

  final Sale sale;

  @override
  ConsumerState<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends ConsumerState<SaleDetailScreen> {
  late Sale _sale = widget.sale;
  bool _busy = false;

  String _paymentLabel(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.card:
        return 'Card';
      case PaymentMethod.upi:
        return 'UPI';
      case PaymentMethod.other:
        return 'Other';
      case PaymentMethod.upiCash:
        return 'UPI + Cash';
      case PaymentMethod.due:
        return 'Due';
    }
  }

  Future<void> _edit() async {
    final result = await showModalBottomSheet<_EditBillResult>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _EditBillSheet(sale: _sale),
    );
    if (result == null) return;
    setState(() => _busy = true);
    try {
      final updated = await ref.read(saleServiceProvider).updateSale(
            _sale.id,
            discount: result.discount,
            tax: result.tax,
            paymentMethod: result.paymentMethod,
            amountPaid: result.amountPaid,
          );
      ref.invalidate(salesProvider);
      if (mounted) {
        setState(() => _sale = updated);
        showTopBanner(context, message: 'Bill updated.', icon: Icons.check_circle_outline);
      }
    } on ApiException catch (e) {
      if (mounted) showTopBanner(context, message: e.message, icon: Icons.error_outline, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete ${_sale.invoiceNo}?',
      message: 'This permanently deletes the bill and restores the stock it used. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await ref.read(saleServiceProvider).deleteSale(_sale.id);
      ref.invalidate(salesProvider);
      if (mounted) {
        showTopBanner(context, message: 'Bill deleted.', icon: Icons.check_circle_outline);
        Navigator.pop(context);
      }
    } on ApiException catch (e) {
      if (mounted) showTopBanner(context, message: e.message, icon: Icons.error_outline, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sale = _sale;
    final theme = Theme.of(context);
    final df = DateFormat('d MMM yyyy, h:mm a');
    final isOwner = ref.watch(authControllerProvider).user?.role == AppRole.owner;

    return Scaffold(
      appBar: AppBar(
        title: Text(sale.invoiceNo),
        actions: [
          if (isOwner) ...[
            IconButton(
              tooltip: 'Edit bill',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _busy ? null : _edit,
            ),
            IconButton(
              tooltip: 'Delete bill',
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : _delete,
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: BoundedContent(
          maxWidth: 700,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(sale.invoiceNo, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                                Chip(label: Text(_paymentLabel(sale.paymentMethod)), visualDensity: VisualDensity.compact),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(df.format(sale.createdAt.toLocal()), style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                            const Divider(height: 24),
                            _InfoRow(label: 'Customer', value: sale.customerName ?? 'Walk-in'),
                            _InfoRow(label: 'Served by', value: sale.salespersonName),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Items', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            for (final item in sale.items) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('${item.productName} (${item.unit})'),
                                          Text(
                                            '${item.quantity} × ₹${item.unitPrice.toStringAsFixed(2)}',
                                            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text('₹${item.subtotal.toStringAsFixed(2)}', style: theme.textTheme.bodyMedium),
                                  ],
                                ),
                              ),
                              if (item != sale.items.last) const Divider(height: 1),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _TotalsRow(label: 'Subtotal', value: sale.subtotal),
                            if (sale.discount > 0) _TotalsRow(label: 'Discount', value: -sale.discount),
                            if (sale.tax > 0) _TotalsRow(label: 'Tax', value: sale.tax),
                            const Divider(height: 20),
                            _TotalsRow(label: 'Total', value: sale.totalAmount, bold: true),
                            _TotalsRow(label: 'Amount paid', value: sale.amountPaid),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReceiptPreviewScreen(sale: sale))),
                      icon: const Icon(Icons.print_outlined),
                      label: const Text('Print bill'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 100, child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _TotalsRow extends StatelessWidget {
  const _TotalsRow({required this.label, required this.value, this.bold = false});
  final String label;
  final double value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text('₹${value.toStringAsFixed(2)}', style: style),
        ],
      ),
    );
  }
}

class _EditBillResult {
  const _EditBillResult({required this.discount, required this.tax, required this.paymentMethod, required this.amountPaid});
  final double discount;
  final double tax;
  final PaymentMethod paymentMethod;
  final double amountPaid;
}

/// Header-only edit form -- discount, tax, payment method, amount paid.
/// Deliberately excludes line items/customer reassignment: changing what was
/// actually sold needs stock/FEFO re-validation, a bigger feature than "fix
/// a mistyped amount" -- void and re-ring the bill to change items.
class _EditBillSheet extends StatefulWidget {
  const _EditBillSheet({required this.sale});
  final Sale sale;

  @override
  State<_EditBillSheet> createState() => _EditBillSheetState();
}

class _EditBillSheetState extends State<_EditBillSheet> {
  late final _discountController = TextEditingController(text: widget.sale.discount.toStringAsFixed(2));
  late final _taxController = TextEditingController(text: widget.sale.tax.toStringAsFixed(2));
  late final _amountPaidController = TextEditingController(text: widget.sale.amountPaid.toStringAsFixed(2));
  late PaymentMethod _paymentMethod = widget.sale.paymentMethod;

  static const _selectablePaymentMethods = [
    PaymentMethod.cash,
    PaymentMethod.upi,
    PaymentMethod.upiCash,
    PaymentMethod.due,
  ];

  String _paymentLabel(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.card:
        return 'Card';
      case PaymentMethod.upi:
        return 'UPI';
      case PaymentMethod.other:
        return 'Other';
      case PaymentMethod.upiCash:
        return 'UPI + Cash';
      case PaymentMethod.due:
        return 'Due';
    }
  }

  @override
  void dispose() {
    _discountController.dispose();
    _taxController.dispose();
    _amountPaidController.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.pop(
      context,
      _EditBillResult(
        discount: double.tryParse(_discountController.text) ?? widget.sale.discount,
        tax: double.tryParse(_taxController.text) ?? widget.sale.tax,
        paymentMethod: _paymentMethod,
        amountPaid: double.tryParse(_amountPaidController.text) ?? widget.sale.amountPaid,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Edit ${widget.sale.invoiceNo}', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Only payment details can be changed here -- to change items sold, delete this bill and create a new one.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _discountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Discount'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _taxController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Tax'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Payment method', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _selectablePaymentMethods.map((method) {
              return ChoiceChip(
                label: Text(_paymentLabel(method)),
                selected: _paymentMethod == method,
                onSelected: (_) => setState(() => _paymentMethod = method),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountPaidController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount paid'),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(onPressed: _submit, child: const Text('Save changes')),
          ),
        ],
      ),
    );
  }
}
