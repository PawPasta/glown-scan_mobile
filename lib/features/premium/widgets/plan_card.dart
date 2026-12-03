import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../services/entitlement_api.dart';
import 'subscription_button.dart';

class PlanCard extends StatefulWidget {
  const PlanCard({this.api, super.key});
  final EntitlementApiContract? api;

  @override
  State<PlanCard> createState() => _PlanCardState();
}

class _PlanCardState extends State<PlanCard> with WidgetsBindingObserver {
  EntitlementApi? _ownedApi;
  late Future<AccountEntitlements> _data = _load();

  Future<AccountEntitlements> _load() async =>
      (widget.api ?? (_ownedApi ??= EntitlementApi())).getEntitlements();

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _data = next;
    });
    try {
      await next;
    } catch (_) {
      // Keep the plan explicitly unavailable, with the refresh action visible.
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ownedApi?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppTheme.sand,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.workspace_premium_outlined, color: AppTheme.deepRose),
        const SizedBox(height: 12),
        FutureBuilder<AccountEntitlements>(
          future: _data,
          builder: (context, snapshot) => Text(
            snapshot.connectionState != ConnectionState.done
                ? 'Checking your plan…'
                : snapshot.hasError
                ? 'Your plan is unavailable. Try refreshing.'
                : 'Your plan: ${snapshot.requireData.label}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Manage your subscription securely on the GlowScan website. Your access is checked again when you return.',
        ),
        const SizedBox(height: 12),
        const SubscriptionButton(),
        TextButton.icon(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh plan'),
        ),
      ],
    ),
  );
}
