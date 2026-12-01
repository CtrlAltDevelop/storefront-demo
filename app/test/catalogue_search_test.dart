import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:storefront_demo/data/store_api.dart';
import 'package:storefront_demo/screens/catalogue_search.dart';

void main() {
  testWidgets(
    'Category filters send repeated attributes and convert display prices',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      http.Request? filtered;
      final api = StoreApi(
        client: MockClient((r) async {
          dynamic data = [];
          if (r.url.path.endsWith('/categories')) {
            data = [
              {'name': 'Fashion', 'slug': 'fashion', 'children': []},
            ];
          }
          if (r.url.path.endsWith('/categories/fashion')) {
            data = {
              'attributes': [
                {
                  'code': 'size',
                  'name': 'Size',
                  'type': 'choice',
                  'choices': ['M', 'L'],
                  'is_filterable': true,
                },
                {
                  'code': 'warranty',
                  'name': 'Warranty',
                  'type': 'number',
                  'unit': 'months',
                  'choices': [],
                  'is_filterable': true,
                },
              ],
            };
          }
          if (r.url.path.endsWith('/products')) {
            filtered = r;
            data = {'items': [], 'total': 0};
          }
          return http.Response(jsonEncode({'data': data}), 200);
        }),
      );
      await tester.pumpWidget(MaterialApp(home: CatalogueSearch(api: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fashion').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.labelText == 'Minimum price in whole toman',
        ),
        '100',
      );
      await tester.ensureVisible(
        find.byType(DropdownButtonFormField<String>).last,
      );
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('M').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField && w.decoration?.labelText == 'Warranty (months)',
        ),
        '12',
      );
      await tester.ensureVisible(find.text('Apply filters'));
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
      expect(filtered!.url.queryParameters['min_price'], '1000');
      expect(filtered!.url.queryParameters['category'], 'fashion');
      expect(
        filtered!.url.queryParametersAll['attribute'],
        containsAll(['size:M', 'warranty:12']),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
