import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/category.dart';
import 'auth_controller.dart';

final categoryServiceProvider = Provider<CategoryService>((ref) => CategoryService(ref.read(dioProvider)));

final categoriesProvider = FutureProvider.autoDispose<List<Category>>((ref) {
  return ref.read(categoryServiceProvider).listCategories();
});

class CategoryService {
  CategoryService(this._dio);
  final Dio _dio;

  Future<List<Category>> listCategories() async {
    final response = await _dio.get('/categories');
    return (response.data as List).map((e) => Category.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createCategory({required String name, String? color, String? icon}) {
    return apiGuard(
      () => _dio.post('/categories', data: {
        'name': name,
        if (color != null) 'color': color,
        if (icon != null) 'icon': icon,
      }),
    );
  }

  Future<void> updateCategory(String id, {String? name, String? color, String? icon}) {
    return apiGuard(
      () => _dio.patch('/categories/$id', data: {
        if (name != null) 'name': name,
        if (color != null) 'color': color,
        if (icon != null) 'icon': icon,
      }),
    );
  }

  Future<void> deleteCategory(String id) {
    return apiGuard(() => _dio.delete('/categories/$id'));
  }
}
