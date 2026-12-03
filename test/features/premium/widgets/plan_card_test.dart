import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glown_scan_mobile/features/premium/services/entitlement_api.dart';
import 'package:glown_scan_mobile/features/premium/widgets/plan_card.dart';
import 'package:glown_scan_mobile/features/premium/widgets/subscription_button.dart';

void main() {
  testWidgets('refreshes the server plan when returning to the app', (
    tester,
  ) async {
    final api = _PlanApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlanCard(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your plan: Free'), findsOneWidget);
    api.plan = 'PREMIUM';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Your plan: Premium'), findsOneWidget);
    expect(api.calls, 2);
  });

  testWidgets('an unavailable plan has a recovery action', (tester) async {
    final api = _PlanApi()..fail = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlanCard(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your plan: Free'), findsNothing);
    expect(find.textContaining('Your plan is unavailable'), findsOneWidget);
    await tester.tap(find.text('Refresh plan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Your plan is unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
    api.fail = false;
    await tester.tap(find.text('Refresh plan'));
    await tester.pumpAndSettle();
    expect(find.text('Your plan: Free'), findsOneWidget);
  });

  testWidgets(
    'website handoff reports failure and refreshes after a successful return',
    (tester) async {
      var open = false;
      var refreshes = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SubscriptionButton(
              onReturn: () => refreshes++,
              openWebsite: (uri) async {
                expect(uri.scheme, 'https');
                expect(uri.query, isEmpty);
                return open;
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Manage plan on website'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not open the GlowScan website'),
        findsOneWidget,
      );
      open = true;
      await tester.tap(find.text('Manage plan on website'));
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(refreshes, 1);
    },
  );
}

class _PlanApi implements EntitlementApiContract {
  String plan = 'FREE';
  bool fail = false;
  int calls = 0;
  @override
  Future<AccountEntitlements> getEntitlements() async {
    calls++;
    if (fail) throw StateError('Private server message');
    return AccountEntitlements(plan: plan);
  }
}
