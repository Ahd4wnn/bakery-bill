import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/mailto.dart';
import '../services/bakery_service.dart';

/// Shown across every workspace (Owner, Production, Sales) once a bakery's
/// trial is running low or has lapsed -- silent otherwise. Admin has no
/// bakery of their own, so this widget is never used on the Admin dashboard.
class SubscriptionBanner extends ConsumerWidget {
  const SubscriptionBanner({super.key});

  static const _warnWithinDays = 7;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bakery = ref.watch(bakeryDetailsProvider).valueOrNull;
    if (bakery == null || bakery.isSubscribed) return const SizedBox.shrink();

    final theme = Theme.of(context);

    if (bakery.subscriptionLocked) {
      return _Banner(
        color: theme.colorScheme.errorContainer,
        foreground: theme.colorScheme.onErrorContainer,
        icon: Icons.lock_outline,
        message: 'Your free trial has ended. Billing and other actions are disabled -- subscribe to continue.',
        bakeryName: bakery.name,
        emailSubject: 'Subscribe — ${bakery.name}',
      );
    }

    if (!bakery.enforceSubscription) return const SizedBox.shrink();

    final daysLeft = bakery.daysLeftInTrial;
    if (daysLeft > _warnWithinDays) return const SizedBox.shrink();

    return _Banner(
      color: theme.colorScheme.tertiaryContainer,
      foreground: theme.colorScheme.onTertiaryContainer,
      icon: Icons.schedule,
      message: daysLeft <= 0
          ? 'Your trial ends today -- subscribe to keep billing working.'
          : 'Your trial ends in $daysLeft day${daysLeft == 1 ? '' : 's'} -- subscribe to keep billing working.',
      bakeryName: bakery.name,
      emailSubject: 'Subscribe — ${bakery.name}',
    );
  }
}

/// Persistent banner with a one-tap "Email us" action -- opens the device
/// mail app with the subscription request pre-filled, so no one has to type
/// out plantparkgroup@gmail.com and a message by hand.
class _Banner extends StatelessWidget {
  const _Banner({
    required this.color,
    required this.foreground,
    required this.icon,
    required this.message,
    required this.bakeryName,
    required this.emailSubject,
  });

  final Color color;
  final Color foreground;
  final IconData icon;
  final String message;
  final String bakeryName;
  final String emailSubject;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: TextStyle(color: foreground))),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: foreground),
            onPressed: () => launchSupportEmail(
              subject: emailSubject,
              body: 'Hi team,\n\nI\'d like to subscribe "$bakeryName" to Bakery Billing System.\n\nThanks!',
            ),
            child: const Text('Email us'),
          ),
        ],
      ),
    );
  }
}
