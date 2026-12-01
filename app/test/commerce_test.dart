import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:storefront_demo/data/store_api.dart';
import 'package:storefront_demo/screens/commerce.dart';

http.Response ok(Object? data) => http.Response(
  jsonEncode({'data': data, 'isSuccess': true}),
  200,
  headers: {'content-type': 'application/json'},
);
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Modal submission errors stay inside the dialog', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => EntryDialog(
                  title: 'Deposit',
                  fields: const {'amount': '0'},
                  submitLabel: 'Submit request',
                  submit: (_) async =>
                      throw const FormatException('Enter a positive amount.'),
                ),
              ),
              child: const Text('Open deposit'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open deposit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit request'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Enter a positive amount.'),
      ),
      findsOneWidget,
    );
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Submit request'), findsOneWidget);
  });

  testWidgets('Variant is required and the chosen option reaches the bag API', (
    tester,
  ) async {
    Map<String, dynamic>? added;
    final api = StoreApi(
      client: MockClient((r) async {
        if (r.method == 'POST') {
          added = jsonDecode(r.body);
          return ok({'items': []});
        }
        if (r.url.path.endsWith('/reviews') ||
            r.url.path.endsWith('/related')) {
          return ok({'items': []});
        }
        return ok({
          'name': 'Everyday Tee',
          'brand': 'Forma',
          'price': {'amount': '100000'},
          'description': 'Cotton tee',
          'in_stock': true,
          'variants': [
            {
              'id': 'size-m',
              'label': 'Medium',
              'sku': 'TEE-M',
              'price': {'amount': '100000'},
              'in_stock': true,
              'sellers': [],
            },
          ],
          'offers': [],
          'images': [],
          'attributes': [],
        });
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ProductScreen(
          api: api,
          slug: 'tee',
          ensureLogin: () async => true,
          onCartChanged: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add to bag'));
    await tester.tap(find.text('Add to bag'));
    await tester.pumpAndSettle();
    expect(added, isNull);
    expect(find.text('Choose an option first.'), findsOneWidget);
    await tester.ensureVisible(find.text('Medium'));
    await tester.tap(find.text('Medium'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add to bag'));
    await tester.tap(find.text('Add to bag'));
    await tester.pumpAndSettle();
    expect(added, {'product': 'tee', 'quantity': 1, 'variant': 'size-m'});
  });

  testWidgets('Bag quantity uses PATCH and removal uses DELETE', (
    tester,
  ) async {
    var quantity = 1;
    var removed = false;
    final calls = <String>[];
    final api = StoreApi(
      client: MockClient((r) async {
        calls.add('${r.method} ${r.url.path}');
        if (r.method == 'PATCH') quantity = jsonDecode(r.body)['quantity'];
        if (r.method == 'DELETE') removed = true;
        return ok({
          'items': removed
              ? []
              : [
                  {
                    'id': 'line-1',
                    'name': 'Tote',
                    'product': 'tote',
                    'quantity': quantity,
                    'unit_price': {'amount': '100000'},
                    'line_total': '${quantity * 100000}',
                    'image': '',
                  },
                ],
          'unit_count': removed ? 0 : quantity,
          'subtotal': '100000',
          'total': '100000',
        });
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShoppingBag(
            api: api,
            onChanged: () {},
            onCheckout: () {},
            onShop: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Increase quantity'));
    await tester.pumpAndSettle();
    expect(quantity, 2);
    expect(calls, contains('PATCH /api/v1/shop/cart/items/line-1'));
    await tester.ensureVisible(find.text('Remove'));
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(calls, contains('DELETE /api/v1/shop/cart/items/line-1'));
    expect(find.text('Your next favourite is waiting.'), findsOneWidget);
  });

  test('Error envelopes expose useful refusal reasons', () async {
    final api = StoreApi(
      client: MockClient(
        (r) async => http.Response(
          jsonEncode({
            'errors': ['Insufficient balance.'],
            'data': null,
          }),
          400,
        ),
      ),
    );
    await expectLater(
      api.cart(),
      throwsA(
        isA<StoreApiException>().having(
          (e) => e.message,
          'message',
          'Insufficient balance.',
        ),
      ),
    );
  });

  test('Login persists the token and sign out clears it', () async {
    final api = StoreApi(
      client: MockClient(
        (r) async => ok({
          'credentials': {'access_token': 'demo-token'},
        }),
      ),
    );
    await api.login('shopper@example.test', 'demo-pass-123');
    final restored = StoreApi();
    await restored.restoreSession();
    expect(restored.token, 'demo-token');
    await api.signOut();
    await restored.restoreSession();
    expect(restored.token, isNull);
  });
  test('Concurrent expired requests share a single rotating refresh', () async {
    SharedPreferences.setMockInitialValues({
      'edit_access_token': 'expired',
      'edit_refresh_token': 'refresh-one',
    });
    final refreshStarted = Completer<void>();
    final releaseRefresh = Completer<void>();
    var refreshCount = 0;
    final api = StoreApi(
      client: MockClient((r) async {
        if (r.url.path.endsWith('/auth/token/refresh')) {
          refreshCount++;
          refreshStarted.complete();
          await releaseRefresh.future;
          return ok({
            'access_token': 'new-access',
            'refresh_token': 'refresh-two',
          });
        }
        if (r.headers['Authorization'] == 'Bearer expired') {
          return http.Response(
            jsonEncode({
              'errors': ['Expired'],
            }),
            401,
          );
        }
        return ok({'available': '100000'});
      }),
    );
    await api.restoreSession();
    final first = api.request('GET', 'wallet/balance');
    final second = api.request('GET', 'users/me');
    await refreshStarted.future;
    releaseRefresh.complete();
    await Future.wait([first, second]);
    expect(refreshCount, 1);
    expect(api.token, 'new-access');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('edit_refresh_token'), 'refresh-two');
  });
}
