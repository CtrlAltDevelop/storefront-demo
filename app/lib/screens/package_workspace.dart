import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../data/store_api.dart';
import '../design/store_design.dart';
import '../platform/browser_bridge.dart';
import 'commerce.dart';
import 'feature_pages.dart';
import 'operator_pages.dart';
import 'live_updates.dart';

/// Explicit customer and operator journeys backed by the package services.
/// Catalogue/content editing uses the package's model-aware editorial screens;
/// no generated OpenAPI request form is used as a feature's user interface.
class PackageWorkspace extends StatefulWidget {
  const PackageWorkspace({
    super.key,
    required this.api,
    required this.onSessionChanged,
  });
  final StoreApi api;
  final VoidCallback onSessionChanged;
  @override
  State<PackageWorkspace> createState() => _PackageWorkspaceState();
}

class _PackageWorkspaceState extends State<PackageWorkspace> {
  late final void Function() stopSocial;
  @override
  void initState() {
    super.initState();
    stopSocial = listenForSocial(Uri.parse(StoreApi.baseUrl).origin, (
      message,
    ) async {
      try {
        final event = record(jsonDecode(message));
        if (event['type'] != 'storefront-social-result' || !mounted) return;
        final envelope = record(event['result']);
        if (envelope['isSuccess'] == false) {
          notify(context, envelope['errors'] ?? 'Provider sign-in failed');
          return;
        }
        if (!await finishLogin(context, widget.api, record(envelope['data']))) {
          return;
        }
        widget.onSessionChanged();
        if (mounted) notify(context, 'Social sign-in completed.');
      } catch (e) {
        if (mounted) notify(context, e);
      }
    });
  }

  @override
  void dispose() {
    stopSocial();
    super.dispose();
  }

  String group = 'Content';
  static const groups = [
    'Content',
    'Files',
    'Security',
    'Social accounts',
    'Wallet tools',
    'Community',
    'Rewards',
    'Notifications',
    'Webhooks',
    'Feature flags',
    'Audit',
    'Discover',
    'Shop management',
    'Catalogue studio',
    'Review moderation',
    'Finance desk',
    'Support desk',
    'System',
    'Live connections',
    'GraphQL',
  ];
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 1000) return _content(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 32, 0, 32),
          child: EditNavigation(
            title: 'Store workspace',
            items: {for (final g in groups) g: g},
            selected: group,
            onSelected: (value) => setState(() => group = value),
          ),
        ),
        Expanded(child: _content(context)),
      ],
    );
  }

  Widget _content(BuildContext context) => SingleChildScrollView(
    key: ValueKey('workspace-$group/${widget.api.token.hashCode}'),
    padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 20 : 32),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1160),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (MediaQuery.sizeOf(context).width < 1000)
              EditNavigation(
                title: 'Store workspace',
                items: {for (final g in groups) g: g},
                selected: group,
                onSelected: (value) => setState(() => group = value),
              ),
            PageIntro(
              eyebrow: 'Store workspace',
              title: group,
              description: 'Your store, connected. Manage content, community and integrations in one place.',
              icon: EditNavigation.iconFor(group),
            ),
            panel(
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                leading: const Icon(Icons.people_outline),
                title: const Text(
                  'Local demo accounts',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Switch perspectives or sign in to your account.',
                  style: TextStyle(fontSize: 12),
                ),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final name in ['shopper', 'agent', 'member'])
                        ActionButton(
                          label: name == 'agent'
                              ? 'Use operator account'
                              : 'Use $name account',
                          action: () async {
                            await widget.api.signOut();
                            await widget.api.login(
                              '$name@example.test',
                              'demo-pass-123',
                            );
                            widget.onSessionChanged();
                            if (context.mounted) {
                              notify(context, 'Signed in as $name');
                            }
                          },
                        ),
                      TextButton(
                        onPressed: () async {
                          await showDialog<bool>(
                            context: context,
                            builder: (_) => AuthDialog(api: widget.api),
                          );
                          widget.onSessionChanged();
                        },
                        child: const Text('Sign in another way'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (group == 'Community')
              CommunityPanel(
                key: ValueKey(widget.api.token.hashCode),
                api: widget.api,
              ),
            if (group == 'Webhooks')
              WebhookPanel(
                key: ValueKey(widget.api.token.hashCode),
                api: widget.api,
              ),
            if (group == 'Discover') CatalogueExplorer(api: widget.api),
            if (group == 'Shop management') OrderDesk(api: widget.api),
            if (group == 'Finance desk') FinanceDesk(api: widget.api),
            if (group == 'Support desk') SupportDesk(api: widget.api),
            if (group == 'Content')
              EditorialStudio(api: widget.api, area: 'content'),
            if (group == 'Catalogue studio')
              EditorialStudio(api: widget.api, area: 'catalogue'),
            if (group == 'Review moderation')
              EditorialStudio(api: widget.api, area: 'reviews'),
            if (group == 'Wallet tools')
              MoneyMovement(
                key: ValueKey(widget.api.token.hashCode),
                api: widget.api,
              ),
            if (group == 'Wallet tools') GatewayDeposits(api: widget.api),
            if (group == 'Wallet tools') WalletHistory(api: widget.api),
            if (group == 'Content') ContentBrowser(api: widget.api),
            if (group == 'Files')
              FileLibrary(
                key: ValueKey(widget.api.token.hashCode),
                api: widget.api,
              ),
            if (group == 'Live connections') LiveConnections(api: widget.api),
            if (group == 'Social accounts') SocialConnections(api: widget.api),
            if (group == 'Security')
              SecurityCenter(
                api: widget.api,
                onSessionChanged: widget.onSessionChanged,
              ),
            if (group == 'Rewards') RewardsExplorer(api: widget.api),
            if (group == 'Rewards')
              OperatorGate(api: widget.api, child: const ClubStudio()),
            if (group == 'Notifications') NotificationCenter(api: widget.api),
            if (group == 'Audit')
              OperatorGate(
                api: widget.api,
                child: AuditTimeline(api: widget.api),
              ),
            if (group == 'System') SystemStatus(api: widget.api),
            if (group == 'Feature flags') FlagExperience(api: widget.api),
            if (group == 'Feature flags')
              OperatorGate(
                api: widget.api,
                child: FlagManager(api: widget.api),
              ),
            if (group == 'GraphQL') GraphPanel(api: widget.api),
            const SizedBox(height: 24),
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading('Store operations'),
                  const Text(
                    'Catalogue editing, publishing, moderation, payment approval, XP grants and provider credentials use the package’s permission-checked operator console.',
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final entry in {
                        '': 'Operator dashboard',
                        'shop/product/': 'Products & variants',
                        'cms/page/': 'Pages & publishing',
                        'support/ticket/chat/': 'Live support desk',
                        'wallet/walletentry/': 'Approve wallet requests',
                        'club/membership/': 'Membership & XP',
                      }.entries)
                        OutlinedButton(
                          onPressed: () => launchUrl(
                            Uri.parse('${StoreApi.baseUrl}/admin/${entry.key}'),
                            webOnlyWindowName: '_blank',
                          ),
                          child: Text(entry.value),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class OperationList extends StatefulWidget {
  const OperationList({
    super.key,
    required this.api,
    required this.schema,
    required this.operations,
    required this.remembered,
    required this.onSessionChanged,
  });
  final StoreApi api;
  final Map<String, dynamic> schema;
  final List<Map<String, dynamic>> operations;
  final Map<String, String> remembered;
  final VoidCallback onSessionChanged;
  @override
  State<OperationList> createState() => _OperationListState();
}

class _OperationListState extends State<OperationList> {
  int selected = 0;
  @override
  Widget build(BuildContext context) {
    if (widget.operations.isEmpty) {
      return empty(
        'No operations published',
        'Enable the corresponding feature in the backend configuration.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Available actions',
          '${widget.operations.length} live ${widget.operations.length == 1 ? 'operation' : 'operations'}',
        ),
        DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: selected,
          decoration: const InputDecoration(
            labelText: 'What would you like to do?',
            border: OutlineInputBorder(),
          ),
          items: List.generate(widget.operations.length, (i) {
            final o = widget.operations[i];
            return DropdownMenuItem(
              value: i,
              child: Text(
                '${(o['tags'] as List?)?.firstOrNull ?? ''} · ${o['summary'] ?? o['path']} · ${o['method']}',
                overflow: TextOverflow.ellipsis,
              ),
            );
          }),
          onChanged: (i) {
            if (i != null) setState(() => selected = i);
          },
        ),
        const SizedBox(height: 20),
        OperationForm(
          key: ValueKey(selected),
          api: widget.api,
          schema: widget.schema,
          operation: widget.operations[selected],
          remembered: widget.remembered,
          onSessionChanged: widget.onSessionChanged,
        ),
      ],
    );
  }
}

Map<String, dynamic> resolveSchema(Map<String, dynamic> schema, dynamic value) {
  var result = record(value);
  if (result[r'$ref'] != null) {
    result = record(
      record(record(schema['components'])['schemas'])['${result[r'$ref']}'
          .split('/')
          .last],
    );
  }
  if (result['anyOf'] is List) {
    final nullable = (result['anyOf'] as List).any(
      (m) => m is Map && m['type'] == 'null',
    );
    result = {
      ...result,
      ...resolveSchema(
        schema,
        (result['anyOf'] as List).whereType<Map>().firstWhere(
          (m) => m['type'] != 'null',
          orElse: () => {},
        ),
      ),
      'nullable': nullable,
    };
  }
  // Ninja wraps enums with defaults in allOf rather than a bare reference.
  // Preserve the outer default while resolving the actual field type.
  if (result['allOf'] is List) {
    for (final part in result['allOf'] as List) {
      result = {...resolveSchema(schema, part), ...result};
    }
  }
  return result;
}

String fieldLabel(String key) => key
    .replaceAll('_', ' ')
    .replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase());

