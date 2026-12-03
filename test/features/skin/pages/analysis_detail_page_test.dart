import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glown_scan_mobile/features/skin/pages/analysis_detail_page.dart';
import 'package:glown_scan_mobile/features/skin/services/skin_care_api.dart';

void main() {
  testWidgets(
    'reopens a queued session and shows the authoritative completed report',
    (tester) async {
      const queued = SkinAnalysisSession(id: 'queued-id', status: 'QUEUED');
      var current = queued;
      var historyOpened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnalysisSessionView(
              initial: queued,
              events: const Stream.empty(),
              loadSession: (id) async {
                expect(id, queued.id);
                return current;
              },
              onOpenHistory: () => historyOpened = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Waiting to begin'), findsOneWidget);
      await tester.tap(find.text('View analysis history'));
      expect(historyOpened, isTrue);
      current = const SkinAnalysisSession(
        id: 'queued-id',
        status: 'SUCCEEDED',
        result: {
          'summary': {
            'notes': ['Your report is ready.'],
            'overallSkinScore': 75,
            'confidence': .8,
          },
          'quality': {'accepted': true, 'issues': []},
          'premiumRequired': true,
        },
      );
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.text('Report ready'), findsOneWidget);
      expect(find.text('Your report is ready.'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
