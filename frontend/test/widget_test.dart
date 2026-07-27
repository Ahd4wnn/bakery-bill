import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bakery_billing/main.dart';

void main() {
  testWidgets('App boots to the login screen when logged out', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: BakeryBillingApp()));
    await tester.pumpAndSettle();

    expect(find.text('Bakery Billing System'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });
}