class OperationForm extends StatefulWidget {
  const OperationForm({
    super.key,
    required this.api,
    required this.schema,
    required this.operation,
    required this.remembered,
    required this.onSessionChanged,
  });
  final StoreApi api;
  final Map<String, dynamic> schema, operation;
  final Map<String, String> remembered;
  final VoidCallback onSessionChanged;
  @override
  State<OperationForm> createState() => _OperationFormState();
}

class _OperationFormState extends State<OperationForm> {
  final form = GlobalKey<FormState>();
  final fields = <String, Map<String, dynamic>>{};
  final controllers = <String, TextEditingController>{};
  final bools = <String, bool>{};
  final nulls = <String>{};
  dynamic output;
  bool hasOutput = false;
  Map<String, dynamic> get op => widget.operation;
  @override
  void initState() {
    super.initState();
    for (final p in rows(op['parameters'])) {
      fields['${p['in']}:${p['name']}'] = {
        ...resolveSchema(widget.schema, p['schema']),
        'required': p['required'] == true,
        'name': p['name'],
        'location': p['in'],
      };
    }
    final content = record(record(op['requestBody'])['content']);
    final body = resolveSchema(
      widget.schema,
      record(
        content['application/json'] ??
            content['application/x-www-form-urlencoded'],
      )['schema'],
    );
    final required = body['required'] as List? ?? [];
    for (final f in record(body['properties']).entries) {
      fields['body:${f.key}'] = {
        ...resolveSchema(widget.schema, f.value),
        'required': required.contains(f.key),
        'name': f.key,
        'location': 'body',
      };
    }
    for (final entry in fields.entries) {
      final f = entry.value;
      final key = '${f['name']}';
      final preset =
          widget.remembered[key] ??
          switch (key) {
            'identifier' => 'shopper@example.test',
            'slug' => 'the-edit-club',
            'language' => 'en-us',
            'currency' => 'IRR',
            _ => f['default'],
          };
      if (f['type'] == 'boolean') {
        bools[entry.key] = preset == true || preset == 'true';
      }
      controllers[entry.key] = TextEditingController(
        text: preset == null
            ? ''
            : preset is Map || preset is List
            ? jsonEncode(preset)
            : '$preset',
      );
    }
  }

  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void remember(dynamic value) {
    if (value is Map) {
      for (final e in value.entries) {
        if (e.value is String &&
            ![
              'access_token',
              'refresh_token',
              'secret',
              'password',
            ].contains(e.key)) {
          widget.remembered['${e.key}'] = '${e.value}';
        }
        if (e.key == 'login_ticket') widget.remembered['ticket'] = '${e.value}';
        if (e.key == 'ticket') widget.remembered['login_ticket'] = '${e.value}';
        remember(e.value);
      }
    }
  }

