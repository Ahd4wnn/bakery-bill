import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/offline/offline_repository.dart';
import '../../../core/offline/sync_service.dart';
import '../../../models/sale.dart';
import '../../../services/sale_service.dart';
import '../../../widgets/bounded_content.dart';
import '../../../widgets/offline_banner.dart';
import 'sale_detail_screen.dart';

final _mergedSalesProvider = FutureProvider.autoDispose<List<Sale>>((ref) async {
  final serverSales = await ref.watch(salesProvider.future);
  final pendingSales = await OfflineRepository().readPendingSales();
  return [...pendingSales, ...serverSales];
});

class SalesHistoryTab extends ConsumerWidget {
  const SalesHistoryTab({super.key});

  Future<void> _retry(WidgetRef ref) async {
    await ref.read(syncServiceProvider).syncPending();
    ref.invalidate(salesProvider);
    ref.invalidate(_mergedSalesProvider);
  }

  Future<void> _discard(WidgetRef ref, Sale sale) async {
    final localId = sale.id.replaceFirst('local-', '');
    await OfflineRepository().discard(localId);
    ref.invalidate(_mergedSalesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salesAsync = ref.watch(_mergedSalesProvider);
    final df = DateFormat('d MMM, h:mm a');

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(syncServiceProvider).syncPending();
        ref.invalidate(salesProvider);
        ref.invalidate(_mergedSalesProvider);
      },
      child: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: BoundedContent(
              child: salesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('$err')),
                data: (sales) => sales.isEmpty
                    ? const Center(child: Text('No sales yet.'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        itemCount: sales.length,
                        itemBuilder: (context, index) {
                          final sale = sales[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: sale.isPending
                                    ? Colors.amber.withValues(alpha: 0.3)
                                    : sale.isFailed
                                        ? Theme.of(context).colorScheme.errorContainer
                                        : null,
                                child: const Icon(Icons.receipt_long_outlined),
                              ),
                              title: Text(sale.invoiceNo),
                              subtitle: Text(
                                '${sale.customerName ?? 'Walk-in'} · ${df.format(sale.createdAt.toLocal())}'
                                '${sale.isFailed && sale.syncError != null ? '\n${sale.syncError}' : ''}',
                              ),
                              isThreeLine: sale.isFailed && sale.syncError != null,
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('₹${sale.totalAmount.toStringAsFixed(2)}', style: Theme.of(context).textTheme.titleSmall),
                                  if (sale.isPending)
                                    const Chip(label: Text('Pending sync'), visualDensity: VisualDensity.compact)
                                  else if (sale.isFailed)
                                    Wrap(
                                      spacing: 4,
                                      children: [
                                        Chip(
                                          label: const Text('Needs attention'),
                                          visualDensity: VisualDensity.compact,
                                          backgroundColor: Theme.of(context).colorScheme.errorContainer,
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.refresh, size: 20),
                                          tooltip: 'Retry',
                                          onPressed: () => _retry(ref),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, size: 20),
                                          tooltip: 'Discard',
                                          onPressed: () => _discard(ref, sale),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                              onTap: (sale.isPending || sale.isFailed)
                                  ? null
                                  : () => Navigator.push(context, MaterialPageRoute(builder: (_) => SaleDetailScreen(sale: sale))),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
