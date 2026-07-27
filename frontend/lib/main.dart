import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/offline/connectivity_provider.dart';
import 'core/offline/sync_service.dart';
import 'l10n/app_localizations.dart';
import 'models/app_user.dart';
import 'services/auth_controller.dart';
import 'theme.dart';
import 'widgets/notification_watcher.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/admin/screens/admin_dashboard_screen.dart';
import 'features/owner/screens/owner_dashboard_screen.dart';
import 'features/production/screens/production_dashboard_screen.dart';
import 'features/sales_pos/screens/sales_dashboard_screen.dart';

final localeProvider = StateProvider<Locale>((ref) => const Locale('en'));

void main() {
  runApp(const ProviderScope(child: BakeryBillingApp()));
}

class BakeryBillingApp extends ConsumerWidget {
  const BakeryBillingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);

    return MaterialApp(
      title: 'Bakery Billing System',
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: appTheme,
      home: const _RootRouter(),
    );
  }
}

class _RootRouter extends ConsumerWidget {
  const _RootRouter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    // Sync the offline outbox whenever connectivity transitions back to
    // online, and once right after login (covers "app was opened already
    // online with sales queued from a previous offline session").
    ref.listen(connectivityProvider, (previous, next) {
      final wasOffline = previous?.valueOrNull == false;
      final isOnlineNow = next.valueOrNull == true;
      if (authState.status == AuthStatus.loggedIn && isOnlineNow && (wasOffline || previous == null)) {
        ref.read(syncServiceProvider).syncPending();
      }
    });

    switch (authState.status) {
      case AuthStatus.unknown:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthStatus.loggedOut:
        return const LoginScreen();
      case AuthStatus.loggedIn:
        // Admin has no bakery of its own -- /notifications requires one, so
        // it's excluded from the watcher entirely rather than polling a
        // route that would always 400.
        if (authState.user!.role == AppRole.admin) return const AdminDashboardScreen();
        return NotificationWatcher(
          child: switch (authState.user!.role) {
            AppRole.admin => const AdminDashboardScreen(),
            AppRole.owner => const OwnerDashboardScreen(),
            AppRole.productionStaff => const ProductionDashboardScreen(),
            AppRole.salesperson => const SalesDashboardScreen(),
          },
        );
    }
  }
}