  @override
  Widget build(BuildContext context) => panel(
    Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading('${op['summary'] ?? 'Action'}'),
          ...fields.entries.expand<Widget>((e) {
            final f = e.value, c = controllers[e.key]!;
            final name = '${f['name']}';
            final choices = f['enum'] as List?;
            final controls = <Widget>[];
            if (f['nullable'] == true && f['location'] == 'body') {
              controls.add(
                CheckboxListTile(
                  title: Text('Send null for ${fieldLabel(name)}'),
                  subtitle: const Text(
                    'Explicitly clear this value instead of omitting it.',
                  ),
                  value: nulls.contains(e.key),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      nulls.add(e.key);
                    } else {
                      nulls.remove(e.key);
                    }
                  }),
                ),
              );
              if (nulls.contains(e.key)) return controls;
            }
            if (f['type'] == 'boolean') {
              return [
                ...controls,
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: SwitchListTile(
                    title: Text(fieldLabel(name)),
                    value: bools[e.key] ?? false,
                    onChanged: (v) => setState(() => bools[e.key] = v),
                  ),
                ),
              ];
            }
            if (choices != null) {
              return [
                ...controls,
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: choices.contains(c.text) ? c.text : null,
                    decoration: InputDecoration(
                      labelText: fieldLabel(name),
                      border: const OutlineInputBorder(),
                    ),
                    items: choices
                        .map(
                          (v) =>
                              DropdownMenuItem(value: '$v', child: Text('$v')),
                        )
                        .toList(),
                    onChanged: (v) => c.text = v ?? '',
                    validator: (v) =>
                        f['required'] == true && (v == null || v.isEmpty)
                        ? 'Choose an option.'
                        : null,
                  ),
                ),
              ];
            }
            return [
              ...controls,
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TextFormField(
                  controller: c,
                  obscureText: name.contains('password') || name == 'secret',
                  maxLines: ['object', 'array'].contains(f['type']) ? 4 : 1,
                  decoration: InputDecoration(
                    labelText:
                        '${fieldLabel(name)}${f['required'] == true ? ' *' : ' (optional)'}',
                    helperText: ['object', 'array'].contains(f['type'])
                        ? 'Enter a JSON ${f['type']}. IDs may be selected from a previous result.'
                        : f['description']?.toString(),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      f['required'] == true && (v == null || v.trim().isEmpty)
                      ? 'This field is required.'
                      : null,
                ),
              ),
            ];
          }),
          if (record(record(op['requestBody'])['content'])
              .containsKey('multipart/form-data'))
            ActionButton(
              label: 'Choose & upload file',
              icon: Icons.upload_file,
              action: () async {
                final picked = await FilePicker.pickFile();
                if (picked == null) return;
                final f = picked;
                final result = await widget.api.upload(
                  '${op['path']}'.replaceFirst('/api/v1/', ''),
                  f.name,
                  await f.readAsBytes(),
                );
                remember(result);
                setState(() {
                  output = result;
                  hasOutput = true;
                });
              },
            )
          else
            ActionButton(
              label: '${op['summary'] ?? 'Continue'}',
              action: () async {
                if (!form.currentState!.validate()) return;
                var path = '${op['path']}';
                final query = <String, String>{}, body = <String, dynamic>{};
                for (final e in fields.entries) {
                  final f = e.value, name = '${e.value['name']}';
                  if (nulls.contains(e.key)) {
                    body[name] = null;
                    continue;
                  }
                  final raw = controllers[e.key]!.text.trim();
                  if (f['type'] != 'boolean' && raw.isEmpty) continue;
                  dynamic value = f['type'] == 'boolean'
                      ? bools[e.key]
                      : ['object', 'array'].contains(f['type'])
                      ? jsonDecode(raw)
                      : f['type'] == 'integer'
                      ? int.parse(raw)
                      : f['type'] == 'number'
                      ? num.parse(raw)
                      : raw;
                  if (f['location'] == 'path') {
                    path = path.replaceAll(
                      '{$name}',
                      Uri.encodeComponent('$value'),
                    );
                  } else if (f['location'] == 'query') {
                    query[name] = '$value';
                  } else {
                    body[name] = value;
                  }
                }
                if (path.contains('{')) {
                  throw const FormatException('Fill all required identifiers.');
                }
                if (op['method'] == 'DELETE') {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: Text('${op['summary']}?'),
                      content: const Text(
                        'This changes the selected record in the demo database.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Confirm'),
                        ),
                      ],
                    ),
                  );
                  if (yes != true) return;
                }
                if (path.endsWith('/download')) {
                  final bytes = await widget.api.download(
                    path.replaceFirst('/api/v1/', ''),
                  );
                  await FilePicker.saveFile(fileName: 'download', bytes: bytes);
                  return;
                }
                if (path.endsWith('sitemap.xml') ||
                    path.contains('/oauth/') && path.endsWith('/start')) {
                  if (path.contains('/oauth/')) {
                    query['next'] =
                        '/demo/social-return?origin=${Uri.base.origin}';
                  }
                  final url = Uri.parse('${StoreApi.baseUrl}$path')
                      .replace(queryParameters: query);
                  if (path.contains('/oauth/')) {
                    openSocial('$url');
                  } else {
                    await launchUrl(url, webOnlyWindowName: '_blank');
                  }
                  return;
                }
                if (path == '/api/v1/auth/token/refresh' &&
                    !body.containsKey('refresh_token')) {
                  final renewed = await widget.api.renewSession();
                  widget.onSessionChanged();
                  if (mounted) {
                    setState(() {
                      output = renewed;
                      hasOutput = true;
                    });
                  }
                  return;
                }
                final result = await widget.api.at(
                  '${op['method']}',
                  path,
                  query: query.isEmpty ? null : query,
                  body: record(op['requestBody']).isEmpty ? null : body,
                );
                await widget.api.acceptCredentials(result);
                remember(result);
                widget.onSessionChanged();
                if (mounted) {
                  setState(() {
                    output = result;
                    hasOutput = true;
                  });
                }
              },
            ),
          if (hasOutput) ...[
            heading('Result'),
            ResultCards(
              value: output,
              onSelect: (key, value) {
                widget.remembered[key] = value;
                if (key == 'id') {
                  for (final alias in [
                    'user_id',
                    'account',
                    'file_id',
                    'endpoint_id',
                    'ticket_id',
                    'item_id',
                    'session_id',
                    'address_id',
                  ]) {
                    widget.remembered[alias] = value;
                  }
                }
                notify(
                  context,
                  '${fieldLabel(key)} selected for the next action.',
                );
              },
            ),
          ],
        ],
      ),
    ),
  );
}

