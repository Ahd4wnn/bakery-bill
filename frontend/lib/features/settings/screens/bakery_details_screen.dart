import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/auth_controller.dart';
import '../../../services/bakery_service.dart';

/// UPI VPA shape is `identifier@handle` (e.g. `name@okhdfcbank`). This only
/// checks the *shape* is plausible -- confirming the ID is real and belongs
/// to this bakery would need a payment aggregator's VPA-validation API
/// (Razorpay/Cashfree etc.), which needs the owner's own merchant credentials
/// and isn't something to fake or wire up without them.
final _upiIdFormat = RegExp(r'^[\w.\-]{2,256}@[a-zA-Z][a-zA-Z0-9]{1,64}$');

/// Owner-only editor for the bakery's own profile -- name, contact details,
/// and the UPI ID used to generate a pay-by-QR code at checkout.
class BakeryDetailsScreen extends ConsumerStatefulWidget {
  const BakeryDetailsScreen({super.key});

  @override
  ConsumerState<BakeryDetailsScreen> createState() => _BakeryDetailsScreenState();
}

class _BakeryDetailsScreenState extends ConsumerState<BakeryDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _upiId = TextEditingController();
  final _gstRate = TextEditingController(text: '5');
  bool _gstEnabled = true;
  bool _loaded = false;
  bool _saving = false;
  String? _error;
  String? _saved;
  bool? _upiFormatOk;

  void _populate(dynamic bakery) {
    _name.text = bakery.name;
    _address.text = bakery.address ?? '';
    _phone.text = bakery.phone ?? '';
    _email.text = bakery.email ?? '';
    _upiId.text = bakery.upiId ?? '';
    _gstEnabled = bakery.gstEnabled;
    _gstRate.text = bakery.gstRate.toString();
    _loaded = true;
  }

  @override
  void dispose() {
    for (final c in [_name, _address, _phone, _email, _upiId, _gstRate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
      _saved = null;
    });
    try {
      await ref.read(bakeryServiceProvider).updateMyBakery(
            name: _name.text.trim(),
            address: _address.text.trim(),
            phone: _phone.text.trim(),
            email: _email.text.trim(),
            upiId: _upiId.text.trim(),
            gstEnabled: _gstEnabled,
            gstRate: double.tryParse(_gstRate.text) ?? 5,
          );
      ref.invalidate(bakeryDetailsProvider);
      setState(() => _saved = 'Saved.');
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bakeryAsync = ref.watch(bakeryDetailsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.bakeryDetails)),
      body: bakeryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('$err')),
        data: (bakery) {
          if (!_loaded) _populate(bakery);
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextFormField(
                  controller: _name,
                  decoration: InputDecoration(labelText: l10n.bakeryName),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(controller: _address, decoration: InputDecoration(labelText: l10n.address), maxLines: 2),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                  decoration: InputDecoration(labelText: l10n.phone, counterText: ''),
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.isEmpty) return null;
                    if (t.length != 10) return 'Enter a valid 10-digit phone number';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(labelText: l10n.email),
                ),
                const Divider(height: 32),
                Text(l10n.paymentMethod, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _upiId,
                        decoration: InputDecoration(
                          labelText: l10n.upiId,
                          hintText: 'yourbakery@okhdfcbank',
                          helperText: 'Used to generate the QR code shown at checkout',
                          helperMaxLines: 2,
                        ),
                        onChanged: (_) => setState(() => _upiFormatOk = null),
                        validator: (v) {
                          final t = v?.trim() ?? '';
                          if (t.isEmpty) return null;
                          return _upiIdFormat.hasMatch(t) ? null : 'Doesn\'t look like a UPI ID (expected name@bank)';
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: OutlinedButton(
                        onPressed: () {
                          final t = _upiId.text.trim();
                          setState(() => _upiFormatOk = t.isNotEmpty && _upiIdFormat.hasMatch(t));
                        },
                        child: const Text('Check'),
                      ),
                    ),
                  ],
                ),
                if (_upiFormatOk != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        _upiFormatOk! ? Icons.check_circle_outline : Icons.error_outline,
                        size: 16,
                        color: _upiFormatOk! ? Colors.green : Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _upiFormatOk!
                              ? 'Format looks valid. (This checks the shape only -- it can\'t confirm the ID is real without a payment gateway.)'
                              : 'Doesn\'t look like a valid UPI ID -- expected something like name@bank.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: _upiFormatOk! ? Colors.green : Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(height: 32),
                Text('Tax', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(
                  'Off entirely for bakeries that don\'t register for GST -- no tax is added to any bill.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.outline),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('GST applicable'),
                        value: _gstEnabled,
                        onChanged: (value) => setState(() => _gstEnabled = value),
                      ),
                    ),
                    if (_gstEnabled)
                      SizedBox(
                        width: 90,
                        child: TextFormField(
                          controller: _gstRate,
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'GST %'),
                        ),
                      ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                if (_saved != null) ...[
                  const SizedBox(height: 16),
                  Text(_saved!, style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(l10n.save),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
