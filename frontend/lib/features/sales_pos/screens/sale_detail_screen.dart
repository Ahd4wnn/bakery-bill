import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../models/sale.dart';
import '../../../widgets/bounded_content.dart';
import 'receipt_preview_screen.dart';

/// Shown when a bill is tapped from a sales list -- an at-a-glance summary
/// (items, totals, customer, payment) before committing to the print flow,
/// rather than dropping straight into the printable PDF.
class SaleDetailScreen extends StatelessWidget {
  const SaleDetailScreen({super.key, required this.sale});

  final Sale sale;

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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat('d MMM yyyy, h:mm a');

    return Scaffold(
      appBar: AppBar(title: Text(sale.invoiceNo)),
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
