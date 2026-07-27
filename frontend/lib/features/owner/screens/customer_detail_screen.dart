import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../services/customer_service.dart';

final _customerDetailProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, id) {
  return ref.read(customerServiceProvider).getCustomerDetail(id);
});

class CustomerDetailScreen extends ConsumerWidget {
  const CustomerDetailScreen({super.key, required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(_customerDetailProvider(customerId));
    final df = DateFormat('d MMM yyyy, h:mm a');

    return Scaffold(
      appBar: AppBar(title: const Text('Customer')),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('$err')),
        data: (data) {
          final sales = (data['sales'] as List).cast<Map<String, dynamic>>();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(data['name'] as String, style: Theme.of(context).textTheme.headlineSmall),
              if (data['phone'] != null) Text(data['phone'] as String),
              if (data['email'] != null) Text(data['email'] as String),
              if (data['address'] != null) Text(data['address'] as String),
              const Divider(height: 32),
              Text('Purchase history', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (sales.isEmpty) const Text('No purchases yet.'),
              ...sales.map(
                (sale) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(sale['invoiceNo'] as String),
                    subtitle: Text(df.format(DateTime.parse(sale['createdAt'] as String).toLocal())),
                    trailing: Text('₹${double.parse(sale['totalAmount'].toString()).toStringAsFixed(2)}'),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
