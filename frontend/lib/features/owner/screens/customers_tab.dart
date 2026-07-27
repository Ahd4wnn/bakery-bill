import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/customer_service.dart';
import '../../../widgets/bounded_content.dart';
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

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customersProvider(_search));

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
