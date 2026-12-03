import '../../account/services/account_api.dart';
import '../../routine/services/routine_api.dart';
import '../../skin/services/skin_care_api.dart';

class DashboardSection<T> {
  const DashboardSection({this.value, this.unavailable = false});
  final T? value;
  final bool unavailable;
}

class DashboardData {
  const DashboardData({
    required this.profile,
    required this.history,
    required this.today,
  });
  final DashboardSection<UserProfile> profile;
  final DashboardSection<SkinAnalysisHistory> history;
  final DashboardSection<RoutineToday> today;
}

abstract interface class DashboardApiContract {
  Future<DashboardData> load();
}

class DashboardApi implements DashboardApiContract {
  AccountApi? _account;
  SkinCareApi? _skin;
  RoutineApi? _routine;

  Future<DashboardSection<T>> _section<T>(Future<T?> Function() request) async {
    try {
      return DashboardSection(value: await request());
    } catch (_) {
      return DashboardSection(unavailable: true);
    }
  }

  @override
  Future<DashboardData> load() async {
    // Failures are isolated: a restricted routine never hides history or scan.
    final profile = _section(() => (_account ??= AccountApi()).getProfile());
    final history = _section(
      () => (_skin ??= SkinCareApi()).getHistory(limit: 1),
    );
    final today = _section(() => (_routine ??= RoutineApi()).getToday());
    return DashboardData(
      profile: await profile,
      history: await history,
      today: await today,
    );
  }

  void close() {
    _account?.close();
    _skin?.close();
    _routine?.close();
  }
}
