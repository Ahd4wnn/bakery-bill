import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../main.dart';
import '../../../models/app_user.dart';
import '../../../services/product_service.dart';
import '../../../theme.dart';
import '../../production/screens/bulk_upload_screen.dart';
import 'bakery_details_screen.dart';
import 'connected_devices_screen.dart';
import 'help_support_screen.dart';
import 'staff_management_screen.dart';

Widget _settingsIcon(IconData icon, Color color) => Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
      child: Icon(icon, color: color, size: 20),
    );

/// Settings hub, reached via the gear icon on Owner/Production/Salesperson
/// dashboards. Staff Management and Bakery Details are Owner-only; Bulk
/// Upload is Salesperson-only (kept out of their Products tab directly, but
/// still reachable here so a salesperson can import a catalog if needed);
/// the rest apply to any signed-in staff member.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.showStaffManagement = false, this.showBulkUpload = false});

  final bool showStaffManagement;
  final bool showBulkUpload;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        children: [
          if (showStaffManagement) ...[
            ListTile(
              leading: _settingsIcon(Icons.storefront_outlined, ChartColors.blue),
              title: Text(l10n.bakeryDetails),
              subtitle: Text(l10n.bakeryDetailsDesc),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BakeryDetailsScreen())),
            ),
            ListTile(
              leading: _settingsIcon(Icons.point_of_sale_outlined, ChartColors.orange),
              title: Text(l10n.salesperson),
              subtitle: const Text('Add, deactivate, or remove salespeople'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StaffManagementScreen(roleFilter: AppRole.salesperson)),
              ),
            ),
            ListTile(
              leading: _settingsIcon(Icons.inventory_2_outlined, ChartColors.green),
              title: Text(l10n.productionStaff),
              subtitle: const Text('Add, deactivate, or remove production staff'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StaffManagementScreen(roleFilter: AppRole.productionStaff)),
              ),
            ),
          ],
          if (showBulkUpload)
            ListTile(
              leading: _settingsIcon(Icons.upload_file_outlined, ChartColors.blue),
              title: const Text('Bulk Upload'),
              subtitle: const Text('Import products from a CSV or Excel file'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final uploaded = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const BulkUploadScreen()));
                if (uploaded == true) ref.invalidate(productsProvider);
              },
            ),
          ListTile(
            leading: _settingsIcon(Icons.bluetooth, ChartColors.aqua),
            title: Text(l10n.connectedDevices),
            subtitle: Text(l10n.connectedDevicesDesc),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ConnectedDevicesScreen())),
          ),
          ListTile(
            leading: _settingsIcon(Icons.help_outline, ChartColors.magenta),
            title: Text(l10n.helpSupport),
            subtitle: Text(l10n.helpSupportDesc),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HelpSupportScreen())),
          ),
          ListTile(
            leading: _settingsIcon(Icons.language, ChartColors.yellow),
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
