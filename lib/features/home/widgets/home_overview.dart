import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/experience_widgets.dart';
import '../services/dashboard_api.dart';

class HomeOverview extends StatefulWidget {
  const HomeOverview({required this.onNavigate, this.api, super.key});
  final ValueChanged<int> onNavigate;
  final DashboardApiContract? api;

  @override
  State<HomeOverview> createState() => _HomeOverviewState();
}

class _HomeOverviewState extends State<HomeOverview> {
  late final DashboardApiContract _api = widget.api ?? DashboardApi();
  late Future<DashboardData> _data = _api.load();

  Future<void> _refresh() async {
    final next = _api.load();
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {
      // The FutureBuilder renders the recoverable load error.
    }
  }

  @override
  void dispose() {
    if (widget.api == null && _api is DashboardApi) (_api).close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _refresh,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      children: [
        Text(
          'Care that starts with understanding.',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.sand,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.camera_alt_outlined,
                color: AppTheme.deepRose,
                size: 32,
              ),
              const SizedBox(height: 12),
              Text(
                'A moment for yourself',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Take a photo for a cosmetic skin estimate. You choose when to capture and which photo to use.',
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => widget.onNavigate(2),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Start a scan'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FutureBuilder<DashboardData>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const ContentSkeleton();
            }
            if (snapshot.hasError) {
              return ActionMessage(
                title: 'Your overview could not load',
                message: 'You can still start a scan or open a tab below.',
                actionLabel: 'Try again',
                onAction: _refresh,
              );
            }
            final data = snapshot.requireData;
            final name = data.profile.value?.fullName?.trim();
            final items = data.history.value?.items;
            final latest = items == null || items.isEmpty ? null : items.first;
            final today = data.today.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  name == null || name.isEmpty
                      ? 'Welcome back'
                      : 'Welcome back, $name',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                _OverviewTile(
                  icon: Icons.history,
                  title: 'Latest analysis',
                  description: data.history.unavailable
                      ? 'Your recent analysis could not load.'
                      : latest == null
                      ? 'Your first report will appear here.'
                      : '${analysisStatusLabel(latest.status)} · ${readableDate(latest.createdAt)}',
                  action: latest == null && !data.history.unavailable
                      ? 'Start a scan'
                      : 'View analyses',
                  onTap: () => widget.onNavigate(
                    latest == null && !data.history.unavailable ? 2 : 1,
                  ),
                ),
                const SizedBox(height: 12),
                _OverviewTile(
                  icon: Icons.spa_outlined,
                  title: 'Today’s routine',
                  description: data.today.unavailable
                      ? 'Open Routine to check access or try again.'
                      : today == null
                      ? 'Build a routine at your own pace.'
                      : '${today.completedStepIds.length} steps checked off · ${today.completionPercent}% complete',
                  action: 'Open routine',
                  onTap: () => widget.onNavigate(3),
                ),
                if (data.profile.unavailable ||
                    data.history.unavailable ||
                    data.today.unavailable)
                  TextButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh overview'),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _OverviewTile extends StatelessWidget {
  const _OverviewTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.action,
    required this.onTap,
  });
  final IconData icon;
  final String title, description, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      border: Border.all(color: AppTheme.softBorder),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icon, color: AppTheme.deepRose),
        const SizedBox(height: 8),
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(description),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    ),
  );
}
