import 'package:url_launcher/url_launcher.dart';

/// Support inbox that trial/subscription prompts point users at (also
/// hardcoded into [SubscriptionBanner]'s copy).
const supportEmail = 'plantparkgroup@gmail.com';

/// Opens the device's mail app with [subject]/[body] pre-filled so the user
/// never has to type the message by hand -- just hit send. Returns false if
/// no mail app could be launched (e.g. no mail client configured).
Future<bool> launchSupportEmail({required String subject, required String body, String to = supportEmail}) {
  final uri = Uri(
    scheme: 'mailto',
    path: to,
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
  return launchUrl(uri);
}
