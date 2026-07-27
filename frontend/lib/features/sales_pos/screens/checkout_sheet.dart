import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/offline/connectivity_provider.dart';
import '../../../core/offline/offline_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/bakery_details.dart';
import '../../../models/sale.dart';
import '../../../services/auth_controller.dart';
import '../../../services/bakery_service.dart';
import '../../../services/customer_service.dart';
import '../../../services/sale_service.dart';
import 'new_sale_tab.dart';
import 'receipt_preview_screen.dart';

/// Card and Other are dropped from the picker -- this bakery only ever takes
/// cash or UPI in practice, and a shorter list is faster to tap at the
/// counter. The enum keeps every value (existing sale history still needs
/// to render old Card/Other sales), only the *selectable* set is narrowed.
const _selectablePaymentMethods = [
  PaymentMethod.cash,
  PaymentMethod.upi,
  PaymentMethod.upiCash,
  PaymentMethod.due,
];

class CheckoutSheet extends ConsumerStatefulWidget {
  const CheckoutSheet({super.key, required this.cart});

  final List<CartEntry> cart;

  @override
  ConsumerState<CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends ConsumerState<CheckoutSheet> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _discountController = TextEditingController(text: '0');
  final _taxController = TextEditingController(text: '0');
  final _cashAmountController = TextEditingController();
  final _upiAmountController = TextEditingController();
  PaymentMethod _paymentMethod = PaymentMethod.cash;
  bool _submitting = false;
  bool _autoFilling = false;
  String? _error;

  /// Cached from the last `build()` -- read (not watched) by `_submit` and
  /// the split-amount listeners, which run outside the widget tree's build
  /// phase. By the time a user can tap anything the bakery details have
  /// already loaded at least once, since this sheet only opens from a
  /// screen that already needed them.
  BakeryDetails? _bakery;

  double get _subtotal => widget.cart.fold(0, (sum, e) => sum + e.product.unitPrice * e.quantity);
  double get _discount => double.tryParse(_discountController.text) ?? 0;
  double get _manualTax => double.tryParse(_taxController.text) ?? 0;

  /// GST is a single bakery-wide on/off switch set by the Owner in
  /// Settings -- some bakeries aren't GST-registered at all, so this either
  /// applies one rate to the whole bill or contributes nothing.
  double get _autoGst => (_bakery != null && _bakery!.gstEnabled) ? _subtotal * _bakery!.gstRate / 100 : 0;

  /// What's actually sent to the server as "tax" -- the backend only stores
  /// one flat figure, so the auto-computed GST is folded into it while the
  /// UI still shows the two components separately for clarity.
  double get _tax => _manualTax + _autoGst;
  double get _total => _subtotal - _discount + _tax;

  double get _amountPaid {
    if (_paymentMethod == PaymentMethod.upiCash) {
      return (double.tryParse(_cashAmountController.text) ?? 0) + (double.tryParse(_upiAmountController.text) ?? 0);
    }
    if (_paymentMethod == PaymentMethod.due) return 0;
    return _total;
  }

  @override
  void initState() {
    super.initState();
    _cashAmountController.addListener(_onCashChanged);
    _upiAmountController.addListener(_onUpiChanged);
  }

  @override
  void dispose() {
    for (final c in [_nameController, _phoneController, _discountController, _taxController, _cashAmountController, _upiAmountController]) {
      c.dispose();
    }
    super.dispose();
  }

  // The two split fields stay in lockstep: typing one always assigns the
  // remainder of the total to the other, so the cashier never has to do the
  // subtraction themselves. `_autoFilling` stops the assignment from
  // re-triggering the listener it just fed.
  void _onCashChanged() {
    if (_autoFilling || _paymentMethod != PaymentMethod.upiCash) return;
    final cash = double.tryParse(_cashAmountController.text) ?? 0;
    final remaining = (_total - cash).clamp(0, double.infinity);
    _autoFilling = true;
    _upiAmountController.text = remaining.toStringAsFixed(2);
    _autoFilling = false;
    setState(() {});
  }

