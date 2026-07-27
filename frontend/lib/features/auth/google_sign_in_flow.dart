import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/mailto.dart';
import '../../services/auth_controller.dart';
import '../../widgets/top_banner.dart';

/// Shared "Continue with Google" flow used by both the Login and Register
/// screens -- signs in via the native account picker, links/logs in a known
/// account, or (for a brand-new email) collects just the bakery name inline
/// and self-registers exactly like the password path. Shows its own top
/// banner on success; the caller decides whether to pop (Register, since
/// it's a pushed route) or not (Login, which the root router swaps out from
/// under itself once auth state changes).
Future<void> performGoogleSignIn(BuildContext context, WidgetRef ref) async {
  final auth = ref.read(authControllerProvider.notifier);
  final account = await auth.beginGoogleSignIn();
  if (account == null) return; // user backed out of the picker

  final googleAuth = await account.authentication;
  final idToken = googleAuth.idToken;
  if (idToken == null) {
    throw ApiException('Could not get Google credentials. Please try again.');
  }

  bool isNewSignup = false;
  String? newBakeryName;
  try {
    await auth.continueWithGoogle(idToken: idToken, googleName: account.displayName, googleEmail: account.email);
  } on NeedsBakeryDetailsException catch (pending) {
    if (!context.mounted) return;
    final details = await showGoogleBakeryDetailsDialog(context, suggestedName: pending.name);
    if (details == null) return; // user backed out of the bakery-details step
    await auth.continueWithGoogle(
      idToken: pending.idToken,
      bakeryName: details.name,
      bakeryAddress: details.address,
      bakeryPhone: details.phone,
      googleName: pending.name,
      googleEmail: pending.email,
    );
    isNewSignup = true;
    newBakeryName = details.name;
  }

  if (!context.mounted) return;
  if (isNewSignup) {
    showTopBanner(
      context,
      message: 'Welcome, $newBakeryName! Your 30-day free trial has started.',
      icon: Icons.celebration_outlined,
      duration: const Duration(seconds: 6),
      actionLabel: 'Email us',
      onAction: () => launchSupportEmail(
        subject: 'Trial account setup — $newBakeryName',
        body: 'Hi team,\n\nI just created a trial account for "$newBakeryName" via Google sign-in and would '
            'like a hand getting set up.\n\nThanks!',
      ),
    );
  } else {
    showTopBanner(context, message: 'Signed in with Google.', icon: Icons.login);
  }
}

class GoogleBakeryDetails {
  const GoogleBakeryDetails({required this.name, this.address, this.phone});
  final String name;
  final String? address;
  final String? phone;
}

/// Shown only for a brand-new email signing in with Google for the first
/// time -- Google gives us the person's name/email, but never a bakery, so
/// this collects just enough to finish self-registration.
Future<GoogleBakeryDetails?> showGoogleBakeryDetailsDialog(BuildContext context, {String? suggestedName}) {
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final addressController = TextEditingController();
  final phoneController = TextEditingController();

  return showDialog<GoogleBakeryDetails>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('Almost done'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              suggestedName == null ? 'What\'s your bakery called?' : 'Hi $suggestedName! What\'s your bakery called?',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Bakery name', prefixIcon: Icon(Icons.storefront_outlined)),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: addressController,
              decoration: const InputDecoration(labelText: 'Address (optional)', prefixIcon: Icon(Icons.place_outlined)),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone (optional)', prefixIcon: Icon(Icons.call_outlined)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              GoogleBakeryDetails(
                name: nameController.text.trim(),
                address: addressController.text.trim().isEmpty ? null : addressController.text.trim(),
                phone: phoneController.text.trim().isEmpty ? null : phoneController.text.trim(),
              ),
            );
          },
          child: const Text('Finish'),
        ),
      ],
    ),
  );
}