/// Structured results retain nested records, statuses, lists and actionable IDs.
/// Credentials stay out of result cards; enrolment secrets/recovery codes remain
/// visible because the account owner must save them to complete enrolment.
class ResultCards extends StatelessWidget {
  const ResultCards({
    super.key,
    required this.value,
    this.onSelect,
    this.depth = 0,
  });
  final dynamic value;
  final void Function(String key, String value)? onSelect;
  final int depth;
  @override
  Widget build(BuildContext context) {
    if (value == null) return const Text('Completed.');
    if (value is List) {
      return (value as List).isEmpty
          ? const Text('No records yet.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: (value as List)
                  .map(
                    (v) => panel(
                      ResultCards(
                        value: v,
                        onSelect: onSelect,
                        depth: depth + 1,
                      ),
                    ),
                  )
                  .toList(),
            );
    }
    if (value is Map) {
      if (value['redirect'] is Map) {
        final redirect = record(value['redirect']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ActionButton(
              label: 'Continue to payment provider',
              icon: Icons.open_in_new,
              action: () async {
                if (redirect['method'] == 'POST') {
                  submitGateway(
                    '${redirect['url']}',
                    record(redirect['fields']).map((k, v) => MapEntry(k, '$v')),
                  );
                } else {
                  await launchUrl(
                    Uri.parse('${redirect['url']}'),
                    webOnlyWindowName: '_blank',
                  );
                }
              },
            ),
            ResultCards(
              value: Map<String, dynamic>.from(value)..remove('redirect'),
              onSelect: onSelect,
              depth: depth + 1,
            ),
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: (value as Map).entries
            .where((e) => !['access_token', 'refresh_token'].contains(e.key))
            .map((e) {
              if (e.value is Map || e.value is List) {
                return ExpansionTile(
                  initiallyExpanded: depth < 2,
                  tilePadding: EdgeInsets.zero,
                  title: Text(fieldLabel('${e.key}')),
                  children: [
                    ResultCards(
                      value: e.value,
                      onSelect: onSelect,
                      depth: depth + 1,
                    ),
                  ],
                );
              }
              final text = '${e.value ?? '—'}';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${fieldLabel('${e.key}')}: ',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    SelectableText(text),
                    if (e.value is String &&
                        (e.key == 'id' ||
                            '${e.key}'.endsWith('_id') ||
                            [
                              'ticket',
                              'login_ticket',
                              'slug',
                              'number',
                              'key',
                              'code',
                              'reference',
                            ].contains(e.key)))
                      TextButton(
                        onPressed: () => onSelect?.call('${e.key}', text),
                        child: const Text('Use in next action'),
                      ),
                  ],
                ),
              );
            })
            .toList(),
      );
    }
    return SelectableText('$value');
  }
}

class ContentBrowser extends StatefulWidget {
  const ContentBrowser({
    super.key,
    required this.api,
    this.initialPage,
    this.preview,
  });
  final String? initialPage, preview;
  final StoreApi api;
  @override
  State<ContentBrowser> createState() => _ContentBrowserState();
}

class _ContentBrowserState extends State<ContentBrowser> {
  // Clear editorial metadata when returning to commerce. Ignore late page loads
  // after navigation so a disposed preview cannot overwrite the current title.
  @override
  void dispose() {
    setPageMetadata(const {}, const {});
    super.dispose();
  }

  late String? page = widget.initialPage;
  String language = 'en-us';
  void openPage(String name) {
    // Named routes give published editorial pages their own shareable URL.
    // A draft preview stays within its explicit signed-token viewer.
    if (widget.preview != null) {
      setState(() => page = name);
      return;
    }
    final route = '/stories/${Uri.encodeComponent(name)}';
    if (widget.initialPage == null) {
      Navigator.pushNamed(context, route);
    } else {
      Navigator.pushReplacementNamed(context, route);
    }
  }

