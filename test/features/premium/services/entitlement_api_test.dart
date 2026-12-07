import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glown_scan_mobile/core/network/api_client.dart';
import 'package:glown_scan_mobile/features/premium/services/entitlement_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'reads the authenticated entitlement plan from the common envelope',
    () async {
      final api = EntitlementApi(
        apiClient: ApiClient(
          baseUri: Uri.parse('https://api.test'),
          accessTokenProvider: () async => 'test-token',
          httpClient: MockClient((request) async {
            expect(request.method, 'GET');
            expect(request.url.path, '/account/entitlements');
            expect(request.headers['authorization'], 'Bearer test-token');
            return http.Response(
              jsonEncode({
                'status': 200,
                'message': 'Success',
                'data': {'plan': 'PREMIUM', 'features': {}},
              }),
              200,
            );
          }),
        ),
      );
      addTearDown(api.close);
      expect((await api.getEntitlements()).label, 'Premium');
    },
  );

  test('does not guess Free or Premium from a malformed response', () {
    for (final data in [
      null,
      <String, Object?>{},
      {'plan': 'UNKNOWN'},
      {'plan': true},
    ]) {
      expect(
        () => AccountEntitlements.fromJson(data),
        throwsA(isA<ApiException>()),
      );
    }
  });
}
