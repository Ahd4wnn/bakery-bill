import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/offline/offline_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/product.dart';
import '../../../services/product_service.dart';
import '../../../widgets/bounded_content.dart';
import '../../../widgets/offline_banner.dart';
import '../../../widgets/voice_search_button.dart';
import '../widgets/production_insights.dart';
import 'bulk_upload_screen.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';
import 'quick_add_product_screen.dart';

/// Merges the server's product list with anything queued offline but not
/// yet synced, so a product added while the server was unreachable shows up
/// immediately instead of appearing to have vanished until sync catches up.
final _mergedProductsProvider = FutureProvider.autoDispose.family<List<Product>, ProductsQuery>((ref, query) async {
  final serverProducts = await ref.watch(productsProvider(query).future);
  final pendingProducts = await OfflineRepository().readPendingProducts();
  return [...pendingProducts, ...serverProducts];
});

/// Shown on both the Production Unit dashboard (full management) and the
/// Owner dashboard (manageable: true) -- some bakery owners run solo without
/// separate production staff, so Owners need the same full CRUD here too.
class ProductsTab extends ConsumerStatefulWidget {
  const ProductsTab({super.key, this.manageable = true});

  final bool manageable;

  @override
  ConsumerState<ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends ConsumerState<ProductsTab> {
  final _searchController = TextEditingController();
  String _search = '';
  String? _categoryId;
  bool _lowStockOnly = false;
  bool _includeInactive = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  ProductsQuery get _query => ProductsQuery(
        search: _search.isEmpty ? null : _search,
        categoryId: _categoryId,
        lowStockOnly: _lowStockOnly,
        includeInactive: _includeInactive,
      );

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(_mergedProductsProvider(_query));
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(productsProvider(_query).future),
        child: BoundedContent(
          maxWidth: 900,
          child: Column(
            children: [
              const OfflineBanner(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: l10n.searchProducts,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        VoiceSearchButton(onResult: (text) {
                          _searchController.text = text;
                          setState(() => _search = text);
                        }),
                        IconButton(
                          icon: PopupMenuButton<String>(
                            icon: const Icon(Icons.filter_list),
                            onSelected: (value) {
                              setState(() {
                                if (value == 'low') _lowStockOnly = !_lowStockOnly;
                                if (value == 'inactive') _includeInactive = !_includeInactive;
                              });
                            },
                            itemBuilder: (context) => [
                              CheckedPopupMenuItem(value: 'low', checked: _lowStockOnly, child: const Text('Low stock only')),
                              CheckedPopupMenuItem(value: 'inactive', checked: _includeInactive, child: const Text('Include inactive')),
                            ],
                          ),
                          onPressed: null,
                        ),
                      ],
                    ),
                  ),
                  onChanged: (value) => setState(() => _search = value),
                ),
              ),
              if (widget.manageable)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final created = await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const QuickAddProductScreen()),
                            );
                            if (created != null) ref.invalidate(productsProvider);
                          },
                          icon: const Icon(Icons.bolt),
                          label: Text(l10n.quickAdd),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final uploaded = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(builder: (_) => const BulkUploadScreen()),
                            );
                            if (uploaded == true) ref.invalidate(productsProvider);
                          },
                          icon: const Icon(Icons.upload_file_outlined),
                          label: Text(l10n.bulkUpload),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: productsAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Center(child: Text('$err')),
                  data: (products) => products.isEmpty
                      ? const Center(child: Text('No products found.'))
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            // 1 column on a narrow phone, up to 4 as the
                            // available width grows (tablet/desktop/web) --
                            // fixed at 2 wasted most of the screen on wider
                            // devices.
                            final columns = (constraints.maxWidth / 200).floor().clamp(1, 4);
                            return CustomScrollView(
                              slivers: [
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: ProductionInsights(products: products),
                                  ),
                                ),
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                                  sliver: SliverGrid(
                                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: columns,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: 0.85,
                                    ),
                                    delegate: SliverChildBuilderDelegate(
                                      (context, index) => _ProductCard(product: products[index]),
                                      childCount: products.length,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: widget.manageable
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const ProductFormScreen()),
                );
                if (created == true) ref.invalidate(productsProvider);
              },
              icon: const Icon(Icons.add),
              label: Text(l10n.addProduct),
            )
          : null,
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: (product.isPending || product.isFailed)
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: product.id)),
                ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                color: theme.colorScheme.surfaceContainerHighest,
                child: product.imageUrl != null
                    ? Image.network(product.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.bakery_dining, size: 40))
                    : const Center(child: Icon(Icons.bakery_dining, size: 40)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                  Text('₹${product.unitPrice.toStringAsFixed(2)} / ${product.unit}'),
                  Text(
                    '${product.currentStock} in stock',
                    style: TextStyle(color: product.isLowStock ? theme.colorScheme.error : null),
                  ),
                  if (product.isPending)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Chip(label: Text('Pending sync', style: TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
                    )
                  else if (product.isFailed)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Chip(
                        label: const Text('Needs attention', style: TextStyle(fontSize: 11)),
                        visualDensity: VisualDensity.compact,
                        backgroundColor: theme.colorScheme.errorContainer,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
