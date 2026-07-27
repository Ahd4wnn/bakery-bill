import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_notification.dart';
import '../services/notification_service.dart';
import 'top_banner.dart';

/// Wraps the Owner/Production/Sales dashboards (Admin has no bakery of its
/// own, so it's excluded) and pops a top banner the moment a *new*
/// notification appears -- an Admin broadcast, a low-stock alert, etc.
///
/// There's no push/websocket server here, so "the moment" really means
/// "within one poll window": every [_pollInterval] this refetches the
/// notification list, and anything not seen on a previous fetch gets a
/// banner. The very first fetch after login only records what's already
/// there -- otherwise every pre-existing unread notification would pop at
/// once on every app open.
class NotificationWatcher extends ConsumerStatefulWidget {
  const NotificationWatcher({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<NotificationWatcher> createState() => _NotificationWatcherState();
}

class _NotificationWatcherState extends ConsumerState<NotificationWatcher> {
  static const _pollInterval = Duration(seconds: 20);
  Timer? _timer;
  final Set<String> _seenIds = {};
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_pollInterval, (_) => ref.invalidate(notificationsProvider));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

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
  Widget build(BuildContext context) {
    ref.listen(notificationsProvider, (previous, next) {
      final list = next.valueOrNull;
      if (list == null) return;

      if (!_initialized) {
        _seenIds.addAll(list.map((n) => n.id));
        _initialized = true;
        return;
      }

      final fresh = list.where((n) => !n.isRead && !_seenIds.contains(n.id));
      for (final n in fresh) {
        showTopBanner(context, message: n.message, icon: _iconFor(n.kind), duration: const Duration(seconds: 5));
      }
      _seenIds.addAll(list.map((n) => n.id));
    });

    return widget.child;
  }
}
