import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/app_user.dart';
import '../../../models/bakery_owner.dart';
import '../../../models/staff_member.dart';
import '../../../services/admin_service.dart';
import '../../../services/auth_controller.dart';
import '../../../theme.dart';
import '../../../widgets/bounded_content.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/export_format_dialog.dart';
import '../../../widgets/top_banner.dart';
import 'admin_customers_tab.dart';
import 'create_owner_dialog.dart';
import 'logs_tab.dart';
import 'overview_tab.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _lastTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    // Tab contents can go stale while sitting mounted-but-hidden (TabBarView
    // never disposes built pages) -- refetch on landing back, and rebuild so
    // the FAB (Owners-only) shows/hides correctly.
    _tabController.addListener(() {
      if (_tabController.index == _lastTabIndex) return;
      setState(() => _lastTabIndex = _tabController.index);
      switch (_lastTabIndex) {
        case 0:
          ref.invalidate(adminOverviewProvider);
          break;
        case 1:
          ref.invalidate(ownersProvider);
          break;
        case 2:
          ref.invalidate(adminCustomersProvider);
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
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Admin',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            Text(l10n.bakeryOwners, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Overview', icon: Icon(Icons.dashboard_outlined)),
            Tab(text: 'Owners', icon: Icon(Icons.storefront_outlined)),
            Tab(text: 'Customers', icon: Icon(Icons.people_outline)),
            Tab(text: 'Logs', icon: Icon(Icons.bug_report_outlined)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          OverviewTab(),
          _OwnersTab(),
          AdminCustomersTab(),
          LogsTab(),
        ],
      ),
      floatingActionButton: _lastTabIndex == 1
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await showCreateOwnerDialog(context, ref);
                if (created == true) ref.invalidate(ownersProvider);
              },
              icon: const Icon(Icons.add),
              label: const Text('Add Owner'),
            )
          : null,
    );
  }
}

class _OwnersTab extends ConsumerStatefulWidget {
  const _OwnersTab();

  @override
  ConsumerState<_OwnersTab> createState() => _OwnersTabState();
}

enum _StatusFilter { all, active, inactive }

class _OwnersTabState extends ConsumerState<_OwnersTab> {
  final _searchController = TextEditingController();
  String _search = '';
  _StatusFilter _status = _StatusFilter.all;
  bool _trialOnly = false;
  bool _exporting = false;

  /// Selection mode lets the admin check off a subset of the (already
  /// filtered) list -- e.g. filter to "Trial" first, then pick just those --
  /// and send one announcement to exactly that set instead of everyone.
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool? get _isActiveFilter => switch (_status) {
    _StatusFilter.all => null,
    _StatusFilter.active => true,
    _StatusFilter.inactive => false,
  };

  /// An account still tracks a trial (whether currently active or already
  /// locked out) as long as it isn't exempted or already paid -- mirrors the
  /// "Trial" / "Locked" branches of `_SubscriptionChip`.
  bool _isTrialAccount(BakeryOwner o) => o.enforceSubscription && !o.isSubscribed;

  List<BakeryOwner> _applyFilters(List<BakeryOwner> owners) {
    final query = _search.trim().toLowerCase();
    return owners.where((o) {
      final matchesQuery =
          query.isEmpty ||
          o.name.toLowerCase().contains(query) ||
          o.email.toLowerCase().contains(query) ||
          (o.bakery?.name.toLowerCase().contains(query) ?? false);
      final matchesStatus = _isActiveFilter == null || o.isActive == _isActiveFilter;
      final matchesTrial = !_trialOnly || _isTrialAccount(o);
      return matchesQuery && matchesStatus && matchesTrial;
    }).toList();
  }

  void _toggleSelectionMode() {
    setState(() {
      _selectionMode = !_selectionMode;
      _selectedIds.clear();
    });
  }

  void _toggleSelected(String ownerId) {
    setState(() {
      if (!_selectedIds.add(ownerId)) _selectedIds.remove(ownerId);
    });
  }

  Future<void> _notifyAll() async {
    final message = await showSendNotificationDialog(context, targetLabel: 'all bakery owners');
    if (message == null || !mounted) return;
    try {
      final sentTo = await ref.read(adminServiceProvider).sendBroadcast(message: message);
      if (mounted) {
        showTopBanner(context, message: 'Sent to $sentTo bakery owner(s).', icon: Icons.campaign_outlined);
      }
    } on ApiException catch (e) {
      if (mounted) showTopBanner(context, message: e.message, icon: Icons.error_outline, isError: true);
    }
  }

