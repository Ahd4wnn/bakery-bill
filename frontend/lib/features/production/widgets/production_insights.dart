import 'package:flutter/material.dart';

import '../../../models/product.dart';
import '../../../theme.dart';
import '../../../widgets/proportion_bar.dart';

/// A compact, collapsible "at a glance" visual read of whatever product list
/// is currently on screen -- stock health split and category mix. Purely
/// derived client-side from the already-fetched products, so it updates
/// live as search/filter narrows the list, with no extra API calls.
class ProductionInsights extends StatefulWidget {
  const ProductionInsights({super.key, required this.products});

  final List<Product> products;

  @override
  State<ProductionInsights> createState() => _ProductionInsightsState();
}

class _ProductionInsightsState extends State<ProductionInsights> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    if (widget.products.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final total = widget.products.length;
    final outOfStock = widget.products.where((p) => p.currentStock <= 0).length;
    final lowStock = widget.products.where((p) => p.isLowStock && p.currentStock > 0).length;
    final healthy = total - outOfStock - lowStock;

    final categoryCounts = <String, int>{};
    for (final p in widget.products) {
      final name = p.category?.name ?? 'Uncategorized';
      categoryCounts[name] = (categoryCounts[name] ?? 0) + 1;
    }
    final sortedCategories = categoryCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Icon(Icons.insights_outlined, color: colorScheme.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Stock insights', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                  ),
                  Text('$total item${total == 1 ? '' : 's'}', style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant)),
                  Icon(_expanded ? Icons.expand_less : Icons.expand_more, color: colorScheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth > 520;
                  final health = _StockHealthSection(healthy: healthy, lowStock: lowStock, outOfStock: outOfStock);
                  final categories = _CategoryMixSection(entries: sortedCategories);

                  if (!wide) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [health, const SizedBox(height: 20), categories],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: health),
                      const SizedBox(width: 28),
                      Expanded(child: categories),
                    ],
                  );
                },
              ),
            ),
            crossFadeState: _expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),
        ],
      ),
    );
  }
}

class _StockHealthSection extends StatelessWidget {
  const _StockHealthSection({required this.healthy, required this.lowStock, required this.outOfStock});
  final int healthy;
  final int lowStock;
  final int outOfStock;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Stock health', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        ProportionBar(
          segments: [
            Segment('Healthy', healthy, ChartColors.statusGood),
            Segment('Low stock', lowStock, ChartColors.statusWarning),
            Segment('Out of stock', outOfStock, ChartColors.statusCritical),
          ],
        ),
      ],
    );
  }
}

/// Horizontal bars sized by product count, animated in on first build --
/// a quick visual read of which categories carry the most of the catalog.
class _CategoryMixSection extends StatelessWidget {
  const _CategoryMixSection({required this.entries});
  final List<MapEntry<String, int>> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = entries.take(6).toList();
    final maxValue = top.isEmpty ? 1 : top.first.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('By category', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        for (var i = 0; i < top.length; i++) ...[
          _CategoryBarRow(
            label: top[i].key,
            value: top[i].value,
            fraction: top[i].value / maxValue,
            color: ChartColors.categorical[i % ChartColors.categorical.length],
          ),
          if (i != top.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _CategoryBarRow extends StatelessWidget {
  const _CategoryBarRow({required this.label, required this.value, required this.fraction, required this.color});
  final String label;
  final int value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
        ),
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
                  FractionallySizedBox(
                    widthFactor: animatedFraction.clamp(0, 1),
                    child: Container(height: 8, color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: 28,
          child: Text('$value', textAlign: TextAlign.right, style: theme.textTheme.bodySmall),
        ),
      ],
    );
  }
}
