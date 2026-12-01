import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:storefront_demo/data/store_api.dart';
import 'package:storefront_demo/screens/package_workspace.dart';

void main() {
  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'Workspace switches from Community to dedicated Rewards at width $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var contractRequests = 0;
        final api = StoreApi(
          client: MockClient((request) async {
            if (request.url.path.endsWith('/openapi.json')) {
              contractRequests++;
              return http.Response(
                jsonEncode({
                  'paths': {
                    '/api/v1/club/clubs': {
                      'get': {
                        'summary': 'List clubs',
                        'tags': ['Rewards'],
                      },
                    },
                    '/api/v1/support': {
                      'get': {
                        'summary': 'List threads',
                        'tags': ['Community'],
                      },
                    },
                  },
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({
                'data': request.url.path.endsWith('/users/me')
                    ? {'id': 'shopper'}
                    : request.url.path.endsWith('/demo/directory')
                    ? {'accounts': []}
                    : [],
              }),
              200,
            );
          }),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PackageWorkspace(api: api, onSessionChanged: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          MediaQuery.sizeOf(tester.element(find.byType(PackageWorkspace)))
              .width,
          width,
        );
        for (final section in ['Community', 'Rewards']) {
          if (width < 1000) {
            final navigation = find
                .byType(DropdownButtonFormField<String>)
                .first;
            await tester.ensureVisible(navigation);
            await tester.tap(navigation);
            await tester.pumpAndSettle();
            await tester.tap(find.text(section).last);
          } else {
            await tester.tap(find.text(section));
          }
          await tester.pumpAndSettle();
        }
        expect(find.text('No operations published'), findsNothing);
        expect(find.text('Discover your club'), findsOneWidget);
        expect(contractRequests, 0);
        expect(find.byType(OperationForm), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  test('Wrapped enum defaults retain their choices', () {
    final resolved = resolveSchema(
      {
        'components': {
          'schemas': {
            'Kind': {
              'type': 'string',
              'enum': ['ticket', 'chat'],
            },
          },
        },
      },
      {
        'allOf': [
          {r'$ref': '#/components/schemas/Kind'},
        ],
        'default': 'ticket',
      },
    );
    expect(resolved['enum'], ['ticket', 'chat']);
    expect(resolved['default'], 'ticket');
  });
  testWidgets('An override can be explicitly cleared with null', (
    tester,
  ) async {
    http.Request? submitted;
    final api = StoreApi(
      client: MockClient((request) async {
        submitted = request;
        return http.Response('{"data":null}', 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OperationForm(
            api: api,
            schema: const {},
            operation: const {
              'path': '/api/v1/flags/example/overrides/user',
              'method': 'PUT',
              'summary': 'Save override',
              'requestBody': {
                'content': {
                  'application/json': {
                    'schema': {
                      'required': ['enabled'],
                      'properties': {
                        'enabled': {
                          'anyOf': [
                            {'type': 'boolean'},
                            {'type': 'null'},
                          ],
                        },
                      },
                    },
                  },
                },
              },
            },
            remembered: {},
            onSessionChanged: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Send null for Enabled'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save override').last);
    await tester.pumpAndSettle();
    expect(jsonDecode(submitted!.body), {'enabled': null});
  });
  test(
    'Schema references retain nullable enums and body field definitions',
    () {
      final schema = <String, dynamic>{
        'components': {
          'schemas': {
            'Mode': {
              'type': 'string',
              'enum': ['daily', 'weekly'],
            },
          },
        },
      };
      expect(
        resolveSchema(schema, {
          'anyOf': [
            {'\$ref': '#/components/schemas/Mode'},
            {'type': 'null'},
          ],
        })['enum'],
        ['daily', 'weekly'],
      );
    },
  );
  testWidgets('An operator action submits typed fields to its actual path', (
    tester,
  ) async {
    http.Request? submitted;
    final api = StoreApi(
      client: MockClient((r) async {
        submitted = r;
        return http.Response(
          jsonEncode({
            'data': {'key': 'new-checkout', 'is_enabled': true},
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: OperationForm(
              api: api,
              schema: const {},
              operation: const {
                'path': '/api/v1/flags/{key}',
                'method': 'PUT',
                'summary': 'Save flag',
                'parameters': [
                  {
                    'name': 'key',
                    'in': 'path',
                    'required': true,
                    'schema': {'type': 'string'},
                  },
                ],
                'requestBody': {
                  'content': {
                    'application/json': {
                      'schema': {
                        'type': 'object',
                        'required': ['is_enabled'],
                        'properties': {
                          'is_enabled': {'type': 'boolean', 'default': true},
                          'rollout_percentage': {'type': 'integer'},
                        },
                      },
                    },
                  },
                },
              },
              remembered: {'key': 'new-checkout'},
              onSessionChanged: () {},
            ),
          ),
        ),
      ),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Rollout percentage (optional)'),
      '50',
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save flag'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save flag'));
    await tester.pumpAndSettle();
    expect(submitted?.method, 'PUT');
    expect(submitted?.url.path, '/api/v1/flags/new-checkout');
    expect(jsonDecode(submitted!.body), {
      'is_enabled': true,
      'rollout_percentage': 50,
    });
    expect(find.text('Result'), findsOneWidget);
  });
  testWidgets('Repeating a transfer preserves its idempotency reference', (
    tester,
  ) async {
    final references = <String>[];
    final api = StoreApi(
      client: MockClient((request) async {
        dynamic data;
        if (request.url.path.endsWith('/wallet/methods')) {
          data = [];
        } else if (request.url.path.endsWith('/demo/directory')) {
          data = {
            'accounts': [
              {'id': 'me', 'username': 'shopper@example.test'},
              {'id': 'other', 'username': 'member@example.test'},
            ],
          };
        } else if (request.url.path.endsWith('/users/me')) {
          data = {'id': 'me'};
        } else {
          references.add(jsonDecode(request.body)['reference'] as String);
          data = {'id': 'transfer-1', 'status': 'done', 'amount': '100000'};
        }
        return http.Response(jsonEncode({'data': data}), 200);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: MoneyMovement(api: api)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('member@example.test').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount in wallet currency (IRR is rial)'),
      '100000',
    );
    await tester.ensureVisible(find.text('Confirm transfer'));
    await tester.tap(find.text('Confirm transfer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm transfer'));
    await tester.pumpAndSettle();
    expect(references.length, 2);
    expect(references[1], references[0]);
  });
}
