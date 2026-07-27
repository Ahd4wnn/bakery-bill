import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../models/admin_customer.dart';
import '../../../services/admin_service.dart';
import '../../../services/auth_controller.dart';
import '../../../widgets/bounded_content.dart';
import '../../../widgets/export_format_dialog.dart';

/// Every customer across every bakery on the platform -- filterable by
/// bakery and by name/phone/email, exportable as CSV/Excel/PDF of whatever's
/// currently filtered.
class AdminCustomersTab extends ConsumerStatefulWidget {
  const AdminCustomersTab({super.key});

  @override
  ConsumerState<AdminCustomersTab> createState() => _AdminCustomersTabState();
}

class _AdminCustomersTabState extends ConsumerState<AdminCustomersTab> {
  final _searchController = TextEditingController();
  String _search = '';
  String? _bakeryId;
  DateTimeRange? _dateRange;
  bool _exporting = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  AdminCustomersQuery get _query => AdminCustomersQuery(
    bakeryId: _bakeryId,
    search: _search.isEmpty ? null : _search,
    fromDate: _dateRange?.start,
    toDate: _dateRange?.end,
  );

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: _dateRange,
    );
    if (picked != null) setState(() => _dateRange = picked);
  }

  String get _dateRangeLabel {
    if (_dateRange == null) return 'Any date';
    String fmt(DateTime d) => '${d.day}/${d.month}/${d.year}';
    return '${fmt(_dateRange!.start)} – ${fmt(_dateRange!.end)}';
  }

  Future<void> _export() async {
    final format = await showExportFormatDialog(context, title: 'Export customers as…');
    if (format == null || !mounted) return;
    setState(() => _exporting = true);
    try {
      final bytes = await ref
          .read(adminServiceProvider)
          .exportCustomers(
            bakeryId: _bakeryId,
            search: _search.isEmpty ? null : _search,
            fromDate: _dateRange?.start,
            toDate: _dateRange?.end,
            format: format,
          );
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              name: 'customers.${format.fileExtension}',
              mimeType: format.mimeType,
            ),
          ],
          subject: 'Bakery Billing customers export',
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(adminCustomersProvider(_query));
    final ownersAsync = ref.watch(ownersProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(adminCustomersProvider(_query).future),
      child: BoundedContent(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by name, phone, or email…',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _search = '');
                          },
                        )
                      : null,
                ),
                onChanged: (value) => setState(() => _search = value),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: ownersAsync.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, __) => const SizedBox.shrink(),
                      data: (owners) {
                        final bakeries = owners.where((o) => o.bakery != null).toList();
                        return DropdownButtonFormField<String?>(
                          initialValue: _bakeryId,
                          decoration: const InputDecoration(labelText: 'Bakery'),
                          items: [
                            const DropdownMenuItem(value: null, child: Text('All bakeries')),
                            ...bakeries.map(
                              (o) => DropdownMenuItem(
                                value: o.bakery!.id,
                                child: Text(o.bakery!.name, overflow: TextOverflow.ellipsis),
                              ),
                            ),
                          ],
                          onChanged: (value) => setState(() => _bakeryId = value),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Export',
                    onPressed: _exporting ? null : _export,
                    icon: _exporting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.file_download_outlined),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickDateRange,
                      icon: const Icon(Icons.date_range_outlined, size: 18),
                      label: Text(_dateRangeLabel),
                    ),
                    if (_dateRange != null)
                      IconButton(
                        tooltip: 'Clear date range',
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _dateRange = null),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: customersAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('$err')),
                data: (customers) => customers.isEmpty
                    ? const Center(child: Text('No customers match this filter.'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: customers.length,
                        itemBuilder: (context, index) => _CustomerCard(customer: customers[index]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.customer});
  final AdminCustomer customer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(customer.name, style: theme.textTheme.titleMedium),
                ),
                Chip(
                  label: Text(customer.bakeryName),
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.storefront_outlined, size: 16),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                customer.phone,
                customer.email,
                customer.address,
              ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 2),
            Text(
              'Owner: ${customer.ownerName}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}
