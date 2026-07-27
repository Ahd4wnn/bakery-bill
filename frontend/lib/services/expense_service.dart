import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/expense.dart';
import 'auth_controller.dart';

final expenseServiceProvider = Provider<ExpenseService>((ref) => ExpenseService(ref.read(dioProvider)));

final expensesProvider = FutureProvider.autoDispose<List<Expense>>((ref) {
  return ref.read(expenseServiceProvider).listExpenses();
});

class ExpenseService {
  ExpenseService(this._dio);
  final Dio _dio;

  Future<List<Expense>> listExpenses() async {
    final response = await _dio.get('/expenses');
    return (response.data as List).map((e) => Expense.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createExpense({required String category, required double amount, String? description, DateTime? date}) {
    return apiGuard(
      () => _dio.post('/expenses', data: {
        'category': category,
        'amount': amount,
        if (description != null && description.isNotEmpty) 'description': description,
        if (date != null) 'date': date.toIso8601String(),
      }),
    );
  }

  Future<void> deleteExpense(String id) {
    return apiGuard(() => _dio.delete('/expenses/$id'));
  }
}
