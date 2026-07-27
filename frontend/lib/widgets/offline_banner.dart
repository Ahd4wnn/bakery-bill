import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/offline/connectivity_provider.dart';
import '../core/offline/offline_repository.dart';

final _pendingCountProvider = FutureProvider.autoDispose<int>((ref) {
  return OfflineRepository().countPending();
});

/// Small reusable banner shown on New Sale / Products / Sales History --
/// "Offline — showing cached data" when there's no connection, or
/// "N item(s) waiting to sync" whenever the outbox (sales or products)
/// isn't empty (even if back online but sync hasn't caught up yet).
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isOnlineProvider);
    final pendingCount = ref.watch(_pendingCountProvider).valueOrNull ?? 0;

    if (isOnline && pendingCount == 0) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final message = !isOnline ? 'Offline — working locally, will sync when back online' : '$pendingCount item(s) waiting to sync';

    return Container(
      width: double.infinity,
      color: theme.colorScheme.tertiaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(isOnline ? Icons.sync : Icons.cloud_off, size: 18, color: theme.colorScheme.onTertiaryContainer),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: TextStyle(color: theme.colorScheme.onTertiaryContainer))),
        ],
      ),
    );
  }
}
