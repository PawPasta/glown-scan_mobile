import 'dart:async';

import 'package:flutter/foundation.dart';

import 'skin_care_api.dart';

/// Events only trigger REST reconciliation. They never supply result data.
class AnalysisSessionController extends ChangeNotifier {
  AnalysisSessionController({
    required SkinAnalysisSession initial,
    required this.loadSession,
    Stream<void>? events,
    Duration pollInterval = const Duration(seconds: 4),
  }) : session = initial {
    if (!initial.isComplete) {
      _timer = Timer.periodic(pollInterval, (_) => unawaited(refresh()));
      _events = events?.listen(
        (_) => unawaited(refresh()),
        onError: (Object _) {},
      );
    }
  }

  final Future<SkinAnalysisSession> Function(String) loadSession;
  SkinAnalysisSession session;
  String? message;
  bool refreshing = false;
  bool _disposed = false;
  bool _refreshAgain = false;
  Timer? _timer;
  StreamSubscription<void>? _events;

  Future<void> refresh() async {
    if (_disposed) return;
    if (refreshing) {
      _refreshAgain = true;
      return;
    }
    refreshing = true;
    notifyListeners();
    try {
      final next = await loadSession(session.id);
      if (_disposed) return;
      session = next;
      message = null;
      if (next.isComplete) {
        _timer?.cancel();
        unawaited(_events?.cancel());
      }
    } catch (_) {
      if (!_disposed) message = 'Could not refresh this report. Check your connection and try again.';
    } finally {
      if (!_disposed) {
        refreshing = false;
        notifyListeners();
        if (_refreshAgain) {
          _refreshAgain = false;
          unawaited(refresh());
        }
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    unawaited(_events?.cancel());
    super.dispose();
  }
}
