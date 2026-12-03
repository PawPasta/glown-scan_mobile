import 'package:flutter/material.dart';

import '../../../core/widgets/experience_widgets.dart';
import '../../premium/services/entitlement_api.dart';
import '../../premium/widgets/plan_card.dart';
import '../services/account_api.dart';
import '../../notifications/pages/notifications_page.dart';
import 'change_password_page.dart';
import 'profile_page.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({
    required this.onLogout,
    this.accountApi,
    this.entitlementApi,
    super.key,
  });

  final VoidCallback onLogout;
  final AccountApiContract? accountApi;
  final EntitlementApiContract? entitlementApi;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final AccountApiContract _accountApi = widget.accountApi ?? AccountApi();
  late Future<UserProfile> _profile = _accountApi.getProfile();

  @override
  void dispose() {
    if (widget.accountApi == null && _accountApi is AccountApi) {
      _accountApi.close();
    }
    super.dispose();
  }

  Future<void> _openPage(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) {
      setState(() {
        _profile = _accountApi.getProfile();
      });
    }
  }

  Widget _accountButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool isDestructive = false,
  }) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: Icon(icon),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      foregroundColor: isDestructive
          ? Theme.of(context).colorScheme.error
          : null,
      minimumSize: const Size.fromHeight(56),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 20),
    ),
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      FutureBuilder<UserProfile>(
        future: _profile,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const ContentSkeleton();
          }
          if (snapshot.hasError) {
            return ActionMessage(
              title: 'Your profile could not load',
              message: 'Check your connection and try again.',
              actionLabel: 'Retry profile',
              onAction: () => setState(() {
                _profile = _accountApi.getProfile();
              }),
            );
          }
          final profile = snapshot.requireData;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ClipOval(
                  child: profile.avatarUrl == null
                      ? const CircleAvatar(
                          radius: 36,
                          child: Icon(Icons.person, size: 36),
                        )
                      : Image.network(
                          profile.avatarUrl!,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const CircleAvatar(
                            radius: 36,
                            child: Icon(Icons.person, size: 36),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                profile.fullName?.trim().isNotEmpty == true
                    ? profile.fullName!
                    : 'Your account',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
      PlanCard(api: widget.entitlementApi),
      const SizedBox(height: 24),
      Text(
        'Personal details & security',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 12),
      _accountButton(
        icon: Icons.person_outline_rounded,
        label: 'Profile',
        onPressed: () => _openPage(ProfilePage(accountApi: _accountApi)),
      ),
      const SizedBox(height: 12),
      _accountButton(
        icon: Icons.lock_outline_rounded,
        label: 'Change password',
        onPressed: () => _openPage(ChangePasswordPage(accountApi: _accountApi)),
      ),
      const SizedBox(height: 24),
      Text('Preferences', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      _accountButton(
        icon: Icons.notifications_outlined,
        label: 'Notifications',
        onPressed: () => _openPage(const NotificationsPage()),
      ),
      const SizedBox(height: 24),
      const Divider(),
      const SizedBox(height: 12),
      _accountButton(
        icon: Icons.logout_rounded,
        label: 'Log out',
        onPressed: widget.onLogout,
        isDestructive: true,
      ),
    ],
  );
}
