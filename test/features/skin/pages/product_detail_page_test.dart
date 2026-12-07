import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glown_scan_mobile/core/network/api_client.dart';
import 'package:glown_scan_mobile/features/skin/pages/product_detail_page.dart';
import 'package:glown_scan_mobile/features/skin/services/product_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'an API failure shows retry instead of an endless product spinner',
    (tester) async {
      var calls = 0;
      final api = ProductApi(
        apiClient: ApiClient(
          baseUri: Uri.parse('https://api.test'),
          httpClient: MockClient((request) async {
            calls++;
            expect(request.url.path, '/products/product-1');
            if (calls == 1) return http.Response('Unavailable', 503);
            return http.Response(
              jsonEncode({
                'status': 200,
                'message': 'Success',
                'data': {
                  'id': 'product-1',
                  'name': 'Gentle cleanser',
                  'ingredients': ['Niacinamide'],
                },
              }),
              200,
            );
          }),
        ),
      );
      addTearDown(api.close);
      await tester.pumpWidget(
        MaterialApp(
          home: ProductDetailPage(productId: 'product-1', api: api),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Product details could not load'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Gentle cleanser'), findsOneWidget);
      expect(calls, 2);
    },
  );
}
