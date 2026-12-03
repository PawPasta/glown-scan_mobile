import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A static skeleton respects reduced motion and does not imply real progress.
class ContentSkeleton extends StatelessWidget {
  const ContentSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading content',
    liveRegion: true,
    child: ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final height in [24.0, 88.0, 88.0])
              Container(
                height: height,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppTheme.sand,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class ActionMessage extends StatelessWidget {
  const ActionMessage({
    required this.title,
    required this.message,
    this.icon = Icons.info_outline,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icon, color: AppTheme.deepRose, size: 32),
        const SizedBox(height: 12),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(message),
        if (onAction != null && actionLabel != null) ...[
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ],
    ),
  );
}

String readableDate(String? value) {
  if (value == null || value.isEmpty) return 'Date unavailable';
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = parsed.toLocal();
  final date = '${local.day} ${months[local.month - 1]} ${local.year}';
  if (!value.contains('T')) return date;
  return '$date · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String analysisStatusLabel(String status) => switch (status) {
  'QUEUED' => 'Waiting to begin',
  'RUNNING' => 'Analysis in progress',
  'SUCCEEDED' => 'Report ready',
  'FAILED' => 'Analysis could not finish',
  _ => 'Checking analysis status',
};