  @override
  Widget build(BuildContext context) => LiveView(
    load: () => widget.api.request('GET', 'cms/pages'),
    builder: (data, refresh) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading('Stories from The Edit'),
        ContentNavigation(api: widget.api, onPage: openPage),
        TextButton.icon(
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('Open a draft preview'),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => EntryDialog(
              title: 'Preview editorial content',
              fields: const {'page': '', 'preview': ''},
              labels: const {
                'page': 'Page name',
                'preview': 'Signed preview token from the editor',
              },
              submit: (v) async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Draft preview')),
                      body: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: ContentBrowser(
                          api: widget.api,
                          initialPage: v['page'],
                          preview: v['preview'],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: rows(data)
              .map(
                (p) => ChoiceChip(
                  label: Text('${p['title'] ?? p['name']}'),
                  selected: page == p['id'],
                  onSelected: (_) => openPage('${p['id']}'),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: ['en-us', 'fr']
              .map(
                (l) => ChoiceChip(
                  label: Text(l == 'fr' ? 'French' : 'English'),
                  selected: language == l,
                  onSelected: (_) => setState(() => language = l),
                ),
              )
              .toList(),
        ),
        if (page != null)
          LiveView(
            key: ValueKey('$page/$language'),
            load: () async {
              final result = await widget.api.request(
                'GET',
                'cms/pages/$page',
                query: {
                  'language': language,
                  if (widget.preview != null) 'preview': widget.preview!,
                },
              );
              if (mounted) {
                setPageMetadata(
                  record(result['meta']),
                  record(result['json_ld']),
                );
              }
              return result;
            },
            builder: (data, _) => panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading('${record(data['meta'])['title'] ?? data['name']}'),
                  ...rows(data['sections']).map((s) => _section(context, s)),
                ],
              ),
            ),
          ),
      ],
    ),
  );
  Widget _section(BuildContext context, Map<String, dynamic> section) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final field in rows(section['fields'])) _field(context, field),
      for (final child in rows(section['children'])) _section(context, child),
      const SizedBox(height: 20),
    ],
  );
  Widget _field(BuildContext context, Map<String, dynamic> field) {
    final value = field['value'];
    if (value == null) return const SizedBox.shrink();
    if (field['multiple'] == true && value is List) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: value
            .map(
              (v) => _field(context, {...field, 'multiple': false, 'value': v}),
            )
            .toList(),
      );
    }
    final kind = field['type'];
    if (kind == 'markdown') return MarkdownBody(data: '$value');
    if (kind == 'html') return HtmlWidget('$value');
    if (kind == 'color') {
      return Row(
        children: [
          Container(
            width: 28,
            height: 28,
            color: Color(
              int.tryParse(
                    'FF${value.toString().replaceFirst('#', '')}',
                    radix: 16,
                  ) ??
                  0xFF254D43,
            ),
          ),
          const SizedBox(width: 8),
          Text('$value'),
        ],
      );
    }
    if (kind == 'boolean') {
      return ListTile(
        leading: Icon(
          value == true ? Icons.check_circle : Icons.cancel_outlined,
        ),
        title: Text('${field['name']}'),
      );
    }
    if (kind == 'image' && value is Map) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Image.network(
          '${value['url']}',
          height: 230,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              Text('${value['alt'] ?? 'Image unavailable'}'),
        ),
      );
    }
    if ([
      'file',
      'video',
      'audio',
      'link',
      'url',
      'email',
      'phone',
      'page',
    ].contains(kind)) {
      final url = value is Map
          ? '${value['url']}'
          : kind == 'email'
          ? 'mailto:$value'
          : kind == 'phone'
          ? 'tel:$value'
          : '$value';
      return TextButton.icon(
        onPressed: () {
          if (kind == 'page') {
            setState(() => page = '$value');
          } else {
            launchUrl(
              Uri.parse(StoreApi.baseUrl).resolve(url),
              webOnlyWindowName: '_blank',
            );
          }
        },
        icon: Icon(
          kind == 'video' || kind == 'audio'
              ? Icons.play_circle_outline
              : Icons.open_in_new,
        ),
        label: Text(
          value is Map ? '${value['title'] ?? field['name']}' : '$value',
        ),
      );
    }
    if (value is Map || value is List) return ResultCards(value: value);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SelectableText(
        '$value',
        style: TextStyle(
          fontSize: field['id'] == 'headline' ? 28 : 16,
          height: 1.7,
          fontWeight: field['id'] == 'headline'
              ? FontWeight.bold
              : FontWeight.normal,
        ),
      ),
    );
  }
}

