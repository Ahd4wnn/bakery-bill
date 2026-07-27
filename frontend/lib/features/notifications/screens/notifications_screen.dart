import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/app_notification.dart';
import '../../../services/notification_service.dart';

/// Shared across Owner/Production/Salesperson dashboards -- low-stock
/// alerts and Admin broadcast messages all land here as one flat list,
/// newest first, tap-to-mark-read.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _iconFor(NotificationKind kind) {
    switch (kind) {
      case NotificationKind.outOfStock:
        return Icons.remove_shopping_cart_outlined;
      case NotificationKind.lowStock:
        return Icons.warning_amber_outlined;
      case NotificationKind.expiringSoon:
        return Icons.schedule_outlined;
      case NotificationKind.adminBroadcast:
        return Icons.campaign_outlined;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(notificationsProvider.future),
        child: notificationsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('$err')),
          data: (notifications) => notifications.isEmpty
              ? ListView(
                  children: const [
                    Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: Text('No notifications yet.')),
                    ),
                  ],
                )
              : ListView.separated(
                  itemCount: notifications.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final n = notifications[index];
                    return ListTile(
                      leading: Icon(
                        _iconFor(n.kind),
                        color: n.isRead ? Theme.of(context).colorScheme.outline : Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(
                        n.message,
                        style: TextStyle(fontWeight: n.isRead ? FontWeight.normal : FontWeight.bold),
                      ),
                      subtitle: Text(n.createdAt.toLocal().toString().split('.').first),
                      onTap: n.isRead
                          ? null
                          : () async {
                              await ref.read(notificationServiceProvider).markRead(n.id);
                              ref.invalidate(notificationsProvider);
                            },
                    );
                  },
                ),
        ),
      ),
    );
  }
}
