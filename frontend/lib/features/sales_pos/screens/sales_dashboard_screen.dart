import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/auth_controller.dart';
import '../../../services/customer_service.dart';
import '../../../services/expense_service.dart';
import '../../../services/notification_service.dart';
import '../../../services/product_service.dart';
import '../../../services/sale_service.dart';
import '../../../widgets/stock_overview_tab.dart';
import '../../../widgets/subscription_banner.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../owner/screens/customers_tab.dart';
import '../../owner/screens/expenses_tab.dart';
import '../../production/screens/products_tab.dart';
import '../../settings/screens/settings_screen.dart';
import 'new_sale_tab.dart';
import 'sales_history_tab.dart';

class SalesDashboardScreen extends ConsumerStatefulWidget {
  const SalesDashboardScreen({super.key});

  @override
  ConsumerState<SalesDashboardScreen> createState() => _SalesDashboardScreenState();
}

class _SalesDashboardScreenState extends ConsumerState<SalesDashboardScreen> with SingleTickerProviderStateMixin {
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
        case 2:
          ref.invalidate(productsProvider);
          break;
        case 3:
          ref.invalidate(customersProvider);
          break;
        case 4:
          ref.invalidate(salesProvider);
          break;
        case 5:
          ref.invalidate(expensesProvider);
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
            const Text('Sales'),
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
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen(showBulkUpload: true))),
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
            Tab(text: 'New Sale', icon: Icon(Icons.storefront_outlined)),
            Tab(text: 'Products', icon: Icon(Icons.inventory_2_outlined)),
            Tab(text: 'Customers', icon: Icon(Icons.people_outline)),
            Tab(text: 'History', icon: Icon(Icons.history)),
            Tab(text: 'Expenses', icon: Icon(Icons.payments_outlined)),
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
                NewSaleTab(),
                ProductsTab(manageable: true, allowBulkUpload: false),
                CustomersTab(),
                SalesHistoryTab(),
                ExpensesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