class FileLibrary extends StatelessWidget {
  const FileLibrary({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'files'),
    builder: (data, refresh) {
      final files = data is Map ? (data['files'] ?? data['items'] ?? []) : data;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading('Your file library'),
          ActionButton(
            label: 'Upload a file',
            icon: Icons.upload_file,
            action: () async {
              final selection = await FilePicker.pickFile();
              if (selection == null) return;
              final file = selection;
              await api.upload('files', file.name, await file.readAsBytes());
              refresh();
            },
          ),
          const SizedBox(height: 20),
          ...rows(files).map(
            (f) => panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.insert_drive_file_outlined),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${f['name']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${f['content_type']} · ${f['size']} bytes',
                              style: const TextStyle(
                                color: EditDesign.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: [
                      IconButton(
                        tooltip: 'Download',
                        icon: const Icon(Icons.download_outlined),
                        onPressed: () async {
                          try {
                            final bytes = await api.download(
                              'files/${f['id']}/download',
                            );
                            await FilePicker.saveFile(
                              fileName: '${f['name']}',
                              bytes: bytes,
                            );
                          } catch (e) {
                            if (context.mounted) notify(context, e);
                          }
                        },
                      ),
                      ActionButton(
                        label: 'Delete',
                        secondary: true,
                        icon: Icons.delete_outline,
                        action: () async {
                          await api.request('DELETE', 'files/${f['id']}');
                          refresh();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class LiveConnections extends StatefulWidget {
  const LiveConnections({super.key, required this.api});
  final StoreApi api;
  @override
  State<LiveConnections> createState() => _LiveConnectionsState();
}

class _LiveConnectionsState extends State<LiveConnections> {
  WebSocketChannel? channel;
  StreamSubscription<dynamic>? subscription;
  String service = 'notifications', status = 'Disconnected', command = 'list';
  final ticket = TextEditingController(),
      message = TextEditingController(),
      arguments = TextEditingController(text: '{}');
  final events = <dynamic>[];
  @override
  void dispose() {
    subscription?.cancel();
    channel?.sink.close();
    ticket.dispose();
    message.dispose();
    arguments.dispose();
    super.dispose();
  }

  Future<void> connect() async {
    await subscription?.cancel();
    await channel?.sink.close();
    final uri = Uri.parse(StoreApi.baseUrl).replace(
      scheme: StoreApi.baseUrl.startsWith('https') ? 'wss' : 'ws',
      path: '/ws/$service',
    );
    channel = WebSocketChannel.connect(
      uri,
      protocols: widget.api.token == null
          ? null
          : ['bearer', widget.api.token!],
    );
    setState(() => status = 'Connecting…');
    subscription = channel!.stream.listen(
      (event) {
        if (!mounted) return;
        setState(() {
          status = 'Connected';
          try {
            events.insert(0, jsonDecode('$event'));
          } catch (_) {
            events.insert(0, {'message': '$event'});
          }
          if (events.length > 50) events.removeLast();
        });
      },
      onError: (Object e) {
        if (mounted) setState(() => status = 'Connection failed: $e');
      },
      onDone: () {
        if (mounted) setState(() => status = 'Disconnected');
      },
    );
    await channel!.ready;
    if (mounted) setState(() => status = 'Connected');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      heading('Live conversations & updates', status),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          DropdownButton<String>(
            value: service,
            items: const [
              DropdownMenuItem(
                value: 'notifications',
                child: Text('Notifications'),
              ),
              DropdownMenuItem(
                value: 'support',
                child: Text('Support & community'),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => service = v);
            },
          ),
          ActionButton(label: 'Connect', action: connect),
          OutlinedButton(
            onPressed: () {
              channel?.sink.close();
            },
            child: const Text('Disconnect'),
          ),
        ],
      ),
      const SizedBox(height: 18),
      DropdownButtonFormField<String>(
        initialValue: command,
        decoration: const InputDecoration(
          labelText: 'Command',
          border: OutlineInputBorder(),
        ),
        items:
            {
                  'list',
                  'get',
                  'count',
                  'ping',
                  'whoami',
                  'unread',
                  'read',
                  'unread_one',
                  'read_all',
                  'dismiss',
                  'restore',
                  'dismiss_all',
                  'subscribe',
                  'unsubscribe',
                  'send',
                  'typing',
                  'open',
                  'close',
                  'reopen',
                  'claim',
                  'assign',
                  'priority',
                  'tag',
                  'invite',
                  'rate',
                  'tags',
                  'canned',
                  'stats',
                  'channels',
                  'create_channel',
                  'create_group',
                  'direct',
                  'join',
                  'leave',
                }
                .map(
                  (c) => DropdownMenuItem(value: c, child: Text(fieldLabel(c))),
                )
                .toList(),
        onChanged: (v) {
          if (v != null) setState(() => command = v);
        },
      ),
      const SizedBox(height: 16),
      TextField(
        controller: ticket,
        decoration: const InputDecoration(
          labelText: 'Conversation / notification ID (when needed)',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: message,
        maxLines: 2,
        decoration: const InputDecoration(
          labelText: 'Message',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: arguments,
        maxLines: 3,
        decoration: const InputDecoration(
          labelText: 'Additional command fields (JSON)',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      ActionButton(
        label: 'Send command',
        icon: Icons.send,
        action: () async {
          if (status != 'Connected') {
            throw const FormatException('Connect first.');
          }
          final args = record(jsonDecode(arguments.text));
          channel!.sink.add(
            jsonEncode({
              ...args,
              'command': command,
              if (ticket.text.isNotEmpty)
                (service == 'support' ? 'ticket' : 'id'): ticket.text.trim(),
              if (message.text.isNotEmpty) 'body': message.text.trim(),
            }),
          );
        },
      ),
      heading('Live activity'),
      ...events.map(
        (e) => panel(
          ResultCards(
            value: e,
            onSelect: (k, v) {
              if (k == 'id') ticket.text = v;
            },
          ),
        ),
      ),
    ],
  );
}

class DeliveryInbox extends StatelessWidget {
  const DeliveryInbox({super.key, required this.api, required this.onUse});
  final StoreApi api;
  final void Function(String, String) onUse;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'demo/inbox'),
    builder: (data, refresh) => panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            'Local demo inbox',
            'Real package verification messages captured by the configured local delivery backend.',
          ),
          OutlinedButton(
            onPressed: refresh,
            child: const Text('Refresh deliveries'),
          ),
          for (final m in rows(data['messages']))
            ExpansionTile(
              title: Text(
                '${m['subject']?.toString().isNotEmpty == true ? m['subject'] : m['channel']} → ${m['destination']}',
              ),
              children: [
                SelectableText('${m['body']}'),
                TextButton(
                  onPressed: () {
                    final text = '${m['body']}';
                    final code = RegExp(r'\b\d{6}\b')
                        .firstMatch(text)
                        ?.group(0);
                    if (code != null) onUse('code', code);
                    final url = RegExp(r'https?://\S+')
                        .firstMatch(text)
                        ?.group(0);
                    if (url != null) {
                      final token = Uri.tryParse(url)?.queryParameters['token'];
                      if (token != null) onUse('token', token);
                    }
                  },
                  child: const Text(
                    'Use delivered code / token in next action',
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class GraphPanel extends StatefulWidget {
  const GraphPanel({super.key, required this.api});
  final StoreApi api;
  @override
  State<GraphPanel> createState() => _GraphPanelState();
}

class _GraphPanelState extends State<GraphPanel> {
  final query = TextEditingController(text: 'query { __typename }'),
      variables = TextEditingController(text: '{}');
  dynamic output;
  @override
  void dispose() {
    query.dispose();
    variables.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading('GraphQL workspace'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final sample in {
              'Account':
                  'query { me { username email profile { displayName } } }',
              'Balances': 'query { walletBalance { currency available settled incoming outgoing projected } }',
              'Membership': 'query { clubMembership { xp status club { name } } clubLeaderboard { position username xp } }',
              'Unread updates': 'query { unreadNotificationCount }',
            }.entries)
              OutlinedButton(
                onPressed: () {
                  query.text = sample.value;
                  variables.text = '{}';
                },
                child: Text(sample.key),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: query,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: 'Query or mutation',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: variables,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Variables (JSON)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          children: [
            ActionButton(
              label: 'Execute',
              action: () async {
                final data = await widget.api.at(
                  'POST',
                  '/graphql',
                  body: {
                    'query': query.text,
                    'variables': jsonDecode(variables.text),
                  },
                );
                setState(() => output = data);
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () {
                query.text = 'query { __schema { queryType { fields { name description } } mutationType { fields { name description } } } }';
              },
              child: const Text('Explore available operations'),
            ),
          ],
        ),
        if (output != null) ResultCards(value: output),
      ],
    ),
  );
}

/// Friendly community workflows complement the complete operator action forms.
class CommunityPanel extends StatelessWidget {
  const CommunityPanel({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () async => [
      await api.request('GET', 'support/channels'),
      await api.request('GET', 'support'),
      await api.request('GET', 'demo/directory'),
      await api.request('GET', 'users/me'),
    ],
    builder: (data, refresh) {
      final channels = rows(data[0] is Map ? data[0]['channels'] : data[0]);
      final people = rows(data[2]['accounts'])
          .where((a) => a['id'] != data[3]['id'])
          .toList();
      Future<void> open(Map<String, dynamic> ticket) async {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ConversationScreen(api: api, ticket: ticket),
          ),
        );
        refresh();
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            'Find your people',
            'Open channels, private groups and one-to-one conversations.',
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              ActionButton(
                label: 'Create a channel',
                icon: Icons.forum_outlined,
                action: () async {
                  await showDialog<void>(
                    context: context,
                    builder: (_) => EntryDialog(
                      title: 'New community channel',
                      fields: const {'name': '', 'slug': '', 'body': ''},
                      labels: const {
                        'name': 'Channel name',
                        'slug': 'Short address (optional)',
                        'body': 'Welcome message',
                      },
                      optional: const {'slug', 'body'},
                      submit: (v) async {
                        await api.request('POST', 'support/channels', body: v);
                      },
                    ),
                  );
                  refresh();
                },
              ),
              ActionButton(
                label: 'Create a private group',
                icon: Icons.group_add_outlined,
                action: () async {
                  await showDialog<void>(
                    context: context,
                    builder: (_) => GroupEditor(api: api, people: people),
                  );
                  refresh();
                },
              ),
            ],
          ),
          heading('Open channels'),
          ...channels.map(
            (ch) => panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tag),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${ch['subject'] ?? ch['name']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${ch['slug'] ?? ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: EditDesign.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ActionButton(
                    label: ch['joined'] == true
                        ? 'Open channel'
                        : 'Join channel',
                    action: () async {
                      await api.request('POST', 'support/${ch['id']}/join');
                      final t = record(
                        await api.request('GET', 'support/${ch['id']}'),
                      );
                      await open(t);
                    },
                  ),
                ],
              ),
            ),
          ),
          heading('People'),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: people
                .map(
                  (p) => OutlinedButton.icon(
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text('Message ${p['username']}'),
                    onPressed: () async {
                      try {
                        final t = record(
                          await api.request(
                            'POST',
                            'support/direct',
                            body: {'account': p['id']},
                          ),
                        );
                        await open(t);
                      } catch (e) {
                        if (context.mounted) notify(context, e);
                      }
                    },
                  ),
                )
                .toList(),
          ),
          heading('Your rooms'),
          ...rows(data[1])
              .where((t) => ['channel', 'group', 'direct'].contains(t['kind']))
              .map(
                (t) => panel(
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${t['subject']?.toString().isNotEmpty == true ? t['subject'] : 'Private conversation'}',
                    ),
                    subtitle: Text('${t['kind']} · ${t['unread']} unread'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(t),
                  ),
                ),
              ),
        ],
      );
    },
  );
}

class GroupEditor extends StatefulWidget {
  const GroupEditor({super.key, required this.api, required this.people});
  final StoreApi api;
  final List<Map<String, dynamic>> people;
  @override
  State<GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends State<GroupEditor>
    with DialogFeedback<GroupEditor> {
  final name = TextEditingController(), body = TextEditingController();
  final selected = <String>{};
  @override
  void dispose() {
    name.dispose();
    body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New private group'),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?dialogError,
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Group name'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: body,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'First message (optional)',
              ),
            ),
            const SizedBox(height: 12),
            for (final p in widget.people)
              CheckboxListTile(
                title: Text('${p['username']}'),
                value: selected.contains(p['id']),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    selected.add('${p['id']}');
                  } else {
                    selected.remove(p['id']);
                  }
                }),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ActionButton(
        onError: reportError,
        label: 'Create group',
        action: () async {
          if (name.text.trim().isEmpty || selected.isEmpty) {
            throw const FormatException(
              'Name the group and choose at least one person.',
            );
          }
          await widget.api.request(
            'POST',
            'support/groups',
            body: {
              'name': name.text.trim(),
              'members': selected.toList(),
              'body': body.text.trim(),
            },
          );
          if (context.mounted) Navigator.pop(context);
        },
      ),
    ],
  );
}