  void _onUpiChanged() {
    if (_autoFilling || _paymentMethod != PaymentMethod.upiCash) return;
    final upi = double.tryParse(_upiAmountController.text) ?? 0;
    final remaining = (_total - upi).clamp(0, double.infinity);
    _autoFilling = true;
    _cashAmountController.text = remaining.toStringAsFixed(2);
    _autoFilling = false;
    setState(() {});
  }

  void _selectPaymentMethod(PaymentMethod method) {
    setState(() {
      _paymentMethod = method;
      if (method == PaymentMethod.upiCash && _upiAmountController.text.isEmpty && _cashAmountController.text.isEmpty) {
        // Sensible default so the QR is immediately useful: assume it's all
        // UPI until the cashier says otherwise.
        _autoFilling = true;
        _upiAmountController.text = _total.toStringAsFixed(2);
        _cashAmountController.text = '0.00';
        _autoFilling = false;
      }
    });
  }

  bool get _hasCustomerInfo => _nameController.text.trim().isNotEmpty;

  String? _validateBeforeSubmit() {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (_paymentMethod == PaymentMethod.due) {
      if (name.isEmpty || phone.isEmpty) {
        return "Due sales need the customer's name and phone number so you can follow up.";
      }
    }
    if (phone.isNotEmpty && phone.length != 10) {
      return 'Enter a valid 10-digit phone number.';
    }
    return null;
  }

  Future<void> _submit() async {
    final validationError = _validateBeforeSubmit();
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final name = _hasCustomerInfo ? _nameController.text.trim() : null;
    final phone = _hasCustomerInfo ? _phoneController.text.trim() : null;
    try {
      // Pre-checking connectivity is only a fast-path to skip a doomed
      // network round-trip when we already know there's no connection --
      // the real decision is made below: if the online attempt fails with a
      // connectivity error (network up but *our* server unreachable is just
      // as offline in practice as no network at all), we still fall back to
      // queuing instead of surfacing an error.
      final knownOffline = !ref.read(isOnlineProvider);
      Sale sale;
      if (knownOffline) {
        sale = await _queueOffline(name, phone);
      } else {
        try {
          String? customerId;
          if (name != null) {
            final customer = await ref.read(customerServiceProvider).createCustomer(name: name, phone: phone);
            customerId = customer.id;
          }
          sale = await ref.read(saleServiceProvider).createSale(
                customerId: customerId,
                items: widget.cart.map((e) => CartLine(productId: e.product.id, quantity: e.quantity)).toList(),
                discount: _discount,
                tax: _tax,
                paymentMethod: _paymentMethod,
                amountPaid: _amountPaid,
              );
          ref.invalidate(salesProvider);
        } on ApiException catch (e) {
          if (!e.isConnectivityError) rethrow;
          sale = await _queueOffline(name, phone);
        }
      }
      if (mounted) {
        Navigator.pop(context, true);
        Navigator.push(context, MaterialPageRoute(builder: (_) => ReceiptPreviewScreen(sale: sale)));
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<Sale> _queueOffline(String? name, String? phone) {
    return OfflineRepository().queueSale(
      newCustomerName: name,
      newCustomerPhone: phone,
      items: widget.cart
          .map((e) => PendingCartLine(
                productId: e.product.id,
                productName: e.product.name,
                unit: e.product.unit,
                unitPrice: e.product.unitPrice,
                quantity: e.quantity,
              ))
          .toList(),
      discount: _discount,
      tax: _tax,
      paymentMethod: _paymentMethod,
      amountPaid: _amountPaid,
    );
  }

  double get _upiQrAmount => _paymentMethod == PaymentMethod.upiCash ? (double.tryParse(_upiAmountController.text) ?? 0) : _total;

  bool get _showQr => _paymentMethod == PaymentMethod.upi || _paymentMethod == PaymentMethod.upiCash;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    _bakery = ref.watch(bakeryDetailsProvider).valueOrNull ?? _bakery;
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.checkout, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              Text(l10n.whatTheyBought, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              ...widget.cart.map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(child: Text(e.product.name)),
                      Text('${e.quantity} ${e.product.unit} × ₹${e.product.unitPrice.toStringAsFixed(2)}'),
                      const SizedBox(width: 12),
                      Text('₹${(e.product.unitPrice * e.quantity).toStringAsFixed(2)}'),
                    ],
                  ),
                ),
              ),
              const Divider(height: 32),
              Row(
                children: [
                  Expanded(child: Text(l10n.customerName, style: Theme.of(context).textTheme.titleSmall)),
                  Text(
                    _paymentMethod == PaymentMethod.due ? 'Required for Due' : 'Optional',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: _nameController, decoration: InputDecoration(labelText: l10n.customerName))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                      decoration: InputDecoration(labelText: l10n.phoneNumber, counterText: ''),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _discountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l10n.discount),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _taxController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l10n.tax),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              if (_autoGst > 0) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'GST (${_bakery?.gstRate.toStringAsFixed(0) ?? ''}%)',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                    Text('₹${_autoGst.toStringAsFixed(2)}', style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Text(l10n.paymentMethod, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _selectablePaymentMethods.map((method) {
                  return ChoiceChip(
                    label: Text(_paymentLabel(l10n, method), style: const TextStyle(fontSize: 16)),
                    selected: _paymentMethod == method,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    onSelected: (_) => _selectPaymentMethod(method),
                  );
                }).toList(),
              ),
              if (_paymentMethod == PaymentMethod.upiCash) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cashAmountController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: l10n.cash),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _upiAmountController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: l10n.upi),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Enter either amount -- the other fills in automatically.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline),
                  ),
                ),
              ],
              if (_showQr) ...[
                const SizedBox(height: 16),
                _InlineUpiQr(amount: _upiQrAmount),
              ],
              if (_paymentMethod != PaymentMethod.due) ...[
                const SizedBox(height: 12),
                Text(l10n.amountPaid, style: Theme.of(context).textTheme.bodyMedium),
                Text('₹${_amountPaid.toStringAsFixed(2)}', style: Theme.of(context).textTheme.titleMedium),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l10n.total, style: Theme.of(context).textTheme.titleLarge),
                  Text('₹${_total.toStringAsFixed(2)}', style: Theme.of(context).textTheme.headlineSmall),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  style: FilledButton.styleFrom(textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(l10n.completeSale),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _paymentLabel(AppLocalizations l10n, PaymentMethod method) {
    switch (method) {
      case PaymentMethod.cash:
        return l10n.cash;
      case PaymentMethod.card:
        return l10n.card;
      case PaymentMethod.upi:
        return l10n.upi;
      case PaymentMethod.other:
        return l10n.other;
      case PaymentMethod.upiCash:
        return l10n.upiCash;
      case PaymentMethod.due:
        return l10n.due;
    }
  }
}

