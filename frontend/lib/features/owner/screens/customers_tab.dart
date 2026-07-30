import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/app_user.dart';
import '../../../models/customer.dart';
import '../../../services/auth_controller.dart';
import '../../../services/customer_service.dart';
import '../../../widgets/bounded_content.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/top_banner.dart';
import 'customer_detail_screen.dart';

/// Per-bakery customer directory -- shared by Owner, Production Staff, and
/// Salesperson dashboards (each sees only their own bakery's customers).
class CustomersTab extends ConsumerStatefulWidget {
  const CustomersTab({super.key});

  @override
  ConsumerState<CustomersTab> createState() => _CustomersTabState();
}

class _CustomersTabState extends ConsumerState<CustomersTab> {
  final _searchController = TextEditingController();
  String? _search;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _editCustomer(Customer customer) async {
    final nameController = TextEditingController(text: customer.name);
    final phoneController = TextEditingController(text: customer.phone ?? '');
    final emailController = TextEditingController(text: customer.email ?? '');
    final addressController = TextEditingController(text: customer.address ?? '');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit customer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Name')),
            TextField(controller: phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
            TextField(controller: emailController, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
            TextField(controller: addressController, decoration: const InputDecoration(labelText: 'Address')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(customerServiceProvider).updateCustomer(
            customer.id,
            name: nameController.text.trim(),
            phone: phoneController.text.trim(),
            email: emailController.text.trim(),
            address: addressController.text.trim(),
          );
      ref.invalidate(customersProvider);
      if (mounted) showTopBanner(context, message: 'Customer updated.', icon: Icons.check_circle_outline);
    } on ApiException catch (e) {
      if (mounted) showTopBanner(context, message: e.message, icon: Icons.error_outline, isError: true);
    }
  }

  Future<void> _deleteCustomer(Customer customer) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete ${customer.name}?',
      message: 'Their past bills stay on record (just no longer linked to this customer). This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(customerServiceProvider).deleteCustomer(customer.id);
      ref.invalidate(customersProvider);
      if (mounted) showTopBanner(context, message: 'Customer deleted.', icon: Icons.check_circle_outline);
    } on ApiException catch (e) {
      if (mounted) showTopBanner(context, message: e.message, icon: Icons.error_outline, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customersProvider(_search));
    final isOwner = ref.watch(authControllerProvider).user?.role == AppRole.owner;

    return RefreshIndicator(
      onRefresh: () => ref.refresh(customersProvider(_search).future),
      child: BoundedContent(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(hintText: 'Search by name or phone…', prefixIcon: Icon(Icons.search)),
                onChanged: (value) => setState(() => _search = value.isEmpty ? null : value),
              ),
            ),
            Expanded(
              child: customersAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('$err')),
                data: (customers) => customers.isEmpty
                    ? const Center(child: Text('No customers yet.'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: customers.length,
                        itemBuilder: (context, index) {
                          final customer = customers[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(child: Text(customer.name.characters.first.toUpperCase())),
                              title: Text(customer.name),
                              subtitle: Text([customer.phone, customer.email].whereType<String>().join(' · ')),
                              trailing: isOwner
                                  ? PopupMenuButton<String>(
                                      onSelected: (action) {
                                        if (action == 'edit') _editCustomer(customer);
                                        if (action == 'delete') _deleteCustomer(customer);
                                      },
                                      itemBuilder: (context) => const [
                                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                                      ],
                                    )
                                  : null,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => CustomerDetailScreen(customerId: customer.id)),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
