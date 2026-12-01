import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:storefront_demo/data/store_api.dart';
import 'package:storefront_demo/screens/feature_pages.dart';
import 'package:storefront_demo/screens/operator_pages.dart';
import 'package:storefront_demo/screens/live_updates.dart';

StoreApi client(dynamic Function(http.Request) handle) => StoreApi(
  client: MockClient(
    (r) async => http.Response(jsonEncode({'data': handle(r)}), 200),
  ),
);
Future<void> mount(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1100, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Authenticator enrollment carries the setup code to the explicit confirm endpoint',
    (tester) async {
      final requests = <http.Request>[];
      final api = client((r) {
        requests.add(r);
        return r.url.path.endsWith('/enroll')
            ? {'secret': 'SETUP-KEY', 'otpauth_uri': 'otpauth://totp/Test'}
            : {'detail': 'Enabled'};
      });
      await mount(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => FactorSetup(api: api, method: 'totp'),
            ),
            child: const Text('Open setup'),
          ),
        ),
      );
      await tester.tap(find.text('Open setup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start setup'));
      await tester.pumpAndSettle();
      expect(find.text('SETUP-KEY'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.tap(find.text('Confirm & enable'));
      await tester.pumpAndSettle();
      expect(requests.last.url.path, '/api/v1/auth/2fa/totp/confirm');
      expect(jsonDecode(requests.last.body), {'code': '123456'});
      expect(find.text('SETUP-KEY'), findsNothing);
    },
  );
  testWidgets(
    'Email second-factor confirmation preserves its challenge ticket',
    (tester) async {
      final requests = <http.Request>[];
      final api = client((r) {
        requests.add(r);
        return r.url.path.endsWith('/enroll') ? {'ticket': 'email-ticket'} : {};
      });
      await mount(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => FactorSetup(api: api, method: 'email'),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start setup'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '654321');
      await tester.tap(find.text('Confirm & enable'));
      await tester.pumpAndSettle();
      expect(jsonDecode(requests.last.body), {
        'ticket': 'email-ticket',
        'code': '654321',
      });
    },
  );
  testWidgets(
    'Notification tray sends the package unread filter and supports restore',
    (tester) async {
      final requests = <http.Request>[];
      final api = client((r) {
        requests.add(r);
        return {
          'notifications': [
            {
              'id': 'notice',
              'subject': 'Order ready',
              'body': 'Packed',
              'read': false,
              'dismissed': true,
            },
          ],
          'total': 1,
        };
      });
      await mount(tester, NotificationCenter(api: api));
      await tester.tap(find.text('Unread').first);
      await tester.pumpAndSettle();
      expect(requests.last.url.queryParameters['unread'], 'true');
      await tester.tap(find.text('Dismissed').first);
      await tester.pumpAndSettle();
      expect(requests.last.url.queryParameters['include_dismissed'], 'true');
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();
      expect(
        requests.any(
          (r) => r.method == 'POST' && r.url.path.endsWith('/notice/restore'),
        ),
        isTrue,
      );
    },
  );
  testWidgets(
    'Flag editor accepts zero rollout instead of converting it to all users',
    (tester) async {
      http.Request? saved;
      final api = client((r) {
        saved = r;
        return {};
      });
      await mount(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => FlagEditor(api: api),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'seasonal-launch');
      await tester.enterText(find.byType(TextField).at(2), '0');
      await tester.tap(find.text('Save rules'));
      await tester.pumpAndSettle();
      expect(saved!.method, 'PUT');
      expect(jsonDecode(saved!.body)['rollout_percentage'], 0);
    },
  );
  testWidgets('Rollout changes real feature availability in the preview', (
    tester,
  ) async {
    var enabled = false;
    final api = client(
      (_) => [
        {'key': 'seasonal-launch', 'enabled': enabled},
      ],
    );
    await mount(tester, FlagExperience(api: api));
    expect(find.text('Explore the seasonal edit'), findsNothing);
    enabled = true;
    await tester.tap(find.text('Refresh my experience'));
    await tester.pumpAndSettle();
    expect(find.text('Explore the seasonal edit'), findsOneWidget);
  });
  testWidgets(
    'Operator gate prevents customers from starting financial requests',
    (tester) async {
      final requests = <String>[];
      final api = client((r) {
        requests.add(r.url.path);
        return {'is_staff': false};
      });
      await mount(tester, FinanceDesk(api: api));
      expect(find.text('Operator access'), findsOneWidget);
      expect(requests, ['/api/v1/users/me']);
    },
  );
  testWidgets(
    'Financial decisions carry operator reason to the dedicated adapter',
    (tester) async {
      http.Request? decision;
      final api = client((r) {
        if (r.url.path.endsWith('/users/me')) return {'is_staff': true};
        if (r.method == 'POST') {
          decision = r;
          return {};
        }
        return {
          'entries': [],
          'wallets': [],
          'queue': [
            {
              'id': 'pending-entry',
              'description': 'Bank top-up',
              'amount': '10',
              'wallet_currency': 'USD',
              'status': 'pending',
              'approval': 'requested',
            },
          ],
        };
      });
      await mount(tester, FinanceDesk(api: api));
      await tester.tap(find.text('Bank top-up'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply request'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.enterText(find.byType(TextField), 'Bank statement checked');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        decision!.url.path,
        '/api/v1/demo/operator/movements/pending-entry/decision',
      );
      expect(jsonDecode(decision!.body), {
        'action': 'approve',
        'reason': 'Bank statement checked',
      });
    },
  );
  testWidgets(
    'Currency calculator renders converted amount and published spread',
    (tester) async {
      final api = client(
        (r) => r.url.path.endsWith('/rates')
            ? [
                {'base': 'USD', 'quote': 'IRR', 'rate': '600000'},
              ]
            : {
                'converted': '1200000',
                'effective_rate': '600000',
                'margin_percent': '0',
                'base': 'USD',
                'quote': 'IRR',
              },
      );
      await mount(tester, ExchangeCalculator(api: api));
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('USD → IRR · rate 600000').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calculate conversion'));
      await tester.pumpAndSettle();
      expect(find.text('1200000'), findsOneWidget);
    },
  );
  testWidgets(
    'Dedicated flag overrides clear to null when rules are restored',
    (tester) async {
      http.Request? changed;
      var pinned = true;
      final api = client((r) {
        final flag = {
          'key': 'seasonal-launch',
          'description': 'Seasonal edit',
          'is_enabled': false,
          'rollout_percentage': null,
          'overrides': pinned
              ? [
                  {'user_id': 'member', 'is_enabled': false},
                ]
              : [],
        };
        if (r.method == 'PUT') {
          changed = r;
          pinned = false;
          return flag;
        }
        if (r.url.path.endsWith('/directory')) {
          return {
            'accounts': [
              {'id': 'member', 'username': 'member@example.test'},
            ],
          };
        }
        if (r.url.path.endsWith('/me')) return [];
        return [flag];
      });
      await mount(tester, FlagManager(api: api));
      await tester.tap(find.byType(DropdownButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use rules').last);
      await tester.pumpAndSettle();
      expect(
        changed!.url.path,
        '/api/v1/flags/seasonal-launch/overrides/member',
      );
      expect(jsonDecode(changed!.body), {'enabled': null});
    },
  );
  testWidgets(
    'Hosted top-up reviews fees and reuses the request reference on retry',
    (tester) async {
      final submitted = <Map<String, dynamic>>[];
      final api = client((r) {
        if (r.url.path.endsWith('/gateways')) {
          return [
            {'code': 'qa-gateway', 'label': 'QA provider'},
          ];
        }
        if (r.url.path.endsWith('/methods')) {
          return [
            {
              'code': 'qa-gateway',
              'currencies': [
                {'currency': 'IRR'},
              ],
            },
          ];
        }
        if (r.url.path.endsWith('/quotes')) {
          return {
            'gross': '200000',
            'fee_total': '1000',
            'wallet_amount': '199000',
            'wallet_currency': 'IRR',
            'currency': 'IRR',
            'charges': [],
          };
        }
        submitted.add(Map<String, dynamic>.from(jsonDecode(r.body) as Map));
        return {
          'entry': {
            'id': 'payment-id',
            'status': 'pending',
            'reference': 'qa-ref',
          },
          'redirect': null,
        };
      });
      await mount(tester, GatewayDeposits(api: api));
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('QA provider').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '200000');
      await tester.tap(find.text('Review provider fees'));
      await tester.pumpAndSettle();
      expect(find.text('Requested: 200000 IRR'), findsOneWidget);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Create hosted top-up'));
        await tester.pumpAndSettle();
      }
      expect(submitted.length, 2);
      expect(submitted[0]['reference'], submitted[1]['reference']);
      expect(find.text('Top-up Pending'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '300000');
      await tester.tap(find.text('Review provider fees'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create hosted top-up'));
      await tester.pumpAndSettle();
      expect(submitted.last['reference'], isNot(submitted.first['reference']));
    },
  );
  testWidgets(
    'Gateway return reads server status rather than declaring payment success',
    (tester) async {
      final api = client(
        (r) => {'status': 'pending', 'reference': 'server-ref'},
      );
      await mount(tester, GatewayReturnStatus(api: api, entry: 'entry-id'));
      expect(find.text('Your top-up is awaiting confirmation'), findsOneWidget);
      expect(find.text('Your top-up is confirmed'), findsNothing);
    },
  );
  testWidgets(
    'Publishing studio changes a selected page through its domain action',
    (tester) async {
      var live = false;
      http.Request? publication;
      final api = client((r) {
        if (r.url.path.endsWith('/users/me')) return {'is_staff': true};
        if (r.method == 'POST') {
          publication = r;
          live = true;
          return {'is_live': true};
        }
        return {
          'total': 1,
          'items': [
            {
              'id': 'page-id',
              'name': 'QA story',
              'slug': 'qa-story',
              'status': live ? 'published' : 'draft',
              'is_live': live,
              'preview': 'preview',
            },
          ],
        };
      });
      await mount(tester, EditorialStudio(api: api, area: 'content'));
      await tester.tap(find.text('Publish now'));
      await tester.pumpAndSettle();
      expect(
        publication!.url.path,
        '/api/v1/demo/operator/pages/page-id/publication',
      );
      expect(jsonDecode(publication!.body), {'publish': true});
      expect(find.text('Published and visible'), findsOneWidget);
    },
  );
  testWidgets('Profile editor sends all supported personal preferences', (
    tester,
  ) async {
    http.Request? patch;
    final api = client((r) {
      patch = r;
      return {};
    });
    await mount(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => ProfileEditor(
              api: api,
              profile: const {
                'display_name': 'QA shopper',
                'locale': 'en-us',
                'timezone': 'UTC',
                'marketing_opt_in': false,
              },
            ),
          ),
          child: const Text('Edit'),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send me news and collection updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(patch!.url.path, '/api/v1/users/me/profile');
    final body = jsonDecode(patch!.body) as Map;
    expect(
      body.keys,
      containsAll([
        'display_name',
        'avatar_url',
        'bio',
        'locale',
        'timezone',
        'date_of_birth',
        'marketing_opt_in',
      ]),
    );
    expect(body['marketing_opt_in'], true);
    expect(body['date_of_birth'], '');
  });
}
