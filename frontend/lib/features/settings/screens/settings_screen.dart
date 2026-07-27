import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../main.dart';
import 'bakery_details_screen.dart';
import 'connected_devices_screen.dart';
import 'help_support_screen.dart';
import 'staff_management_screen.dart';

/// Settings hub, reached via the gear icon on Owner/Production/Salesperson
/// dashboards. Staff Management and Bakery Details are Owner-only; the rest
/// apply to any signed-in staff member.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.showStaffManagement = false});

  final bool showStaffManagement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        children: [
          if (showStaffManagement) ...[
            ListTile(
              leading: const Icon(Icons.storefront_outlined),
              title: Text(l10n.bakeryDetails),
              subtitle: Text(l10n.bakeryDetailsDesc),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BakeryDetailsScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(l10n.staffManagement),
              subtitle: Text(l10n.staffManagementDesc),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StaffManagementScreen())),
            ),
          ],
          ListTile(
            leading: const Icon(Icons.bluetooth),
            title: Text(l10n.connectedDevices),
            subtitle: Text(l10n.connectedDevicesDesc),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ConnectedDevicesScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text(l10n.helpSupport),
            subtitle: Text(l10n.helpSupportDesc),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpSupportScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l10n.language),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showLanguagePicker(context, ref),
          ),
        ],
      ),
    );
  }

  void _showLanguagePicker(BuildContext context, WidgetRef ref) {
    void select(Locale locale) {
      ref.read(localeProvider.notifier).state = locale;
      Navigator.pop(context);
    }

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: const Text('English'), onTap: () => select(const Locale('en'))),
            ListTile(title: const Text('हिन्दी (Hindi)'), onTap: () => select(const Locale('hi'))),
            ListTile(title: const Text('ಕನ್ನಡ (Kannada)'), onTap: () => select(const Locale('kn'))),
            ListTile(title: const Text('മലയാളം (Malayalam)'), onTap: () => select(const Locale('ml'))),
            ListTile(title: const Text('தமிழ் (Tamil)'), onTap: () => select(const Locale('ta'))),
          ],
        ),
      ),
    );
  }
}
