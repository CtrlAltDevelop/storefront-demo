import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:storefront_demo/data/store_api.dart';

void main() {
  test(
    'A sliding login removes refresh credentials left by another mode',
    () async {
      SharedPreferences.setMockInitialValues({
        'edit_access_token': 'previous',
        'edit_refresh_token': 'stale-refresh',
      });
      final api = StoreApi();
      await api.acceptCredentials({'access_token': 'sliding-access'});
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('edit_access_token'), 'sliding-access');
      expect(preferences.containsKey('edit_refresh_token'), isFalse);
    },
  );
  test(
    'Sliding refresh presents its bearer token without a null refresh body',
    () async {
      SharedPreferences.setMockInitialValues({});
      http.Request? sent;
      final api = StoreApi(
        client: MockClient((request) async {
          sent = request;
          return http.Response(
            jsonEncode({
              'data': {'access_token': 'renewed-sliding'},
            }),
            200,
          );
        }),
      );
      await api.acceptCredentials({'access_token': 'sliding-access'});
      await api.renewSession();
      expect(sent!.headers['Authorization'], 'Bearer sliding-access');
      expect(jsonDecode(sent!.body), <String, dynamic>{});
      expect(api.token, 'renewed-sliding');
    },
  );
}
