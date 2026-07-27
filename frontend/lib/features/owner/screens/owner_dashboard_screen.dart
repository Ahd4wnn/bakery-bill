import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/auth_controller.dart';
import '../../../services/category_service.dart';
import '../../../services/customer_service.dart';
import '../../../services/expense_service.dart';
import '../../../services/notification_service.dart';
import '../../../services/owner_service.dart';
import '../../../services/product_service.dart';
import '../../../services/sale_service.dart';
import '../../../widgets/subscription_banner.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../sales_pos/screens/new_sale_tab.dart';
import '../../sales_pos/screens/sales_history_tab.dart';
import '../../settings/screens/settings_screen.dart';
import 'analytics_tab.dart';
import 'customers_tab.dart';
import 'expenses_tab.dart';
import 'owner_production_workspace.dart';

/// 6 top-level tabs, each reachable directly (no nested workspace tab bar to
/// dig through first): Overview, New Sale, Sales, Customers, Production,
/// Expenses. Staff onboarding lives entirely in Settings now -- a single
/// place for both salespeople and production staff, rather than duplicated
/// across whichever workspace happened to own that role.
class OwnerDashboardScreen extends ConsumerStatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  ConsumerState<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends ConsumerState<OwnerDashboardScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _lastTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    // Tab contents can go stale while sitting mounted-but-hidden (TabBarView
    // never disposes built pages) -- refetch on landing back.
    _tabController.addListener(() {
      if (_tabController.index == _lastTabIndex) return;
      setState(() => _lastTabIndex = _tabController.index);
      switch (_lastTabIndex) {
        case 0:
          ref.invalidate(bakeryAnalyticsProvider);
          break;
        case 1:
          ref.invalidate(productsProvider);
          break;
        case 2:
          ref.invalidate(salesProvider);
          break;
        case 3:
          ref.invalidate(customersProvider);
          break;
        case 4:
          ref.invalidate(productsProvider);
          ref.invalidate(categoriesProvider);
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
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(authState.user?.name ?? '', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
            Text(authState.user?.bakeryName ?? 'My Bakery', style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.notifications,
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          ),
          IconButton(
            tooltip: l10n.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen(showStaffManagement: true))),
          ),
          IconButton(
            tooltip: l10n.logout,
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: l10n.overview, icon: const Icon(Icons.dashboard_outlined)),
            Tab(text: l10n.newSale, icon: const Icon(Icons.point_of_sale_outlined)),
            Tab(text: l10n.sales, icon: const Icon(Icons.receipt_long_outlined)),
            Tab(text: l10n.customers, icon: const Icon(Icons.people_outline)),
            Tab(text: l10n.production, icon: const Icon(Icons.inventory_2_outlined)),
            Tab(text: l10n.expenses, icon: const Icon(Icons.payments_outlined)),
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
                AnalyticsTab(),
                NewSaleTab(),
                SalesHistoryTab(),
                CustomersTab(),
                OwnerProductionWorkspace(),
                ExpensesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
