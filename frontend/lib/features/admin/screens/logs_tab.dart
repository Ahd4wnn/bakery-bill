import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../models/error_log.dart';
import '../../../services/auth_controller.dart';
import '../../../services/log_service.dart';
import '../../../widgets/bounded_content.dart';
import '../../../widgets/confirm_dialog.dart';

class LogsTab extends ConsumerWidget {
  const LogsTab({super.key});

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Clear all logs?',
      message: 'This permanently deletes every error log entry.',
      confirmLabel: 'Clear',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(logServiceProvider).clearLogs();
      ref.invalidate(errorLogsProvider);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(errorLogsProvider);
    final dateFormat = DateFormat('d MMM, h:mm a');

    return RefreshIndicator(
      onRefresh: () => ref.refresh(errorLogsProvider.future),
      child: BoundedContent(
        child: logsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('$err')),
          data: (logs) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    Text('${logs.length} entr${logs.length == 1 ? 'y' : 'ies'}',
                        style: Theme.of(context).textTheme.bodyMedium),
                    const Spacer(),
                    if (logs.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _clear(context, ref),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Clear all'),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: logs.isEmpty
                    ? const Center(child: Text('No errors logged. All clear!'))
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: logs.length,
                        itemBuilder: (context, index) => _LogTile(log: logs[index], dateFormat: dateFormat),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.log, required this.dateFormat});
  final ErrorLogEntry log;
  final DateFormat dateFormat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        leading: Icon(Icons.error_outline, color: theme.colorScheme.error),
        title: Text(log.source, style: theme.textTheme.titleSmall),
        subtitle: Text(dateFormat.format(log.createdAt.toLocal())),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SelectableText(log.message),
            ),
          ),
        ],
      ),
    );
  }
}
