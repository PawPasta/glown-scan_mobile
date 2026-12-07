import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glown_scan_mobile/core/widgets/experience_widgets.dart';
import 'package:glown_scan_mobile/features/account/services/account_api.dart';
import 'package:glown_scan_mobile/features/home/services/dashboard_api.dart';
import 'package:glown_scan_mobile/features/home/widgets/home_overview.dart';
import 'package:glown_scan_mobile/features/skin/services/skin_care_api.dart';

void main() {
  testWidgets(
    'shows loading, personalised history and navigation despite an unavailable routine',
    (tester) async {
      final pending = Completer<DashboardData>();
      final destinations = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeOverview(
              api: _DashboardApi(pending.future),
              onNavigate: destinations.add,
            ),
          ),
        ),
      );
      expect(find.byType(ContentSkeleton), findsOneWidget);
      await tester.tap(find.text('Start a scan'));
      expect(destinations, [2]);
      pending.complete(
        const DashboardData(
          profile: DashboardSection(
            value: UserProfile(
              id: 'p1',
              fullName: 'An',
              avatarUrl: null,
              dateOfBirth: null,
              gender: null,
            ),
          ),
          history: DashboardSection(
            value: SkinAnalysisHistory(
              items: [
                SkinAnalysisSession(
                  id: 's1',
                  status: 'RUNNING',
                  createdAt: '2026-12-03',
                ),
              ],
              total: 1,
              page: 1,
              limit: 1,
            ),
          ),
          today: DashboardSection(unavailable: true),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('View analyses'), 180);
      expect(find.text('Welcome back, An'), findsOneWidget);
      expect(find.textContaining('Analysis in progress'), findsOneWidget);
      await tester.tap(find.text('View analyses'));
      await tester.scrollUntilVisible(find.text('Open routine'), 180);
      await tester.ensureVisible(find.text('Open routine'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open routine'));
      expect(destinations, [2, 1, 3]);
      expect(
        find.text('These skincare features are not available yet.'),
        findsNothing,
      );
    },
  );

  testWidgets('overview supports large text at 320dp', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: Scaffold(
            body: HomeOverview(
              api: _DashboardApi(
                Future.value(
                  const DashboardData(
                    profile: DashboardSection(),
                    history: DashboardSection(),
                    today: DashboardSection(),
                  ),
                ),
              ),
              onNavigate: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Open routine'), 200);
    expect(tester.takeException(), isNull);
  });
}

class _DashboardApi implements DashboardApiContract {
  const _DashboardApi(this.data);
  final Future<DashboardData> data;
  @override
  Future<DashboardData> load() => data;
}
