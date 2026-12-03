import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/widgets/experience_widgets.dart';
import '../../camera/services/skin_analysis_live_updates.dart';
import '../services/analysis_session_controller.dart';
import '../services/skin_care_api.dart';
import '../widgets/skin_analysis_result_view.dart';

class AnalysisDetailPage extends StatelessWidget {
  const AnalysisDetailPage({
    required this.session,
    required this.loadSession,
    super.key,
  });
  final SkinAnalysisSession session;
  final Future<SkinAnalysisSession> Function(String) loadSession;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Analysis report')),
    body: AnalysisSessionView(initial: session, loadSession: loadSession),
  );
}

class AnalysisSessionView extends StatefulWidget {
  const AnalysisSessionView({
    required this.initial,
    required this.loadSession,
    this.events,
    this.onOpenHistory,
    this.onNewScan,
    super.key,
  });
  final SkinAnalysisSession initial;
  final Future<SkinAnalysisSession> Function(String) loadSession;
  final Stream<void>? events;
  final VoidCallback? onOpenHistory, onNewScan;

  @override
  State<AnalysisSessionView> createState() => _AnalysisSessionViewState();
}

class _AnalysisSessionViewState extends State<AnalysisSessionView>
    with WidgetsBindingObserver {
  SkinAnalysisLiveUpdates? _live;
  late final AnalysisSessionController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final events =
        widget.events ??
        (widget.initial.isComplete
            ? null
            : (_live = SkinAnalysisLiveUpdates())
                  .watch(widget.initial.id)
                  .map<void>((_) {}));
    _controller = AnalysisSessionController(
      initial: widget.initial,
      loadSession: widget.loadSession,
      events: events,
    );
    unawaited(_controller.refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_controller.refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _live?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final session = _controller.session;
      return RefreshIndicator(
        onRefresh: _controller.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              analysisStatusLabel(session.status),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text('Created ${readableDate(session.createdAt)}'),
            if (session.completedAt != null)
              Text('Completed ${readableDate(session.completedAt)}'),
            const SizedBox(height: 16),
            if (!session.isComplete) ...[
              const LinearProgressIndicator(
                semanticsLabel: 'Waiting for analysis',
              ),
              const SizedBox(height: 16),
              Text(
                session.status == 'RUNNING'
                    ? 'GlowScan AI is analyzing your photo.'
                    : 'Your photo is uploaded. Waiting for GlowScan AI.',
              ),
              const SizedBox(height: 8),
              const Text(
                'You can leave this screen. Open Analysis later to see the latest status and your report.',
              ),
            ] else if (session.status == 'FAILED')
              ActionMessage(
                title: 'Please try a new photo',
                message: 'This analysis could not finish. Use even lighting and keep the camera steady.',
                icon: Icons.error_outline,
                actionLabel: 'Start a new scan',
                onAction: widget.onNewScan,
              )
            else
              SkinAnalysisResultView(
                result: session.result,
                requiresPremium: session.requiresPremium,
                onRefresh: () => unawaited(_controller.refresh()),
              ),
            if (_controller.message != null) ...[
              const SizedBox(height: 16),
              Text(_controller.message!, semanticsLabel: _controller.message),
            ],
            TextButton.icon(
              onPressed: _controller.refreshing ? null : _controller.refresh,
              icon: const Icon(Icons.refresh),
              label: Text(
                _controller.refreshing ? 'Refreshing…' : 'Refresh status',
              ),
            ),
            if (widget.onOpenHistory != null)
              OutlinedButton(
                onPressed: widget.onOpenHistory,
                child: const Text('View analysis history'),
              ),
            if (session.status == 'SUCCEEDED' && widget.onNewScan != null)
              TextButton(
                onPressed: widget.onNewScan,
                child: const Text('Start a new scan'),
              ),
          ],
        ),
      );
    },
  );
}
