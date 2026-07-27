import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../services/auth_controller.dart';
import '../../../services/expense_service.dart';
import '../../../widgets/bounded_content.dart';

class ExpensesTab extends ConsumerWidget {
  const ExpensesTab({super.key});

  Future<void> _addExpense(BuildContext context, WidgetRef ref) async {
    final categoryController = TextEditingController();
    final amountController = TextEditingController();
    final descriptionController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add expense'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: categoryController, decoration: const InputDecoration(labelText: 'Category')),
            TextField(controller: amountController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount (₹)')),
            TextField(controller: descriptionController, decoration: const InputDecoration(labelText: 'Description (optional)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add')),
        ],
      ),
    );

    if (confirmed != true || categoryController.text.isEmpty || amountController.text.isEmpty) return;
    try {
      await ref.read(expenseServiceProvider).createExpense(
            category: categoryController.text.trim(),
            amount: double.parse(amountController.text),
            description: descriptionController.text.trim(),
          );
      ref.invalidate(expensesProvider);
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expensesAsync = ref.watch(expensesProvider);
    final df = DateFormat('d MMM yyyy');

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(expensesProvider.future),
        child: BoundedContent(
          child: expensesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('$err')),
            data: (expenses) {
              final total = expenses.fold<double>(0, (sum, e) => sum + e.amount);
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total expenses', style: Theme.of(context).textTheme.titleMedium),
                        Text('₹${total.toStringAsFixed(2)}', style: Theme.of(context).textTheme.titleLarge),
                      ],
                    ),
                  ),
                  Expanded(
                    child: expenses.isEmpty
                        ? const Center(child: Text('No expenses recorded.'))
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                            itemCount: expenses.length,
                            itemBuilder: (context, index) {
                              final expense = expenses[index];
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  title: Text(expense.category),
                                  subtitle: Text('${df.format(expense.date)} · added by ${expense.addedByName}${expense.description != null ? ' · ${expense.description}' : ''}'),
                                  trailing: Text('₹${expense.amount.toStringAsFixed(2)}'),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addExpense(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
    );
  }
}
