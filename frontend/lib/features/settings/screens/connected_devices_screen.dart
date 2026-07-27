import 'package:flutter/material.dart';

/// Bluetooth barcode scanner / label printer pairing UI. This is a settings
/// surface for future hardware integration -- no scanner/printer SDK is
/// wired up yet, so "Pair device" is a placeholder action.
class ConnectedDevicesScreen extends StatelessWidget {
  const ConnectedDevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Connected Devices')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _DeviceCard(icon: Icons.qr_code_scanner, title: 'Barcode scanner'),
          const SizedBox(height: 16),
          _DeviceCard(icon: Icons.print_outlined, title: 'Label / receipt printer'),
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [Icon(icon, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 8), Text(title, style: Theme.of(context).textTheme.titleMedium)]),
            const SizedBox(height: 8),
            const Text('No device paired'),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Bluetooth pairing is not yet available on this build.')),
                );
              },
              child: const Text('Pair device'),
            ),
          ],
        ),
      ),
    );
  }
}
