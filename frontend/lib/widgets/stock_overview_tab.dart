import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/production/widgets/production_insights.dart';
import '../services/product_service.dart';
import 'bounded_content.dart';
import 'offline_banner.dart';

/// Shared "Overview" tab for the Production and Sales workspaces -- an
/// at-a-glance stock read (health split + category mix), reusing the same
/// insights card already shown inline on the Products tab.
class StockOverviewTab extends ConsumerWidget {
  const StockOverviewTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider(const ProductsQuery()));
    return RefreshIndicator(
      onRefresh: () => ref.refresh(productsProvider(const ProductsQuery()).future),
      child: BoundedContent(
        maxWidth: 900,
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          children: [
            const OfflineBanner(),
            const SizedBox(height: 8),
            productsAsync.when(
              loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
              error: (err, _) => Padding(padding: const EdgeInsets.all(16), child: Text('$err')),
              data: (products) => products.isEmpty
                  ? const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No products yet.')))
                  : ProductionInsights(products: products),
            ),
          ],
        ),
      ),
    );
  }
}
