import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/auth_controller.dart';
import '../../../services/category_service.dart';
import '../../../services/customer_service.dart';
import '../../../services/notification_service.dart';
import '../../../services/product_service.dart';
import '../../../services/sale_service.dart';
import '../../../widgets/stock_overview_tab.dart';
import '../../../widgets/subscription_banner.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../owner/screens/customers_tab.dart';
import '../../sales_pos/screens/new_sale_tab.dart';
import '../../sales_pos/screens/sales_history_tab.dart';
import '../../settings/screens/settings_screen.dart';
import 'categories_tab.dart';
import 'products_tab.dart';

/// Production Staff can manage the catalog AND bill customers -- bakeries
/// without a separate salesperson rely on production staff to do both.
class ProductionDashboardScreen extends ConsumerStatefulWidget {
  const ProductionDashboardScreen({super.key});

  @override
  ConsumerState<ProductionDashboardScreen> createState() => _ProductionDashboardScreenState();
}

class _ProductionDashboardScreenState extends ConsumerState<ProductionDashboardScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _lastTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _tabController.addListener(() {
      if (_tabController.index == _lastTabIndex) return;
      setState(() => _lastTabIndex = _tabController.index);
      switch (_lastTabIndex) {
        case 0:
        case 1:
          ref.invalidate(productsProvider);
          break;
        case 2:
          ref.invalidate(categoriesProvider);
          break;
        case 3:
          ref.invalidate(customersProvider);
          break;
        case 5:
          ref.invalidate(salesProvider);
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
    final authState = ref.watch(authControllerProvider);
    final notificationsAsync = ref.watch(notificationsProvider);
    final unreadCount = notificationsAsync.valueOrNull?.where((n) => !n.isRead).length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(authState.user?.name ?? '', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
            const Text('Production Unit'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Overview', icon: Icon(Icons.dashboard_outlined)),
            Tab(text: 'Products', icon: Icon(Icons.inventory_2_outlined)),
            Tab(text: 'Categories', icon: Icon(Icons.category_outlined)),
            Tab(text: 'Customers', icon: Icon(Icons.people_outline)),
            Tab(text: 'Billing', icon: Icon(Icons.point_of_sale)),
            Tab(text: 'Bill History', icon: Icon(Icons.receipt_long_outlined)),
          ],
        ),
      ),
      body: Column(
        children: [
          const SubscriptionBanner(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [
                StockOverviewTab(),
                ProductsTab(manageable: true),
                CategoriesTab(),
                CustomersTab(),
                NewSaleTab(),
                SalesHistoryTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
