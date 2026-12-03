import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/widgets/experience_widgets.dart';
import '../services/notification_api.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({this.api, super.key});
  final NotificationApiContract? api;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final NotificationApiContract _api = widget.api ?? NotificationApi();
  late Future<_NotificationData> _data = _load();
  bool _isLoadingMore = false;
  bool _saving = false;
  Future<_NotificationData> _load() async => _NotificationData(
    await _api.getPreferences(),
    await _api.getNotifications(),
  );

  Future<void> _loadMore(_NotificationData current) async {
    if (_isLoadingMore || !current.inbox.hasMore) return;
    setState(() => _isLoadingMore = true);
    try {
      final next = await _api.getNotifications(
        page: current.inbox.page + 1,
        limit: current.inbox.limit,
      );
      if (mounted) {
        setState(() {
          _data = Future.value(
            _NotificationData(
              current.preferences,
              NotificationInbox(
                items: [...current.inbox.items, ...next.items],
                total: next.total,
                page: next.page,
                limit: next.limit,
              ),
            ),
          );
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  @override
  void dispose() {
    if (widget.api == null && _api is NotificationApi) {
      (_api).close();
    }
    super.dispose();
  }

  Future<void> _mutate(Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
      if (mounted) {
        setState(() {
          _data = _load();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Your changes could not be saved. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save(NotificationPreferences value) => _mutate(() async {
    await _api.savePreferences(value);
  });

  NotificationPreferences _copyPreferences(
    NotificationPreferences current, {
    bool? routineReminders,
    bool? analysisUpdates,
    bool? productRecommendations,
    bool? marketing,
  }) => NotificationPreferences(
    routineReminders: routineReminders ?? current.routineReminders,
    analysisUpdates: analysisUpdates ?? current.analysisUpdates,
    productRecommendations:
        productRecommendations ?? current.productRecommendations,
    marketing: marketing ?? current.marketing,
    reminderTime: current.reminderTime,
    timezone: current.timezone,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: FutureBuilder<_NotificationData>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const ContentSkeleton();
        }
        if (snapshot.hasError) {
          return ActionMessage(
            title: 'Notifications could not load',
            message: 'Check your connection and try again.',
            actionLabel: 'Try again',
            onAction: () => setState(() {
              _data = _load();
            }),
          );
        }
        final data = snapshot.requireData;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Preferences', style: Theme.of(context).textTheme.titleLarge),
            SwitchListTile(
              title: const Text('Routine reminders'),
              value: data.preferences.routineReminders,
              onChanged: _saving
                  ? null
                  : (v) => _save(
                      _copyPreferences(data.preferences, routineReminders: v),
                    ),
            ),
            SwitchListTile(
              title: const Text('Analysis updates'),
              value: data.preferences.analysisUpdates,
              onChanged: _saving
                  ? null
                  : (v) => _save(
                      _copyPreferences(data.preferences, analysisUpdates: v),
                    ),
            ),
            SwitchListTile(
              title: const Text('Product recommendations'),
              value: data.preferences.productRecommendations,
              onChanged: _saving
                  ? null
                  : (v) => _save(
                      _copyPreferences(
                        data.preferences,
                        productRecommendations: v,
                      ),
                    ),
            ),
            SwitchListTile(
              title: const Text('Marketing updates'),
              value: data.preferences.marketing,
              onChanged: _saving
                  ? null
                  : (v) =>
                        _save(_copyPreferences(data.preferences, marketing: v)),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Routine reminder time'),
              subtitle: Text(
                data.preferences.reminderTime ?? 'Not configured by server',
              ),
              trailing: Text(data.preferences.timezone ?? ''),
            ),
            const SizedBox(height: 18),
            Text('Inbox', style: Theme.of(context).textTheme.titleLarge),
            TextButton(
              onPressed: _saving ? null : () => _mutate(_api.markAllRead),
              child: const Text('Mark all as read'),
            ),
            if (data.inbox.items.isEmpty)
              const ActionMessage(
                title: 'You are all caught up',
                message: 'New updates will appear here. You can choose which updates to receive in Preferences.',
              ),
            ...data.inbox.items.map(
              (item) => ListTile(
                title: Text(item.title),
                subtitle: Text(
                  item.createdAt == null
                      ? item.body
                      : '${item.body}\n${readableDate(item.createdAt)}',
                ),
                trailing: item.read ? null : const Icon(Icons.circle, size: 10),
                onTap: _saving || item.read
                    ? null
                    : () => _mutate(() => _api.markRead(item.id)),
              ),
            ),
            if (data.inbox.hasMore)
              Center(
                child: TextButton.icon(
                  onPressed: _isLoadingMore ? null : () => _loadMore(data),
                  icon: _isLoadingMore
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.expand_more),
                  label: Text(_isLoadingMore ? 'Loading…' : 'Load more'),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _NotificationData {
  const _NotificationData(this.preferences, this.inbox);
  final NotificationPreferences preferences;
  final NotificationInbox inbox;

  List<AppNotification> get items => inbox.items;
}