  Future<void> _notifySelected() async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    final message = await showSendNotificationDialog(
      context,
      targetLabel: '${ids.length} selected baker${ids.length == 1 ? 'y' : 'ies'}',
    );
    if (message == null || !mounted) return;
    try {
      final sentTo = await ref.read(adminServiceProvider).sendBroadcast(bakeryIds: ids, message: message);
      if (mounted) {
        showTopBanner(context, message: 'Sent to $sentTo bakery owner(s).', icon: Icons.campaign_outlined);
        setState(() {
          _selectionMode = false;
          _selectedIds.clear();
        });
      }
    } on ApiException catch (e) {
      if (mounted) showTopBanner(context, message: e.message, icon: Icons.error_outline, isError: true);
    }
  }

  Future<void> _export() async {
    final format = await showExportFormatDialog(context, title: 'Export bakery owners as…');
    if (format == null || !mounted) return;
    setState(() => _exporting = true);
    try {
      final bytes = await ref
          .read(adminServiceProvider)
          .exportOwners(
            search: _search.isEmpty ? null : _search,
            isActive: _isActiveFilter,
            format: format,
          );
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(Uint8List.fromList(bytes), name: 'owners.${format.fileExtension}', mimeType: format.mimeType),
          ],
          subject: 'Bakery Billing owners export',
        ),
      );
    } on ApiException catch (e) {
      if (mounted) showTopBanner(context, message: e.message, icon: Icons.error_outline, isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ownersAsync = ref.watch(ownersProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(ownersProvider.future),
      child: ownersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => _ErrorView(
          message: '$err',
          onRetry: () => ref.invalidate(ownersProvider),
        ),
        data: (owners) {
          final filtered = _applyFilters(owners);

          return BoundedContent(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search by bakery, owner, or email…',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _search.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _search = '');
                                    },
                                  )
                                : null,
                          ),
                          onChanged: (value) => setState(() => _search = value),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: _selectionMode ? 'Cancel selection' : 'Select bakeries to notify',
                        onPressed: _toggleSelectionMode,
                        icon: Icon(_selectionMode ? Icons.close : Icons.checklist),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Notify all owners',
                        onPressed: _notifyAll,
                        icon: const Icon(Icons.campaign_outlined),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Export',
                        onPressed: _exporting ? null : _export,
                        icon: _exporting
                            ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.file_download_outlined),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<_StatusFilter>(
                        segments: const [
                          ButtonSegment(value: _StatusFilter.all, label: Text('All')),
                          ButtonSegment(value: _StatusFilter.active, label: Text('Active')),
                          ButtonSegment(value: _StatusFilter.inactive, label: Text('Inactive')),
                        ],
                        selected: {_status},
                        onSelectionChanged: (selection) => setState(() => _status = selection.first),
                      ),
                      FilterChip(
                        label: const Text('Trial'),
                        avatar: const Icon(Icons.hourglass_top_outlined, size: 18),
                        selected: _trialOnly,
                        onSelected: (value) => setState(() => _trialOnly = value),
                      ),
                    ],
                  ),
                ),
                if (_selectionMode)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    child: Row(
                      children: [
                        Checkbox(
                          value: filtered.isNotEmpty &&
                              filtered.every((o) => o.bakery == null || _selectedIds.contains(o.bakery!.id)),
                          onChanged: (checked) {
                            setState(() {
                              final selectableIds = filtered.where((o) => o.bakery != null).map((o) => o.bakery!.id);
                              if (checked == true) {
                                _selectedIds.addAll(selectableIds);
                              } else {
                                _selectedIds.removeAll(selectableIds);
                              }
                            });
                          },
                        ),
                        Text('Select all filtered (${filtered.length})'),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: _selectedIds.isEmpty ? null : _notifySelected,
                          icon: const Icon(Icons.campaign_outlined, size: 18),
                          label: Text('Notify (${_selectedIds.length})'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: owners.isEmpty
                      ? const _EmptyView()
                      : filtered.isEmpty
                      ? const Center(child: Text('No owners match that filter.'))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final owner = filtered[index];
                            return _OwnerCard(
                              owner: owner,
                              selectionMode: _selectionMode,
                              selected: owner.bakery != null && _selectedIds.contains(owner.bakery!.id),
                              onToggleSelected: owner.bakery == null ? null : () => _toggleSelected(owner.bakery!.id),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.storefront_outlined,
            size: 56,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 12),
          const Text('No bakery owners yet'),
          const SizedBox(height: 4),
          Text(
            'Tap "Add Owner" to onboard the first bakery.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            color: Theme.of(context).colorScheme.error,
            size: 40,
          ),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

/// Each bakery's card doubles as a dropdown: collapsed it's just the header
/// (name, owner, quick stats); expanded, it lazily fetches that bakery's
/// staff and splits them into a "Sales Unit" and "Production Unit" section --
/// mirroring how the Owner's own dashboard organizes the same two groups.
class _OwnerCard extends ConsumerStatefulWidget {
  const _OwnerCard({
    required this.owner,
    this.selectionMode = false,
    this.selected = false,
    this.onToggleSelected,
  });
  final BakeryOwner owner;
  final bool selectionMode;
  final bool selected;
  final VoidCallback? onToggleSelected;

  @override
  ConsumerState<_OwnerCard> createState() => _OwnerCardState();
}

class _OwnerCardState extends ConsumerState<_OwnerCard> {
  bool _expanded = false;

  BakeryOwner get owner => widget.owner;

  Future<void> _handleAction(BuildContext context, WidgetRef ref, String action) async {
    final service = ref.read(adminServiceProvider);
    try {
      switch (action) {
        case 'deactivate':
          final ok = await showConfirmDialog(
            context,
            title: 'Deactivate owner?',
            message: '${owner.name} and their entire bakery staff will be unable to log in until reactivated.',
            confirmLabel: 'Deactivate',
            destructive: true,
          );
          if (ok) await service.setActive(owner.id, false);
          break;
        case 'activate':
          await service.setActive(owner.id, true);
          break;
        case 'reset_password':
          final password = await showPasswordResetDialog(context);
          if (password != null) await service.resetPassword(owner.id, password);
          break;
        case 'delete':
          final ok = await showTypedConfirmDialog(
            context,
            title: 'Delete bakery owner?',
            message:
                'This permanently deletes ${owner.name}, their bakery "${owner.bakery?.name ?? ''}", and ALL of its staff, products, customers, sales, and expense history. This cannot be undone.',
            expectedText: owner.bakery?.name ?? owner.name,
          );
          if (ok) await service.deleteOwner(owner.id);
          break;
        case 'exempt':
          await service.setSubscription(owner.id, enforceSubscription: false);
          break;
        case 'enforce':
          await service.setSubscription(owner.id, enforceSubscription: true);
          break;
        case 'mark_subscribed':
          await service.setSubscription(owner.id, isSubscribed: true);
          break;
        case 'mark_unpaid':
          await service.setSubscription(owner.id, isSubscribed: false);
          break;
        case 'notify':
          final message = await showSendNotificationDialog(context, targetLabel: owner.bakery?.name ?? owner.name);
          if (message != null && owner.bakery != null) {
            await service.sendBroadcast(bakeryId: owner.bakery!.id, message: message);
            if (context.mounted) {
              showTopBanner(context, message: 'Sent to ${owner.bakery!.name}.', icon: Icons.campaign_outlined);
            }
          }
          break;
      }
      ref.invalidate(ownersProvider);
    } on ApiException catch (e) {
      if (context.mounted) {
        showTopBanner(context, message: e.message, icon: Icons.error_outline, isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          onExpansionChanged: (value) => setState(() => _expanded = value),
          tilePadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: widget.selectionMode
              ? Checkbox(
                  value: widget.selected,
                  onChanged: widget.onToggleSelected == null ? null : (_) => widget.onToggleSelected!(),
                )
              : CircleAvatar(
                  backgroundColor: owner.isActive ? colorScheme.primaryContainer : colorScheme.surfaceContainerHighest,
                  child: Icon(Icons.storefront, color: owner.isActive ? colorScheme.onPrimaryContainer : null),
                ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  owner.bakery?.name ?? 'Unnamed bakery',
                  style: Theme.of(context).textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!owner.isActive) ...[
                const SizedBox(width: 8),
                Chip(
                  label: const Text('Inactive'),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: colorScheme.errorContainer,
                ),
              ],
              const SizedBox(width: 8),
              _SubscriptionChip(owner: owner),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${owner.name} · ${owner.email}', style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _MiniStat(icon: Icons.groups_outlined, label: '${owner.totalStaff} staff', color: ChartColors.blue),
                    _MiniStat(
                      icon: Icons.receipt_long_outlined,
                      label: '${owner.totalSales} bill(s)',
                      color: ChartColors.yellow,
                    ),
                    _MiniStat(
                      icon: Icons.trending_up,
                      label: '₹${owner.totalRevenue.toStringAsFixed(0)}',
                      color: ChartColors.orange,
                    ),
                  ],
                ),
              ],
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PopupMenuButton<String>(
                onSelected: (action) => _handleAction(context, ref, action),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: owner.isActive ? 'deactivate' : 'activate',
                    child: Text(owner.isActive ? 'Deactivate' : 'Activate'),
                  ),
                  const PopupMenuItem(value: 'reset_password', child: Text('Reset password')),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: owner.enforceSubscription ? 'exempt' : 'enforce',
                    child: Text(owner.enforceSubscription ? 'Exempt from subscription' : 'Enforce subscription'),
                  ),
                  PopupMenuItem(
                    value: owner.isSubscribed ? 'mark_unpaid' : 'mark_subscribed',
                    child: Text(owner.isSubscribed ? 'Mark as unpaid' : 'Mark as subscribed'),
                  ),
                  const PopupMenuItem(value: 'notify', child: Text('Send notification')),
                  const PopupMenuDivider(),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
              const Icon(Icons.expand_more),
            ],
          ),
          children: [
            if (_expanded) _OwnerStaffSection(ownerId: owner.id),
          ],
        ),
      ),
    );
  }
}

