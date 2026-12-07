import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Open the website without sending session credentials in the URL.
class SubscriptionButton extends StatefulWidget {
  const SubscriptionButton({this.onReturn, this.openWebsite, super.key});
  final VoidCallback? onReturn;
  final Future<bool> Function(Uri)? openWebsite;

  @override
  State<SubscriptionButton> createState() => _SubscriptionButtonState();
}

class _SubscriptionButtonState extends State<SubscriptionButton>
    with WidgetsBindingObserver {
  bool _opening = false;
  bool _awaitingReturn = false;
  static final _website = Uri.parse(
    const String.fromEnvironment(
      'GLOWNSCAN_WEBSITE_URL',
      defaultValue: 'https://glownscanwebsite.vercel.app/',
    ),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _awaitingReturn) {
      _awaitingReturn = false;
      widget.onReturn?.call();
    }
  }

  Future<void> _open() async {
    setState(() => _opening = true);
    _awaitingReturn = true;
    try {
      final opened =
          _website.scheme == 'https' &&
          _website.hasAuthority &&
          await (widget.openWebsite?.call(_website) ??
              launchUrl(_website, mode: LaunchMode.externalApplication));
      if (!opened) throw StateError('Website unavailable');
    } catch (_) {
      _awaitingReturn = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open the GlowScan website. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: _opening ? null : _open,
    icon: const Icon(Icons.open_in_new),
    label: Text(_opening ? 'Opening website…' : 'Manage plan on website'),
  );
}
