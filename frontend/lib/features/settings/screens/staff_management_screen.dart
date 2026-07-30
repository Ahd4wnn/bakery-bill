import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/app_user.dart';
import '../../../models/staff_member.dart';
import '../../../services/auth_controller.dart';
import '../../../services/owner_service.dart';
import '../../../widgets/confirm_dialog.dart';

/// Staff roster and onboarding. When [roleFilter] is set (embedded as a tab
/// inside the Sales or Production workspace), this only shows/creates that
/// one role -- e.g. the Sales workspace only ever adds Salespeople, so there's
/// no role picker to get wrong. Without it (the unified Settings entry),
/// both roles are managed together with a picker, as before.
class StaffManagementScreen extends ConsumerWidget {
  const StaffManagementScreen({super.key, this.roleFilter, this.embedded = false});

  final AppRole? roleFilter;

  /// True only when a parent workspace's TabBarView already supplies its own
  /// Scaffold/AppBar -- [roleFilter] alone no longer implies this, since
  /// Settings now also opens role-filtered views as their own full screen.
  final bool embedded;

  String _roleLabel(AppLocalizations l10n, AppRole role) => role == AppRole.salesperson ? l10n.salesperson : l10n.productionStaff;

  Future<void> _addStaff(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    AppRole role = roleFilter ?? AppRole.salesperson;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('${l10n.add} ${_roleLabel(l10n, role)}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: InputDecoration(labelText: l10n.customerName)),
              TextField(controller: emailController, decoration: InputDecoration(labelText: l10n.email)),
              TextField(controller: passwordController, obscureText: true, decoration: InputDecoration(labelText: l10n.password)),
              if (roleFilter == null) ...[
                const SizedBox(height: 8),
                SegmentedButton<AppRole>(
                  segments: [
                    ButtonSegment(value: AppRole.salesperson, label: Text(l10n.salesperson)),
                    ButtonSegment(value: AppRole.productionStaff, label: Text(l10n.production)),
                  ],
                  selected: {role},
                  onSelectionChanged: (selection) => setState(() => role = selection.first),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.add)),
          ],
        ),
      ),
    );

    if (confirmed != true || nameController.text.isEmpty || emailController.text.isEmpty) return;
    try {
      await ref.read(ownerServiceProvider).createStaff(
            name: nameController.text.trim(),
            email: emailController.text.trim(),
            password: passwordController.text,
            role: role == AppRole.salesperson ? 'SALESPERSON' : 'PRODUCTION_STAFF',
          );
      ref.invalidate(staffProvider);
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _handleAction(BuildContext context, WidgetRef ref, StaffMember staff, String action) async {
    final l10n = AppLocalizations.of(context)!;
    final service = ref.read(ownerServiceProvider);
    try {
      switch (action) {
        case 'deactivate':
          await service.setActive(staff.id, false);
          break;
        case 'activate':
          await service.setActive(staff.id, true);
          break;
        case 'reset_password':
          final password = await showPasswordResetDialog(context);
          if (password != null) await service.resetPassword(staff.id, password);
          break;
        case 'delete':
          final ok = await showConfirmDialog(
            context,
            title: l10n.deleteStaffConfirmTitle(staff.name),
            message: l10n.actionCannotBeUndone,
            confirmLabel: l10n.delete,
            destructive: true,
          );
          if (ok) await service.deleteStaff(staff.id);
          break;
      }
      ref.invalidate(staffProvider);
    } on ApiException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final staffAsync = ref.watch(staffProvider);

    Widget body = staffAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('$err')),
      data: (staff) {
        final filtered = roleFilter == null ? staff : staff.where((s) => s.role == roleFilter).toList();
        return filtered.isEmpty
            ? Center(child: Text(l10n.noStaffYet(roleFilter != null ? _roleLabel(l10n, roleFilter!).toLowerCase() : l10n.staff.toLowerCase())))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final member = filtered[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(child: Text(member.name.characters.first.toUpperCase())),
                      title: Text(member.name),
                      subtitle: Text('${_roleLabel(l10n, member.role)} · ${member.email}'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) => _handleAction(context, ref, member, action),
                        itemBuilder: (context) => [
                          PopupMenuItem(value: member.isActive ? 'deactivate' : 'activate', child: Text(member.isActive ? l10n.deactivate : l10n.activate)),
                          PopupMenuItem(value: 'reset_password', child: Text(l10n.resetPassword)),
                          PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
                        ],
                      ),
                    ),
                  );
                },
              );
      },
    );

    final fab = FloatingActionButton.extended(
      onPressed: () => _addStaff(context, ref),
      icon: const Icon(Icons.add),
      label: Text(roleFilter != null ? '${l10n.add} ${_roleLabel(l10n, roleFilter!)}' : l10n.staffManagement),
    );

    // Embedded as a workspace tab: no own AppBar/Scaffold chrome (the parent
    // workspace already provides one), just the list + a FAB via a Stack.
    if (embedded) {
      return Stack(
        children: [
          body,
          Positioned(right: 16, bottom: 16, child: fab),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(roleFilter != null ? _roleLabel(l10n, roleFilter!) : l10n.staffManagement)),
      body: body,
      floatingActionButton: fab,
    );
  }
}
