import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

class AccountEntitlements {
  const AccountEntitlements({required this.plan});
  final String plan;

  String get label => switch (plan) {
    'PREMIUM' => 'Premium',
    'ADMIN' => 'Admin',
    _ => 'Free',
  };

  factory AccountEntitlements.fromJson(Object? value) {
    if (value is! Map<String, dynamic> ||
        !const ['FREE', 'PREMIUM', 'ADMIN'].contains(value['plan'])) {
      throw const ApiException(
        'Your plan details could not be read. Please try again.',
        kind: ApiErrorKind.invalidResponse,
      );
    }
    return AccountEntitlements(plan: value['plan'] as String);
  }
}

abstract interface class EntitlementApiContract {
  Future<AccountEntitlements> getEntitlements();
}

class EntitlementApi implements EntitlementApiContract {
  EntitlementApi({ApiClient? apiClient}) : _client = apiClient ?? ApiClient();
  final ApiClient _client;

  @override
  Future<AccountEntitlements> getEntitlements() async =>
      AccountEntitlements.fromJson(
        (await _client.get(
          ApiEndpoints.accountEntitlements,
          requiresAuth: true,
        )).data,
      );

  void close() => _client.close();
}