class WebhookPanel extends StatelessWidget {
  const WebhookPanel({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'webhooks'),
    builder: (data, refresh) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Connected services',
          'Your endpoints, signing secrets and delivery history.',
        ),
        ActionButton(
          label: 'Connect an HTTPS endpoint',
          icon: Icons.add_link,
          action: () async {
            await showDialog<void>(
              context: context,
              builder: (_) => EntryDialog(
                title: 'Connect your service',
                fields: const {'url': 'https://', 'events': 'shop.order.paid'},
                labels: const {
                  'url': 'Public HTTPS endpoint',
                  'events': 'Event names separated by commas',
                },
                submitLabel: 'Connect',
                submit: (v) async {
                  final result = await api.request(
                    'POST',
                    'webhooks',
                    body: {
                      'url': v['url'],
                      'events': v['events']!
                          .split(',')
                          .map((e) => e.trim())
                          .where((e) => e.isNotEmpty)
                          .toList(),
                    },
                  );
                  if (!context.mounted) return;
                  await showDialog<void>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Save your signing secret'),
                      content: SizedBox(
                        width: 450,
                        child: ResultCards(value: result),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Saved'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
            refresh();
          },
        ),
        const SizedBox(height: 18),
        ...rows(data).map(
          (e) => panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${e['url']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text((e['events'] as List? ?? []).join(', ')),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    ActionButton(
                      label: 'Delivery history',
                      icon: Icons.history,
                      action: () async {
                        final deliveries = await api.request(
                          'GET',
                          'webhooks/${e['id']}/deliveries',
                        );
                        if (!context.mounted) return;
                        await showDialog<void>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Delivery history & attempts'),
                            content: SizedBox(
                              width: 650,
                              child: SingleChildScrollView(
                                child: ResultCards(value: deliveries),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    ActionButton(
                      label: 'Rotate signing secret',
                      icon: Icons.key,
                      action: () async {
                        final result = await api.request(
                          'POST',
                          'webhooks/${e['id']}/rotate-secret',
                        );
                        if (!context.mounted) return;
                        await showDialog<void>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Your new signing secret'),
                            content: SizedBox(
                              width: 450,
                              child: ResultCards(value: result),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Saved'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    ActionButton(
                      label: 'Remove endpoint',
                      secondary: true,
                      icon: Icons.link_off,
                      action: () async {
                        await api.request('DELETE', 'webhooks/${e['id']}');
                        refresh();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class MoneyMovement extends StatefulWidget {
  const MoneyMovement({super.key, required this.api});
  final StoreApi api;
  @override
  State<MoneyMovement> createState() => _MoneyMovementState();
}

class _MoneyMovementState extends State<MoneyMovement> {
  String mode = 'deposit', currency = 'IRR';
  String? method, network, recipient;
  final amount = TextEditingController(), destination = TextEditingController();
  dynamic quote, result;
  String? quotedInput, operationReference, operationSignature;
  @override
  void dispose() {
    amount.dispose();
    destination.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiveView(
    load: () async => [
      await widget.api.request('GET', 'wallet/methods'),
      await widget.api.request('GET', 'demo/directory'),
      await widget.api.request('GET', 'users/me'),
    ],
    builder: (data, refresh) {
      final methods = rows(data[0])
          .where(
            (m) => (m['directions'] as List? ?? []).contains(
              mode == 'withdrawal' ? 'debit' : 'credit',
            ),
          )
          .toList();
      final chosen = methods.where((m) => m['code'] == method).firstOrNull;
      final currencies = rows(chosen?['currencies']);
      final asset = currencies
          .where((a) => a['currency'] == currency)
          .firstOrNull;
      final networks = rows(asset?['networks']);
      final people = rows(data[1]['accounts'])
          .where((a) => a['id'] != data[2]['id'])
          .toList();
      String signature() =>
          '$mode/$method/$currency/$network/${amount.text.trim()}';
      return panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading(
              'Move money with confidence',
              'Preview fees before making a request. Pending deposits are not spendable.',
            ),
            Wrap(
              spacing: 8,
              children: ['deposit', 'withdrawal', 'transfer']
                  .map(
                    (m) => ChoiceChip(
                      label: Text(fieldLabel(m)),
                      selected: mode == m,
                      onSelected: (_) => setState(() {
                        mode = m;
                        method = null;
                        quote = null;
                        result = null;
                      }),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 18),
            if (mode != 'transfer') ...[
              DropdownButtonFormField<String>(
                key: ValueKey(mode),
                isExpanded: true,
                initialValue: method,
                decoration: const InputDecoration(
                  labelText: 'Payment method',
                  border: OutlineInputBorder(),
                ),
                items: methods
                    .map(
                      (m) => DropdownMenuItem(
                        value: '${m['code']}',
                        child: Text('${m['name']}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() {
                  method = v;
                  currency =
                      '${rows(methods.firstWhere((m) => m['code'] == v)['currencies']).firstOrNull?['currency'] ?? 'IRR'}';
                  network = null;
                  quote = null;
                }),
              ),
              const SizedBox(height: 14),
              if (currencies.isNotEmpty)
                DropdownButtonFormField<String>(
                  key: ValueKey(method),
                  initialValue: currencies.any((a) => a['currency'] == currency)
                      ? currency
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Currency',
                    border: OutlineInputBorder(),
                  ),
                  items: currencies
                      .map(
                        (a) => DropdownMenuItem(
                          value: '${a['currency']}',
                          child: Text('${a['currency']}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() {
                    currency = v ?? 'IRR';
                    network = null;
                    quote = null;
                  }),
                ),
              if (networks.isNotEmpty) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  key: ValueKey('$method/$currency'),
                  initialValue: network,
                  decoration: const InputDecoration(
                    labelText: 'Network',
                    border: OutlineInputBorder(),
                  ),
                  items: networks
                      .map(
                        (n) => DropdownMenuItem(
                          value: '${n['code']}',
                          child: Text('${n['name']}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() {
                    network = v;
                    quote = null;
                  }),
                ),
              ],
            ] else
              DropdownButtonFormField<String>(
                initialValue: recipient,
                decoration: const InputDecoration(
                  labelText: 'Send to',
                  border: OutlineInputBorder(),
                ),
                items: people
                    .map(
                      (p) => DropdownMenuItem(
                        value: '${p['id']}',
                        child: Text('${p['username']}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => recipient = v),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() => quote = null),
              decoration: InputDecoration(
                labelText:
                    'Amount in ${mode == 'transfer' ? 'wallet currency' : currency} (IRR is rial)',
                border: const OutlineInputBorder(),
              ),
            ),
            if (mode == 'withdrawal') ...[
              const SizedBox(height: 14),
              TextField(
                controller: destination,
                decoration: const InputDecoration(
                  labelText: 'Destination account / address',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (mode != 'transfer')
              ActionButton(
                label: 'Preview fees & net amount',
                secondary: true,
                icon: Icons.calculate_outlined,
                action: () async {
                  if (method == null || numeric(amount.text) <= 0) {
                    throw const FormatException(
                      'Choose a method and enter a positive amount.',
                    );
                  }
                  final data = await widget.api.request(
                    'POST',
                    'wallet/quotes',
                    body: {
                      'method': method,
                      'direction': mode == 'withdrawal' ? 'debit' : 'credit',
                      'amount': amount.text.trim(),
                      'currency': currency,
                      if (network != null) 'network': network,
                    },
                  );
                  setState(() {
                    quote = data;
                    quotedInput = signature();
                  });
                },
              ),
            if (quote != null) ResultCards(value: quote),
            const SizedBox(height: 16),
            ActionButton(
              label: mode == 'transfer'
                  ? 'Confirm transfer'
                  : 'Submit $mode request',
              icon: Icons.check_circle_outline,
              action: () async {
                if (numeric(amount.text) <= 0) {
                  throw const FormatException('Enter a positive amount.');
                }
                if (mode == 'transfer' && recipient == null) {
                  throw const FormatException('Choose a recipient.');
                }
                if (mode != 'transfer' &&
                    (quote == null || quotedInput != signature())) {
                  throw const FormatException(
                    'Preview the current fees before continuing.',
                  );
                }
                final fingerprint =
                    '${signature()}/$recipient/${destination.text.trim()}';
                if (operationSignature != fingerprint) {
                  operationSignature = fingerprint;
                  operationReference =
                      'storefront-${DateTime.now().microsecondsSinceEpoch}';
                }
                final ref = operationReference!;
                final response = await widget.api.request(
                  'POST',
                  mode == 'transfer' ? 'wallet/transfers' : 'wallet/${mode}s',
                  body: mode == 'transfer'
                      ? {
                          'to_user_id': recipient,
                          'amount': amount.text.trim(),
                          'reference': ref,
                          'description': 'Storefront wallet transfer',
                        }
                      : {
                          'amount': amount.text.trim(),
                          'method': method,
                          'currency': currency,
                          if (network != null) 'network': network,
                          'destination': destination.text.trim(),
                          'reference': ref,
                          'description': 'Storefront $mode request',
                        },
                );
                setState(() => result = response);
                refresh();
              },
            ),
            if (result != null) ...[
              heading('Request recorded'),
              ResultCards(value: result),
              TextButton(
                onPressed: () => setState(() {
                  operationSignature = null;
                  operationReference = null;
                  result = null;
                  quote = null;
                  amount.clear();
                  destination.clear();
                }),
                child: const Text('Start another request'),
              ),
            ],
          ],
        ),
      );
    },
  );
}
