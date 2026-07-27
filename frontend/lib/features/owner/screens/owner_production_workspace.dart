import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/category_service.dart';
import '../../../services/product_service.dart';
import '../../production/screens/categories_tab.dart';
import '../../production/screens/products_tab.dart';

/// The Owner's Production-side workspace -- catalog management (products,
/// categories). Onboarding production staff lives in Settings now, alongside
/// salesperson onboarding, rather than duplicated in here.
class OwnerProductionWorkspace extends ConsumerStatefulWidget {
  const OwnerProductionWorkspace({super.key});

  @override
  ConsumerState<OwnerProductionWorkspace> createState() => _OwnerProductionWorkspaceState();
}

class _OwnerProductionWorkspaceState extends ConsumerState<OwnerProductionWorkspace> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _lastTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == _lastTabIndex) return;
      setState(() => _lastTabIndex = _tabController.index);
      switch (_lastTabIndex) {
        case 0:
          ref.invalidate(productsProvider);
          break;
        case 1:
          ref.invalidate(categoriesProvider);
          break;
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // No own Scaffold/AppBar here -- this is embedded as a page inside the
    // Owner dashboard's outer TabBarView, which already has one AppBar.
    // Stacking a second AppBar+TabBar on top would waste a lot of vertical
    // space, so this sub-workspace's tab row is just a plain TabBar widget.
    return Column(
      children: [
        Material(
          color: Theme.of(context).colorScheme.surface,
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: l10n.products, icon: const Icon(Icons.inventory_2_outlined)),
              Tab(text: l10n.categories, icon: const Icon(Icons.category_outlined)),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [
              ProductsTab(manageable: true),
              CategoriesTab(),
            ],
          ),
        ),
      ],
    );
  }
}
