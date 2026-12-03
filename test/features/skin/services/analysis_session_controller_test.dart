import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:glown_scan_mobile/features/skin/services/analysis_session_controller.dart';
import 'package:glown_scan_mobile/features/skin/services/skin_care_api.dart';

void main() {
  const queued = SkinAnalysisSession(id: 'session-1', status: 'QUEUED');
  testWidgets(
    'polls without live events, tolerates repeated attempts and stops at terminal state',
    (tester) async {
      await tester.pump();
      var calls = 0;
      final requestedIds = <String>[];
      final states = ['RUNNING', 'QUEUED', 'SUCCEEDED'];
      final controller = AnalysisSessionController(
        initial: queued,
        loadSession: (id) async {
          requestedIds.add(id);
          return SkinAnalysisSession(id: id, status: states[calls++]);
        },
      );
      addTearDown(controller.dispose);
      for (final status in states) {
        await tester.pump(const Duration(seconds: 4));
        await tester.pump();
        expect(controller.message, isNull);
        expect(
          controller.session.status,
          status,
          reason: 'Status reads: $calls',
        );
      }
      await tester.pump(const Duration(seconds: 20));
      expect(calls, 3);
      expect(requestedIds, List.filled(3, queued.id));
    },
  );

  testWidgets('live events reconcile REST and serialize concurrent refreshes', (
    tester,
  ) async {
    final events = StreamController<void>.broadcast(sync: true);
    final pending = Completer<SkinAnalysisSession>();
    var calls = 0;
    var active = 0;
    var maximumActive = 0;
    final controller = AnalysisSessionController(
      initial: queued,
      events: events.stream,
      loadSession: (id) async {
        calls++;
        active++;
        maximumActive = active > maximumActive ? active : maximumActive;
        final result = calls == 1
            ? await pending.future
            : SkinAnalysisSession(
                id: id,
                status: 'SUCCEEDED',
                result: const {
                  'summary': {
                    'notes': ['From REST'],
                  },
                },
              );
        active--;
        return result;
      },
    );
    addTearDown(() async {
      controller.dispose();
      await events.close();
    });
    events.add(null);
    events.add(null);
    expect(calls, 1);
    pending.complete(
      const SkinAnalysisSession(id: 'session-1', status: 'RUNNING'),
    );
    await tester.pump();
    expect(calls, 2);
    expect(maximumActive, 1);
    expect(controller.session.status, 'SUCCEEDED');
    expect(controller.session.result, {
      'summary': {
        'notes': ['From REST'],
      },
    });
  });

  testWidgets(
    'a failed status read retains the session and recovers on retry',
    (tester) async {
      var offline = true;
      final controller = AnalysisSessionController(
        initial: queued,
        loadSession: (id) async {
          if (offline) throw StateError('Internal error must not be exposed');
          return SkinAnalysisSession(id: id, status: 'SUCCEEDED');
        },
      );
      addTearDown(controller.dispose);
      await controller.refresh();
      expect(controller.session.id, queued.id);
      expect(controller.message, contains('Check your connection'));
      expect(controller.message, isNot(contains('Internal error')));
      offline = false;
      await controller.refresh();
      expect(controller.message, isNull);
      expect(controller.session.isComplete, isTrue);
    },
  );

  testWidgets(
    'leaving the screen stops polling and ignores an in-flight response',
    (tester) async {
      final pending = Completer<SkinAnalysisSession>();
      var notifications = 0;
      var requests = 0;
      final controller = AnalysisSessionController(
        initial: queued,
        loadSession: (_) {
          requests++;
          return pending.future;
        },
      )..addListener(() => notifications++);
      final future = controller.refresh();
      expect(notifications, 1);
      controller.dispose();
      pending.complete(
        const SkinAnalysisSession(id: 'session-1', status: 'SUCCEEDED'),
      );
      await future;
      await tester.pump(const Duration(seconds: 20));
      expect(notifications, 1);
      expect(requests, 1);
    },
  );
}