/// Compact at-a-glance subscription status -- Subscribed / Exempt / Locked /
/// Trial(N days) -- matching the same lock logic the backend computes.
class _SubscriptionChip extends StatelessWidget {
  const _SubscriptionChip({required this.owner});
  final BakeryOwner owner;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    late final String label;
    late final Color background;
    late final Color foreground;

    if (owner.isSubscribed) {
      label = 'Subscribed';
      background = colorScheme.primaryContainer;
      foreground = colorScheme.onPrimaryContainer;
    } else if (!owner.enforceSubscription) {
      label = 'Exempt';
      background = colorScheme.surfaceContainerHighest;
      foreground = colorScheme.onSurfaceVariant;
    } else if (owner.subscriptionLocked) {
      label = 'Locked';
      background = colorScheme.errorContainer;
      foreground = colorScheme.onErrorContainer;
    } else {
      final days = owner.daysLeftInTrial ?? 0;
      label = 'Trial: ${days < 0 ? 0 : days}d left';
      background = colorScheme.tertiaryContainer;
      foreground = colorScheme.onTertiaryContainer;
    }

    return Chip(
      label: Text(label, style: TextStyle(color: foreground, fontSize: 12)),
      visualDensity: VisualDensity.compact,
      backgroundColor: background,
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color)),
      ],
    );
  }
}