/// Renders directly in the sheet the moment UPI or UPI+Cash is picked --
/// no extra tap needed, and it stays in sync as the split amount changes.
class _InlineUpiQr extends ConsumerWidget {
  const _InlineUpiQr({required this.amount});
  final double amount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final bakeryAsync = ref.watch(bakeryDetailsProvider);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: bakeryAsync.when(
          loading: () => const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator())),
          error: (err, _) => Text('$err', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          data: (bakery) {
            final upiId = bakery.upiId?.trim();
            if (upiId == null || upiId.isEmpty) {
              return Text(l10n.addUpiIdFirst, style: TextStyle(color: Theme.of(context).colorScheme.error));
            }
            if (amount <= 0) {
              return Text(l10n.enterUpiAmountFirst, style: TextStyle(color: Theme.of(context).colorScheme.outline));
            }
            final uri = Uri(
              scheme: 'upi',
              host: 'pay',
              queryParameters: {
                'pa': upiId,
                'pn': bakery.name,
                'am': amount.toStringAsFixed(2),
                'cu': 'INR',
                'tn': 'Bakery bill',
              },
            );
            return Column(
              children: [
                Text(l10n.scanToPay, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 12),
                QrImageView(data: uri.toString(), size: 180),
                const SizedBox(height: 12),
                Text('₹${amount.toStringAsFixed(2)}', style: Theme.of(context).textTheme.headlineSmall),
                Text(upiId, style: Theme.of(context).textTheme.bodyMedium),
              ],
            );
          },
        ),
      ),
    );
  }
}
