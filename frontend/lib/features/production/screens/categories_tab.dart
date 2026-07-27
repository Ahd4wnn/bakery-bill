import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/category.dart';
import '../../../services/auth_controller.dart';
import '../../../services/category_service.dart';
import '../../../theme.dart';
import '../../../widgets/bounded_content.dart';
import '../../../widgets/confirm_dialog.dart';

class CategoriesTab extends ConsumerWidget {
  const CategoriesTab({super.key});

  Future<void> _addOrEditCategory(BuildContext context, WidgetRef ref, {Category? existing}) async {
    final controller = TextEditingController(text: existing?.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add category' : 'Rename category'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      final service = ref.read(categoryServiceProvider);
      if (existing == null) {
        await service.createCategory(name: name);
      } else {
        await service.updateCategory(existing.id, name: name);
      }
      ref.invalidate(categoriesProvider);
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _deleteCategory(BuildContext context, WidgetRef ref, Category category) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete "${category.name}"?',
      message: category.productCount > 0
          ? '${category.productCount} product(s) will become uncategorized.'
          : 'This category has no products.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(categoryServiceProvider).deleteCategory(category.id);
      ref.invalidate(categoriesProvider);
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(categoriesProvider.future),
        child: categoriesAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('$err')),
          data: (categories) => BoundedContent(
            child: categories.isEmpty
                ? const Center(child: Text('No categories yet. Tap + to add one.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    itemCount: categories.length + (categories.length > 1 ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (categories.length > 1) {
                        if (index == 0) return _CategoryDistributionCard(categories: categories);
                        index -= 1;
                      }
                      final category = categories[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(child: Text(category.name.characters.first.toUpperCase())),
                          title: Text(category.name),
                          subtitle: Text('${category.productCount} product(s)'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _addOrEditCategory(context, ref, existing: category),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _deleteCategory(context, ref, category),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEditCategory(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Category'),
      ),
    );
  }
}

/// Ranked horizontal bars showing how the catalog splits across categories --
/// an at-a-glance read of which categories carry the most products, before
/// scrolling the plain list below.
class _CategoryDistributionCard extends StatelessWidget {
  const _CategoryDistributionCard({required this.categories});
  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sorted = [...categories]..sort((a, b) => b.productCount.compareTo(a.productCount));
    final top = sorted.take(6).toList();
    final maxCount = top.isEmpty || top.first.productCount == 0 ? 1 : top.first.productCount;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.pie_chart_outline, color: theme.colorScheme.primary, size: 18),
                const SizedBox(width: 8),
                Text('Catalog distribution', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < top.length; i++) ...[
              _DistributionBarRow(
                label: top[i].name,
                count: top[i].productCount,
                fraction: top[i].productCount / maxCount,
                color: ChartColors.categorical[i % ChartColors.categorical.length],
              ),
              if (i != top.length - 1) const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _DistributionBarRow extends StatelessWidget {
  const _DistributionBarRow({required this.label, required this.count, required this.fraction, required this.color});
  final String label;
  final int count;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(width: 110, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall)),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraction),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (context, animatedFraction, _) => Stack(
                children: [
                  Container(height: 8, color: theme.colorScheme.surfaceContainerHighest),
                  FractionallySizedBox(widthFactor: animatedFraction.clamp(0, 1), child: Container(height: 8, color: color)),
                ],
              ),
            ),
          ),
        ),
        SizedBox(width: 28, child: Text('$count', textAlign: TextAlign.right, style: theme.textTheme.bodySmall)),
      ],
    );
  }
}