/// Lazily fetched only once the card is expanded, split into the two
/// dropdown groups requested: Sales Unit and Production Unit.
class _OwnerStaffSection extends ConsumerWidget {
  const _OwnerStaffSection({required this.ownerId});
  final String ownerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staffAsync = ref.watch(ownerStaffProvider(ownerId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 1),
        const SizedBox(height: 12),
        staffAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          ),
          error: (err, _) => Text('$err', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          data: (staff) {
            final salespeople = staff.where((s) => s.role == AppRole.salesperson).toList();
            final production = staff.where((s) => s.role == AppRole.productionStaff).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _StaffGroup(title: 'Sales Unit', color: ChartColors.blue, staff: salespeople),
                const SizedBox(height: 16),
                _StaffGroup(title: 'Production Unit', color: ChartColors.green, staff: production),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _StaffGroup extends StatelessWidget {
  const _StaffGroup({required this.title, required this.color, required this.staff});
  final String title;
  final Color color;
  final List<StaffMember> staff;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(
              '$title (${staff.length})',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (staff.isEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 4),
            child: Text(
              'No staff yet',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
          )
        else
          ...staff.map(
            (member) => Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 6),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    child: Text(member.name.characters.first.toUpperCase(), style: const TextStyle(fontSize: 11)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('${member.name} · ${member.email}', overflow: TextOverflow.ellipsis),
                  ),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: member.isActive ? ChartColors.statusGood : colorScheme.outline,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
