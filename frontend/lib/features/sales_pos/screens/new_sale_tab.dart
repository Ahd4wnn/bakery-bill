import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../features/production/screens/quick_add_product_screen.dart';
import '../../../models/product.dart';
import '../../../services/category_service.dart';
import '../../../services/product_service.dart';
import '../../../widgets/offline_banner.dart';
import '../../../widgets/voice_search_button.dart';
import 'checkout_sheet.dart';

class CartEntry {
  CartEntry({required this.product, required this.quantity});
  final Product product;
  int quantity;
}

/// The busy-counter billing screen. Designed for speed and large touch
/// targets: tapping anywhere on a product row adds it to the cart (not just
/// a small icon), text is large, and there's a QR scanner + voice search for
/// hands-free product entry -- meant to work well even for elderly staff.
class NewSaleTab extends ConsumerStatefulWidget {
  const NewSaleTab({super.key});

  @override
  ConsumerState<NewSaleTab> createState() => _NewSaleTabState();
}

class _NewSaleTabState extends ConsumerState<NewSaleTab> {
  final _searchController = TextEditingController();
  String _search = '';
  String? _categoryId;
  final Map<String, CartEntry> _cart = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _addToCart(Product product) {
    if (product.currentStock <= 0) return;
    setState(() {
      final existing = _cart[product.id];
      if (existing != null) {
        if (existing.quantity < product.currentStock) existing.quantity++;
      } else {
        _cart[product.id] = CartEntry(product: product, quantity: 1);
      }
    });
  }

  void _removeFromCart(Product product) {
    setState(() {
      final existing = _cart[product.id];
      if (existing == null) return;
      if (existing.quantity <= 1) {
        _cart.remove(product.id);
      } else {
        existing.quantity--;
      }
    });
  }

  double get _cartTotal => _cart.values.fold(0, (sum, e) => sum + e.product.unitPrice * e.quantity);
  int get _cartCount => _cart.values.fold(0, (sum, e) => sum + e.quantity);

  Future<void> _scanQr() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _QrScanScreen()),
    );
    if (result == null) return;
    final match = RegExp(r'PRODUCT_ID:([^|]+)').firstMatch(result);
    if (match == null) return;
    final productId = match.group(1)!;
    final products = ref.read(productsProvider(const ProductsQuery())).valueOrNull ?? [];
    final product = products.where((p) => p.id == productId).firstOrNull;
    if (product != null) _addToCart(product);
  }

  /// For an item a customer wants that isn't in the catalog yet -- add it
  /// and drop straight into the cart so billing isn't interrupted.
  Future<void> _quickAdd() async {
    final created = await Navigator.push<Product>(
      context,
      MaterialPageRoute(builder: (_) => const QuickAddProductScreen()),
    );
    if (created != null) _addToCart(created);
  }

  Future<void> _checkout() async {
    final completed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CheckoutSheet(cart: _cart.values.toList()),
    );
    if (completed == true) setState(() => _cart.clear());
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final productsAsync = ref.watch(
      productsProvider(ProductsQuery(search: _search.isEmpty ? null : _search, categoryId: _categoryId)),
    );

    return Scaffold(
      body: Column(
        children: [
          const OfflineBanner(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search products…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Quick add product',
                      icon: const Icon(Icons.add_box_outlined),
                      onPressed: _quickAdd,
                    ),
                    IconButton(icon: const Icon(Icons.qr_code_scanner), onPressed: _scanQr),
                    VoiceSearchButton(onResult: (text) {
                      _searchController.text = text;
                      setState(() => _search = text);
                    }),
                  ],
                ),
              ),
              onChanged: (value) => setState(() => _search = value),
            ),
          ),
          categoriesAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (categories) => SizedBox(
              height: 88,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _CategoryChip(label: 'All', selected: _categoryId == null, onTap: () => setState(() => _categoryId = null)),
                  ...categories.map(
                    (c) => _CategoryChip(
                      label: c.name,
                      selected: _categoryId == c.id,
                      onTap: () => setState(() => _categoryId = c.id),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('$err')),
              data: (products) => ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: products.length,
                itemBuilder: (context, index) {
                  final product = products[index];
                  final inCart = _cart[product.id]?.quantity ?? 0;
                  final outOfStock = product.currentStock <= 0;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      onTap: outOfStock ? null : () => _addToCart(product),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            CircleAvatar(radius: 30, child: Text(product.name.characters.first.toUpperCase())),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(product.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                                  Text(
                                    '₹${product.unitPrice.toStringAsFixed(2)} / ${product.unit} · ${outOfStock ? 'Out of stock' : '${product.currentStock} in stock'}',
                                    style: Theme.of(context).textTheme.bodyMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            if (inCart > 0) ...[
                              IconButton(
                                iconSize: 32,
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () => _removeFromCart(product),
                              ),
                              SizedBox(
                                width: 28,
                                child: Text('$inCart', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                              ),
                            ],
                            IconButton(
                              iconSize: 36,
                              icon: const Icon(Icons.add_circle),
                              color: Theme.of(context).colorScheme.primary,
                              onPressed: outOfStock ? null : () => _addToCart(product),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _cart.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _checkout,
              extendedPadding: const EdgeInsets.symmetric(horizontal: 24),
              icon: const Icon(Icons.shopping_cart, size: 28),
              label: Text(
                '$_cartCount item(s) · ₹${_cartTotal.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: selected ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2) : null,
                color: selected ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
              child: Center(child: Text(label.characters.first.toUpperCase(), style: Theme.of(context).textTheme.titleMedium)),
            ),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _QrScanScreen extends StatelessWidget {
  const _QrScanScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan product label')),
      body: MobileScanner(
        onDetect: (capture) {
          final value = capture.barcodes.firstOrNull?.rawValue;
          if (value != null) Navigator.pop(context, value);
        },
      ),
    );
  }
}
