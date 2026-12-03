import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/storage/auth_session_storage.dart';
import '../../../core/storage/installation_storage.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/pages/account_page.dart';
import '../../auth/pages/login_page.dart';
import '../../camera/pages/camera_analysis_page.dart';
import '../../notifications/services/device_registration_service.dart';
import '../../routine/pages/routine_page.dart';
import '../../skin/pages/skin_hub_page.dart';
import '../services/dashboard_api.dart';
import '../widgets/home_overview.dart';

class HomePage extends StatefulWidget {
  const HomePage({this.sessionStorage, this.dashboardApi, super.key});

  final AuthSessionStore? sessionStorage;
  final DashboardApiContract? dashboardApi;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _titles = ['Home', 'Analysis', 'Camera', 'Routine', 'Account'];
  int _selectedIndex = 0;

  void _selectTab(int index) => setState(() => _selectedIndex = index);

  Future<void> _logout() async {
    final sessionStorage = widget.sessionStorage ?? AuthSessionStorage();
    final messenger = ScaffoldMessenger.of(context);
    final logoutWarnings = <String>[];
    final apiClient = ApiClient();
    try {
      await DeviceSyncCoordinator.instance.stop();
    } catch (_) {
      logoutWarnings.add('Push notification sync could not be stopped.');
    }
    try {
      final deviceApi = DeviceApiClient(apiClient: apiClient);
      await DeviceRegistrationService(
        deviceApi: deviceApi,
        installationStore: InstallationStorage(),
      ).unregister();
    } catch (_) {
      logoutWarnings.add(
        'Push notifications could not be disabled on the server.',
      );
    }
    try {
      final refreshToken = await sessionStorage.readRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await apiClient.post(
          ApiEndpoints.logout,
          json: {'refreshToken': refreshToken},
          accessToken: await sessionStorage.readAccessToken(),
          requiresAuth: true,
        );
      }
    } catch (_) {
      logoutWarnings.add('Server sign-out could not be completed.');
    } finally {
      apiClient.close();
      await sessionStorage.clear();
    }

    if (!mounted) return;
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      (_) => false,
    );
    if (logoutWarnings.isNotEmpty) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Signed out on this device. ${logoutWarnings.join(' ')}',
          ),
        ),
      );
    }
  }

  Widget _bodyForSelectedTab() => switch (_selectedIndex) {
    0 => HomeOverview(api: widget.dashboardApi, onNavigate: _selectTab),
    1 => SkinHubPage(onNewScan: () => _selectTab(2)),
    2 => CameraAnalysisPage(onOpenHistory: () => _selectTab(1)),
    3 => const RoutinePage(),
    4 => AccountPage(onLogout: _logout),
    _ => HomeOverview(api: widget.dashboardApi, onNavigate: _selectTab),
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_titles[_selectedIndex]),
      centerTitle: _selectedIndex == 0,
    ),
    body: SafeArea(child: _bodyForSelectedTab()),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        setState(() => _selectedIndex = index);
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.face_retouching_natural_outlined),
          selectedIcon: Icon(Icons.face_retouching_natural),
          label: 'Analysis',
        ),
        NavigationDestination(
          icon: _CameraTabIcon(selected: false),
          selectedIcon: _CameraTabIcon(selected: true),
          label: 'Camera',
        ),
        NavigationDestination(
          icon: Icon(Icons.spa_outlined),
          selectedIcon: Icon(Icons.spa_rounded),
          label: 'Routine',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Account',
        ),
      ],
    ),
  );
}

class _CameraTabIcon extends StatelessWidget {
  const _CameraTabIcon({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: selected ? AppTheme.deepRose : AppTheme.rose,
      shape: BoxShape.circle,
    ),
    child: const Icon(
      Icons.camera_alt_rounded,
      color: AppTheme.paper,
      size: 22,
    ),
  );
}
