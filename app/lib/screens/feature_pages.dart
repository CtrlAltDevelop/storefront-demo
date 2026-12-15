import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/store_api.dart';
import '../design/store_design.dart';
import '../platform/browser_bridge.dart';
import 'commerce.dart';
import 'package_workspace.dart' show DeliveryInbox;

/// Domain pages deliberately use explicit package endpoints and domain labels.
/// They do not infer user journeys from OpenAPI or expose raw request bodies.
class SecurityCenter extends StatelessWidget {
  const SecurityCenter({
    super.key,
    required this.api,
    required this.onSessionChanged,
  });
  final StoreApi api;
  final VoidCallback onSessionChanged;

  @override
  Widget build(BuildContext context) => LiveView(
    load: () async => [
      await api.request('GET', 'auth/2fa/methods'),
      await api.request('GET', 'auth/token/sessions'),
    ],
    builder: (data, refresh) {
      final factors = record(data[0]), sessions = record(data[1]);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            'Protect your account',
            'Add a second factor and review the devices that can access your account.',
          ),
          ActionButton(
            label: 'Change password',
            secondary: true,
            action: () async {
              await showDialog<void>(
                context: context,
                builder: (_) => ChangePasswordDialog(api: api),
              );
            },
          ),
          const SizedBox(height: 16),
          for (final method in ['totp', 'email', 'sms'])
            panel(
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  method == 'totp'
                      ? Icons.phonelink_lock
                      : method == 'sms'
                      ? Icons.sms_outlined
                      : Icons.email_outlined,
                ),
                title: Text(
                  {
                    'totp': 'Authenticator app',
                    'email': 'Email verification',
                    'sms': 'SMS verification',
                  }[method]!,
                ),
                subtitle: Text(
                  rows(factors['methods']).any(
                        (f) => f['method'] == method && f['confirmed'] == true,
                      )
                      ? 'Enabled'
                      : 'Not enabled',
                ),
                trailing:
                    rows(factors['methods']).any(
                      (f) => f['method'] == method && f['confirmed'] == true,
                    )
                    ? ActionButton(
                        label: 'Remove',
                        secondary: true,
                        action: () async {
                          await api.request('DELETE', 'auth/2fa/$method');
                          refresh();
                        },
                      )
                    : ActionButton(
                        label: 'Set up',
                        action: () async {
                          await showDialog<void>(
                            context: context,
                            builder: (_) =>
                                FactorSetup(api: api, method: method),
                          );
                          refresh();
                        },
                      ),
              ),
            ),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(
                  'Recovery codes',
                  '${factors['unused_recovery_codes'] ?? 0} unused codes. Generating a new set replaces every previous code.',
                ),
                ActionButton(
                  label: 'Generate recovery codes',
                  action: () async {
                    final result = record(
                      await api.request('POST', 'auth/2fa/recovery/generate'),
                    );
                    if (context.mounted) {
                      await showDialog<void>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text('Save your recovery codes'),
                          content: SelectableText(
                            (result['codes'] as List).join('\n'),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('I saved these codes'),
                            ),
                          ],
                        ),
                      );
                    }
                    refresh();
                  },
                ),
              ],
            ),
          ),
          heading(
            'Signed-in devices',
            'Active token mode: ${sessions['mode']}. Ending this device signs you out.',
          ),
          for (final s in rows(sessions['sessions']))
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s['current'] == true ? 'This device' : 'Another device',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text('${s['user_agent'] ?? 'Browser'}'),
                  Text(
                    'Last used: ${s['last_used_at']}\nExpires: ${s['expires_at']}\nAddress: ${s['ip_address']}',
                  ),
                  const SizedBox(height: 12),
                  ActionButton(
                    label: 'End session',
                    secondary: true,
                    action: () async {
                      await api.request(
                        'DELETE',
                        'auth/token/sessions/${s['session_id']}',
                      );
                      if (s['current'] == true) {
                        await api.signOut();
                        onSessionChanged();
                      } else {
                        refresh();
                      }
                    },
                  ),
                ],
              ),
            ),
          ActionButton(
            label: 'Refresh this session',
            secondary: true,
            action: () async {
              await api.renewSession();
              refresh();
            },
          ),
          const SizedBox(height: 20),
          DeliveryInbox(api: api, onUse: (_, _) {}),
        ],
      );
    },
  );
}

/// Enrolment is a two-step protocol: the secret/challenge is not an enabled
/// factor until the package confirms a fresh code. Keep the ticket in memory.
class FactorSetup extends StatefulWidget {
  const FactorSetup({super.key, required this.api, required this.method});
  final StoreApi api;
  final String method;
  @override
  State<FactorSetup> createState() => _FactorSetupState();
}

class _FactorSetupState extends State<FactorSetup>
    with DialogFeedback<FactorSetup> {
  final phone = TextEditingController(), code = TextEditingController();
  Map<String, dynamic>? challenge;
  @override
  void dispose() {
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      'Set up ${widget.method == 'totp' ? 'authenticator app' : widget.method}',
    ),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (dialogErrorMessage != null)
              Text(
                dialogErrorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (challenge == null) ...[
              Text(
                widget.method == 'totp'
                    ? 'Add the setup key to your authenticator, then confirm a current code.'
                    : 'Request a verification code, then enter it below.',
              ),
              if (widget.method == 'sms') const SizedBox(height: 16),
              TextField(
                controller: phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number with country code',
                ),
              ),
            ] else ...[
              if (widget.method == 'totp') ...[
                const Text('Authenticator setup key'),
                SelectableText('${challenge!['secret']}'),
                const SizedBox(height: 12),
                SelectableText('${challenge!['otpauth_uri']}'),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: code,
                decoration: const InputDecoration(
                  labelText: 'Verification code',
                ),
                keyboardType: TextInputType.number,
              ),
            ],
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
        label: challenge == null ? 'Start setup' : 'Confirm & enable',
        onError: reportError,
        action: () async {
          if (challenge == null) {
            final result = await widget.api.request(
              'POST',
              'auth/2fa/${widget.method}/enroll',
              body: widget.method == 'sms'
                  ? {'phone': phone.text.trim()}
                  : null,
            );
            setState(() => challenge = record(result));
          } else {
            await widget.api.request(
              'POST',
              'auth/2fa/${widget.method}/confirm',
              body: {
                'code': code.text.trim(),
                if (widget.method != 'totp') 'ticket': challenge!['ticket'],
              },
            );
            if (context.mounted) Navigator.pop(context);
          }
        },
      ),
    ],
  );
}

class RewardsExplorer extends StatelessWidget {
  const RewardsExplorer({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'club/clubs'),
    builder: (data, refresh) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Discover your club',
          'Explore the ladder before joining. You can belong to one club at a time.',
        ),
        for (final club in rows(data))
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('${club['name']}', '${club['description']}'),
                Text(
                  '${club['member_count']} members · ${club['join_policy']}',
                ),
                ActionButton(
                  label: 'Explore club',
                  action: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ClubDetails(api: api, slug: '${club['slug']}'),
                      ),
                    );
                    refresh();
                  },
                ),
              ],
            ),
          ),
        LiveView(
          load: () => api.request('GET', 'club/leaderboard'),
          builder: (ranked, _) => panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Your club leaderboard'),
                for (final r in rows(ranked))
                  ListTile(
                    leading: CircleAvatar(child: Text('${r['position']}')),
                    title: Text('${r['username']}'),
                    subtitle: Text('${record(r['level'])['name'] ?? ''}'),
                    trailing: Text('${r['xp']} XP'),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class ClubDetails extends StatelessWidget {
  const ClubDetails({super.key, required this.api, required this.slug});
  final StoreApi api;
  final String slug;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Club membership')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: LiveView(
        load: () => api.request('GET', 'club/clubs/$slug'),
        builder: (data, refresh) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading('${data['name']}', '${data['description']}'),
            for (final level in rows(data['levels']))
              panel(
                ListTile(
                  title: Text('${level['name']}'),
                  subtitle: Text('${level['perks']}'),
                  trailing: Text('${level['xp_required']} XP'),
                ),
              ),
            if (data['is_open'] == true)
              ActionButton(
                label: 'Join this club',
                action: () async {
                  await api.request('POST', 'club/join', body: {'slug': slug});
                  if (context.mounted) {
                    notify(
                      context,
                      'Membership updated. Open your account to see your progress.',
                    );
                  }
                  refresh();
                },
              ),
          ],
        ),
      ),
    ),
  );
}

class AuditTimeline extends StatefulWidget {
  const AuditTimeline({super.key, required this.api});
  final StoreApi api;
  @override
  State<AuditTimeline> createState() => _AuditTimelineState();
}

class _AuditTimelineState extends State<AuditTimeline> {
  final actor = TextEditingController(),
      target = TextEditingController(),
      targetId = TextEditingController();
  DateTimeRange? dates;
  int offset = 0;
  String filter = '';
  @override
  void dispose() {
    actor.dispose();
    target.dispose();
    targetId.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      panel(
        Column(
          children: [
            TextField(
              controller: actor,
              decoration: const InputDecoration(labelText: 'Actor account ID'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: target,
              decoration: const InputDecoration(labelText: 'Target model'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: targetId,
              decoration: const InputDecoration(labelText: 'Target record ID'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    dates == null
                        ? 'Choose date range'
                        : '${day(dates!.start)} — ${day(dates!.end)}',
                  ),
                  onPressed: () async {
                    final value = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                      initialDateRange: dates,
                    );
                    if (value != null) setState(() => dates = value);
                  },
                ),
                if (dates != null)
                  TextButton(
                    onPressed: () => setState(() => dates = null),
                    child: const Text('Clear dates'),
                  ),
              ],
            ),
            ActionButton(
              label: 'Filter audit history',
              action: () async {
                setState(() {
                  offset = 0;
                  filter =
                      '${actor.text}/${target.text}/${targetId.text}/${dates?.start}/${dates?.end}';
                });
              },
            ),
          ],
        ),
      ),
      LiveView(
        key: ValueKey('$filter/$offset'),
        load: () => widget.api.request(
          'GET',
          'audit/entries',
          query: {
            'limit': '25',
            'offset': '$offset',
            if (actor.text.trim().isNotEmpty) 'actor_id': actor.text.trim(),
            if (targetId.text.trim().isNotEmpty)
              'target_id': targetId.text.trim(),
            if (dates != null) 'since': dates!.start.toUtc().toIso8601String(),
            if (dates != null)
              'until': dates!.end
                  .add(const Duration(days: 1))
                  .toUtc()
                  .toIso8601String(),
            if (target.text.trim().isNotEmpty)
              'target_model': target.text.trim(),
          },
        ),
        builder: (data, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading('Audit history', '${data['count']} immutable events'),
            for (final e in rows(data['entries']))
              panel(
                ExpansionTile(
                  title: Text('${e['action']}'),
                  subtitle: Text(
                    '${e['created_at']}\n${e['target_model']} · ${e['target_id']}',
                  ),
                  children: [
                    ListTile(
                      title: Text('Actor: ${e['actor_id'] ?? 'System'}'),
                      subtitle: Text(
                        'Request address: ${e['ip'] ?? 'Not recorded'}',
                      ),
                    ),
                    for (final change in record(e['changes']).entries)
                      ListTile(
                        title: Text(change.key),
                        subtitle: SelectableText('${change.value}'),
                      ),
                  ],
                ),
              ),
            Wrap(
              spacing: 12,
              children: [
                if (offset > 0)
                  TextButton(
                    onPressed: () => setState(() => offset -= 25),
                    child: const Text('Previous'),
                  ),
                if (offset + 25 < (data['count'] as num))
                  TextButton(
                    onPressed: () => setState(() => offset += 25),
                    child: const Text('Next'),
                  ),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

class FlagManager extends StatelessWidget {
  const FlagManager({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () async => [
      await api.request('GET', 'flags/'),
      await api.request('GET', 'demo/directory'),
      await api.request('GET', 'flags/me'),
    ],
    builder: (data, refresh) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Feature rollout',
          'Global rules, stable percentage rollout and per-account decisions.',
        ),
        ActionButton(
          label: 'Create feature flag',
          action: () async {
            await showDialog<void>(
              context: context,
              builder: (_) => FlagEditor(api: api),
            );
            refresh();
          },
        ),
        for (final flag in rows(data[0]))
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('${flag['key']}', '${flag['description']}'),
                StatusBadge(
                  label: flag['is_enabled'] == true ? 'Enabled' : 'Disabled',
                  status: flag['is_enabled'] == true ? 'active' : 'inactive',
                ),
                Text(
                  'Rollout: ${flag['rollout_percentage'] ?? 'All'}${flag['rollout_percentage'] == null ? '' : '%'}',
                ),
                Wrap(
                  spacing: 12,
                  children: [
                    ActionButton(
                      label: 'Edit rules',
                      secondary: true,
                      action: () async {
                        await showDialog<void>(
                          context: context,
                          builder: (_) => FlagEditor(api: api, flag: flag),
                        );
                        refresh();
                      },
                    ),
                    ActionButton(
                      label: 'Delete flag',
                      secondary: true,
                      action: () async {
                        await api.request('DELETE', 'flags/${flag['key']}');
                        refresh();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Account overrides'),
                for (final person in rows(data[1]['accounts']))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${person['username']}'),
                    trailing: DropdownButton<String>(
                      value:
                          rows(flag['overrides'])
                              .where((o) => o['user_id'] == person['id'])
                              .firstOrNull?['is_enabled']
                              ?.toString() ??
                          'inherit',
                      items: const [
                        DropdownMenuItem(
                          value: 'inherit',
                          child: Text('Use rules'),
                        ),
                        DropdownMenuItem(
                          value: 'true',
                          child: Text('Always on'),
                        ),
                        DropdownMenuItem(
                          value: 'false',
                          child: Text('Always off'),
                        ),
                      ],
                      onChanged: (v) async {
                        try {
                          await api.request(
                            'PUT',
                            'flags/${flag['key']}/overrides/${person['id']}',
                            body: {
                              'enabled': v == 'inherit' ? null : v == 'true',
                            },
                          );
                          refresh();
                        } catch (e) {
                          if (context.mounted) notify(context, e);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading('Your live experience'),
              for (final f in rows(data[2]))
                ListTile(
                  leading: Icon(
                    f['enabled'] == true
                        ? Icons.visibility
                        : Icons.visibility_off,
                  ),
                  title: Text('${f['key']}'),
                  subtitle: Text(
                    f['enabled'] == true
                        ? 'This feature is available to this account.'
                        : 'This feature is hidden from this account.',
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class FlagEditor extends StatefulWidget {
  const FlagEditor({super.key, required this.api, this.flag});
  final StoreApi api;
  final Map<String, dynamic>? flag;
  @override
  State<FlagEditor> createState() => _FlagEditorState();
}

class _FlagEditorState extends State<FlagEditor>
    with DialogFeedback<FlagEditor> {
  late final keyField = TextEditingController(text: widget.flag?['key'] ?? ''),
      description = TextEditingController(
        text: widget.flag?['description'] ?? '',
      ),
      rollout = TextEditingController(
        text: '${widget.flag?['rollout_percentage'] ?? ''}',
      );
  late bool enabled = widget.flag?['is_enabled'] == true;
  @override
  void dispose() {
    keyField.dispose();
    description.dispose();
    rollout.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.flag == null ? 'Create feature flag' : 'Edit rollout rules',
    ),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dialogErrorMessage != null) Text(dialogErrorMessage!),
            TextField(
              controller: keyField,
              enabled: widget.flag == null,
              decoration: const InputDecoration(labelText: 'Feature key'),
            ),
            TextField(
              controller: description,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            SwitchListTile(
              title: const Text('Globally enabled'),
              value: enabled,
              onChanged: (v) => setState(() => enabled = v),
            ),
            TextField(
              controller: rollout,
              decoration: const InputDecoration(
                labelText: 'Rollout percentage (blank for all)',
              ),
              keyboardType: TextInputType.number,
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
        label: 'Save rules',
        onError: reportError,
        action: () async {
          final percent = rollout.text.trim().isEmpty
              ? null
              : int.tryParse(rollout.text);
          if (keyField.text.trim().isEmpty ||
              (rollout.text.isNotEmpty &&
                  (percent == null || percent < 0 || percent > 100))) {
            throw const FormatException(
              'Enter a key and a percentage from 0 to 100.',
            );
          }
          await widget.api.request(
            'PUT',
            'flags/${Uri.encodeComponent(keyField.text.trim())}',
            body: {
              'description': description.text,
              'is_enabled': enabled,
              'rollout_percentage': percent,
            },
          );
          if (context.mounted) Navigator.pop(context);
        },
      ),
    ],
  );
}

/// The ledger is authoritative. Detail/cancellation reload from the server;
/// never subtract a pending request optimistically from a displayed balance.
class WalletHistory extends StatefulWidget {
  const WalletHistory({super.key, required this.api});
  final StoreApi api;
  @override
  State<WalletHistory> createState() => _WalletHistoryState();
}

class _WalletHistoryState extends State<WalletHistory> {
  String status = 'all';
  int offset = 0;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      heading('Movement history'),
      Wrap(
        spacing: 8,
        children: [
          for (final s in [
            'all',
            'pending',
            'done',
            'failed',
            'cancelled',
            'reversed',
          ])
            ChoiceChip(
              label: Text(fieldName(s)),
              selected: status == s,
              onSelected: (_) => setState(() {
                status = s;
                offset = 0;
              }),
            ),
        ],
      ),
      LiveView(
        key: ValueKey('$status/$offset'),
        load: () => widget.api.request(
          'GET',
          'wallet/entries',
          query: {
            'limit': '20',
            'offset': '$offset',
            if (status != 'all') 'status': status,
          },
        ),
        builder: (data, refresh) => Column(
          children: [
            for (final e in rows(data))
              panel(
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    e['direction'] == 'credit'
                        ? Icons.south_west
                        : Icons.north_east,
                  ),
                  title: Text(
                    '${e['description']}'.isEmpty
                        ? '${e['kind']}'
                        : '${e['description']}',
                  ),
                  subtitle: Text(
                    '${e['status']} · ${day(e['created_at'])}\n${e['signed_amount']} ${e['wallet_currency']}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            MovementDetails(api: widget.api, id: '${e['id']}'),
                      ),
                    );
                    refresh();
                  },
                ),
              ),
            Wrap(
              spacing: 12,
              children: [
                if (offset > 0)
                  TextButton(
                    onPressed: () => setState(() => offset -= 20),
                    child: const Text('Previous'),
                  ),
                if (offset + 20 < (data['total'] as num))
                  TextButton(
                    onPressed: () => setState(() => offset += 20),
                    child: const Text('Next'),
                  ),
              ],
            ),
          ],
        ),
      ),
      LiveView(
        load: () => widget.api.request('GET', 'wallet/checkpoints'),
        builder: (data, _) => ExpansionTile(
          title: const Text('Balance archive'),
          subtitle: const Text(
            'Settled ledger checkpoints used to calculate the current balance.',
          ),
          children: [
            for (final c in rows(data))
              ListTile(
                title: Text('${c['balance']} ${c['currency'] ?? ''}'),
                subtitle: Text(
                  '${c['created_at']} · sequence ${c['sequence']}',
                ),
              ),
          ],
        ),
      ),
      ExchangeCalculator(api: widget.api),
    ],
  );
}

String fieldName(String value) => value == 'github'
    ? 'GitHub'
    : value.isEmpty
    ? ''
    : value[0].toUpperCase() + value.substring(1).replaceAll('_', ' ');

class MovementDetails extends StatelessWidget {
  const MovementDetails({super.key, required this.api, required this.id});
  final StoreApi api;
  final String id;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Movement receipt')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: LiveView(
        load: () => api.request('GET', 'wallet/entries/$id'),
        builder: (e, refresh) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading(
              '${e['description']}'.isEmpty
                  ? fieldName('${e['kind']}')
                  : '${e['description']}',
            ),
            StatusBadge(
              label: fieldName('${e['status']}'),
              status: '${e['status']}',
            ),
            panel(
              Column(
                children: [
                  for (final pair in {
                    'Requested': '${e['gross_amount']} ${e['currency']}',
                    'Fees': '${e['fee_total']} ${e['currency']}',
                    'Net': '${e['net_amount']} ${e['currency']}',
                    'Wallet movement':
                        '${e['signed_amount']} ${e['wallet_currency']}',
                    'Approval': fieldName('${e['approval']}'),
                    'Method': '${e['payment_method_name']}',
                    'Network': '${e['network_name']}',
                    'Destination': '${e['destination']}',
                    'Reference': '${e['reference']}',
                    'Created': '${e['created_at']}',
                    'Review note': '${e['review_note']}',
                  }.entries)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(pair.key),
                      subtitle: SelectableText(pair.value),
                    ),
                ],
              ),
            ),
            heading('Itemised charges'),
            if (rows(e['charges']).isEmpty)
              const Text('No charges on this movement.'),
            for (final c in rows(e['charges']))
              ListTile(
                title: Text('${c['label']}'),
                subtitle: Text(
                  c['absorbed'] == true
                      ? 'Paid by the store'
                      : 'Charged to this movement',
                ),
                trailing: Text('${c['amount']} ${e['currency']}'),
              ),
            if (e['status'] == 'pending')
              ActionButton(
                label: 'Cancel request',
                secondary: true,
                action: () async {
                  await showDialog<void>(
                    context: context,
                    builder: (_) => EntryDialog(
                      title: 'Cancel pending movement',
                      fields: const {'reason': ''},
                      labels: const {'reason': 'Reason for cancelling'},
                      submit: (v) async {
                        await api.request(
                          'POST',
                          'wallet/entries/$id/cancel',
                          body: v,
                        );
                      },
                    ),
                  );
                  refresh();
                },
              ),
          ],
        ),
      ),
    ),
  );
}

class ExchangeCalculator extends StatefulWidget {
  const ExchangeCalculator({super.key, required this.api});
  final StoreApi api;
  @override
  State<ExchangeCalculator> createState() => _ExchangeCalculatorState();
}

class _ExchangeCalculatorState extends State<ExchangeCalculator> {
  final amount = TextEditingController(text: '100');
  String? pair;
  String direction = 'credit';
  dynamic result;
  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiveView(
    load: () => widget.api.request('GET', 'wallet/rates'),
    builder: (data, _) => panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            'Currency calculator',
            'An estimate using the published rate and spread. This does not move money.',
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: pair,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Currency pair'),
            items: rows(data)
                .map(
                  (r) => DropdownMenuItem(
                    value: '${r['base']}/${r['quote']}',
                    child: Text(
                      '${r['base']} → ${r['quote']} · rate ${r['rate']}',
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) => setState(() {
              pair = v;
              result = null;
            }),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Source amount'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: direction,
            decoration: const InputDecoration(
              labelText: 'Conversion direction',
            ),
            items: const [
              DropdownMenuItem(value: 'credit', child: Text('Money arriving')),
              DropdownMenuItem(value: 'debit', child: Text('Money leaving')),
            ],
            onChanged: (v) => setState(() => direction = v!),
          ),
          const SizedBox(height: 16),
          ActionButton(
            label: 'Calculate conversion',
            secondary: true,
            action: () async {
              if (pair == null) {
                throw const FormatException('Choose a currency pair.');
              }
              final parts = pair!.split('/');
              final value = await widget.api.request(
                'GET',
                'wallet/exchange',
                query: {
                  'base': parts[0],
                  'quote': parts[1],
                  'amount': amount.text.trim(),
                  'direction': direction,
                },
              );
              setState(() => result = value);
            },
          ),
          if (result != null) ...[
            heading('Conversion estimate'),
            for (final k in [
              'converted',
              'effective_rate',
              'margin_percent',
              'base',
              'quote',
            ])
              if (result[k] != null)
                ListTile(
                  title: Text(fieldName(k)),
                  trailing: Text('${result[k]}'),
                ),
          ],
        ],
      ),
    ),
  );
}

class CatalogueExplorer extends StatefulWidget {
  const CatalogueExplorer({super.key, required this.api});
  final StoreApi api;
  @override
  State<CatalogueExplorer> createState() => _CatalogueExplorerState();
}

class _CatalogueExplorerState extends State<CatalogueExplorer> {
  String section = 'collections';
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      heading(
        'Explore the collection',
        'Browse the people, brands and curated collections behind the catalogue.',
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final s in ['collections', 'brands', 'sellers', 'listings'])
            ChoiceChip(
              label: Text(fieldName(s)),
              selected: section == s,
              onSelected: (_) => setState(() => section = s),
            ),
        ],
      ),
      LiveView(
        key: ValueKey(section),
        load: () => widget.api.request('GET', 'shop/$section'),
        builder: (data, _) => Column(
          children: [
            for (final item in rows(data))
              panel(
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${item['name'] ?? item['title'] ?? item['key']}',
                  ),
                  subtitle: Text('${item['description'] ?? ''}'),
                  trailing: const Icon(Icons.arrow_forward),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => CatalogueDetail(
                        api: widget.api,
                        kind: section,
                        item: item,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class CatalogueDetail extends StatelessWidget {
  const CatalogueDetail({
    super.key,
    required this.api,
    required this.kind,
    required this.item,
  });
  final StoreApi api;
  final String kind;
  final Map<String, dynamic> item;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('${item['name'] ?? item['title'] ?? item['key']}'),
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            '${item['name'] ?? item['title'] ?? item['key']}',
            '${item['description'] ?? ''}',
          ),
          LiveView(
            load: () async {
              if (kind == 'collections' || kind == 'listings') {
                return api.request(
                  'GET',
                  'shop/$kind/${item[kind == 'listings' ? 'key' : 'slug']}',
                );
              }
              return api.request(
                'GET',
                'shop/products',
                query: {
                  kind == 'brands' ? 'brand' : 'seller': '${item['slug']}',
                  'limit': '100',
                },
              );
            },
            builder: (data, _) => Column(
              children: [
                for (final p in rows(
                  data is Map && data['products'] != null
                      ? data['products']
                      : data,
                ))
                  panel(
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading:
                          p['image'] is String && '${p['image']}'.isNotEmpty
                          ? Image.network(
                              '${p['image']}',
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.shopping_bag_outlined),
                            )
                          : const Icon(Icons.shopping_bag_outlined),
                      title: Text('${p['name']}'),
                      subtitle: Text(money(p['price'])),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ProductScreen(
                            api: api,
                            slug: '${p['slug']}',
                            onCartChanged: () {},
                            ensureLogin: () async {
                              if (api.token != null) return true;
                              await showDialog<bool>(
                                context: context,
                                builder: (_) => AuthDialog(api: api),
                              );
                              return api.token != null;
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class MyReviews extends StatelessWidget {
  const MyReviews({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () =>
        api.request('GET', 'shop/reviews/mine', query: {'limit': '100'}),
    builder: (data, refresh) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Your reviews',
          'Edit your review from the product page. Withdrawn reviews stop appearing publicly.',
        ),
        if (rows(data).isEmpty)
          const Text('You have not reviewed a product yet.'),
        for (final r in rows(data))
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(
                  '${r['title']}',
                  '${r['rating']} of 5 · ${r['status'] == 'approved' ? 'Published' : 'Awaiting moderation'}',
                ),
                Text('${r['body']}'),
                Text(day(r['created_at'])),
                Wrap(
                  spacing: 12,
                  children: [
                    ActionButton(
                      label: 'Open product',
                      action: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => ProductScreen(
                              api: api,
                              slug: '${r['product']}',
                              ensureLogin: () async => api.token != null,
                              onCartChanged: () {},
                            ),
                          ),
                        );
                        refresh();
                      },
                    ),
                    ActionButton(
                      label: 'Withdraw review',
                      secondary: true,
                      action: () async {
                        await api.request(
                          'DELETE',
                          'shop/products/${r['product']}/reviews',
                        );
                        refresh();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Password recovery uses the package's deliberately non-enumerating response.
/// The code and challenge must both be presented before a password can change.
class PasswordRecovery extends StatefulWidget {
  const PasswordRecovery({super.key, required this.api});
  final StoreApi api;
  @override
  State<PasswordRecovery> createState() => _PasswordRecoveryState();
}

class _PasswordRecoveryState extends State<PasswordRecovery>
    with DialogFeedback<PasswordRecovery> {
  final email = TextEditingController(),
      code = TextEditingController(),
      password = TextEditingController();
  String? ticket;
  bool completed = false;
  @override
  void dispose() {
    email.dispose();
    code.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(completed ? 'Password updated' : 'Reset your password'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ?dialogError,
            if (completed)
              const Text('You can now sign in with your new password.')
            else if (ticket == null) ...[
              const Text(
                'If this email belongs to an account, we will send a reset code.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: email,
                decoration: const InputDecoration(labelText: 'Account email'),
                keyboardType: TextInputType.emailAddress,
              ),
            ] else ...[
              const Text(
                'Enter the code from your email and choose a new password.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: code,
                decoration: const InputDecoration(labelText: 'Reset code'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password'),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(completed ? 'Back to sign in' : 'Cancel'),
      ),
      if (!completed)
        ActionButton(
          label: ticket == null ? 'Send reset code' : 'Save new password',
          onError: reportError,
          action: () async {
            if (ticket == null) {
              final data = record(
                await widget.api.request(
                  'POST',
                  'auth/password/forgot',
                  body: {'email': email.text.trim()},
                ),
              );
              setState(() => ticket = '${data['ticket']}');
            } else {
              await widget.api.request(
                'POST',
                'auth/password/reset',
                body: {
                  'ticket': ticket,
                  'code': code.text.trim(),
                  'password': password.text,
                },
              );
              setState(() => completed = true);
            }
          },
        ),
    ],
  );
}

class SocialConnections extends StatelessWidget {
  const SocialConnections({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'demo/connections'),
    builder: (data, refresh) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Sign in with your provider',
          'The provider verifies your identity. The storefront receives credentials only through the package’s same-origin callback exchange.',
        ),
        for (final provider in rows(data))
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(
                  fieldName('${provider['provider']}'),
                  provider['linked'] == true
                      ? 'Connected as ${provider['display_name']}'
                      : 'No linked account',
                ),
                Text(
                  provider['configured'] == true
                      ? 'Provider client configured.'
                      : 'Sandbox client credentials still need configuration.',
                ),
                const SizedBox(height: 12),
                ActionButton(
                  label:
                      'Continue with ${fieldName('${provider['provider']}')}',
                  action: () async {
                    openProvider('${provider['provider']}');
                  },
                ),
              ],
            ),
          ),
        TextButton(
          onPressed: refresh,
          child: const Text('Refresh connections'),
        ),
      ],
    ),
  );
}

void openProvider(String name) {
  final url = Uri.parse('${StoreApi.baseUrl}/api/v1/oauth/$name/start').replace(
    queryParameters: {'next': '/demo/social-return?origin=${Uri.base.origin}'},
  );
  openSocial('$url');
}

class ContentNavigation extends StatelessWidget {
  const ContentNavigation({super.key, required this.api, required this.onPage});
  final StoreApi api;
  final ValueChanged<String> onPage;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'cms/menus'),
    builder: (menus, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final menu in rows(menus))
          LiveView(
            load: () => api.request('GET', 'cms/menus/${menu['id']}'),
            builder: (data, _) => Wrap(
              spacing: 12,
              children: [
                for (final item in rows(data['items'])) ...links(item),
              ],
            ),
          ),
      ],
    ),
  );
  List<Widget> links(Map<String, dynamic> item) => [
    TextButton(
      onPressed: () {
        if (item['page'] != null) {
          onPage('${item['page']}');
        } else if (item['url'] != null) {
          launchUrl(
            Uri.parse(StoreApi.baseUrl).resolve('${item['url']}'),
            webOnlyWindowName: item['new_tab'] == true ? '_blank' : '_self',
          );
        }
      },
      child: Text('${item['label']}'),
    ),
    for (final child in rows(item['children'])) ...links(child),
  ];
}

class SystemStatus extends StatelessWidget {
  const SystemStatus({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () async => [
      await api.request('GET', 'health/live'),
      await api.request('GET', 'health/ready'),
      await api.request('GET', 'demo/transport-health'),
    ],
    builder: (data, refresh) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Service status',
          'These probes call the running services. gRPC is checked by the backend through its native client.',
        ),
        for (var i = 0; i < 3; i++)
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(
                  [
                    'API liveness',
                    'Database readiness',
                    'Native gRPC readiness',
                  ][i],
                ),
                Text('${data[i]['status']}'),
                for (final check in record(data[i]['checks']).entries)
                  ListTile(
                    title: Text(check.key),
                    trailing: Text('${check.value}'),
                  ),
              ],
            ),
          ),
        ActionButton(
          label: 'Check services again',
          secondary: true,
          action: () async => refresh(),
        ),
      ],
    ),
  );
}

/// A real behavioural flag example. The same user can see a new collection
/// appear/disappear after global rules or their override change on the server.
class FlagExperience extends StatelessWidget {
  const FlagExperience({super.key, required this.api});
  final StoreApi api;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'flags/me'),
    builder: (data, refresh) => panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            'Your feature preview',
            'This experience follows your account’s evaluated rollout rules.',
          ),
          if (rows(data).any(
            (f) => f['key'] == 'seasonal-launch' && f['enabled'] == true,
          )) ...[
            const Text(
              'The seasonal collection is open for you.',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            ActionButton(
              label: 'Explore the seasonal edit',
              action: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Seasonal edit')),
                      body: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: CatalogueExplorer(api: api),
                      ),
                    ),
                  ),
                );
              },
            ),
          ] else
            const Text(
              'The seasonal collection is not available to this account yet.',
            ),
          TextButton(
            onPressed: refresh,
            child: const Text('Refresh my experience'),
          ),
        ],
      ),
    ),
  );
}

class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key, required this.api});
  final StoreApi api;
  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog>
    with DialogFeedback<ChangePasswordDialog> {
  final current = TextEditingController(),
      next = TextEditingController(),
      repeat = TextEditingController();
  @override
  void dispose() {
    current.dispose();
    next.dispose();
    repeat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Change your password'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ?dialogError,
            const Text(
              'Confirm your current password before choosing a replacement.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: current,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: next,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: repeat,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Repeat new password',
              ),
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
        label: 'Update password',
        onError: reportError,
        action: () async {
          if (next.text != repeat.text) {
            throw const FormatException('The new passwords do not match.');
          }
          await widget.api.request(
            'POST',
            'auth/password/change',
            body: {'current_password': current.text, 'new_password': next.text},
          );
          if (context.mounted) Navigator.pop(context);
        },
      ),
    ],
  );
}

/// Hosted payments are offered by the deployment, not hard-coded by the UI.
/// A successful browser return is never proof that the ledger was settled.
class GatewayDeposits extends StatefulWidget {
  const GatewayDeposits({super.key, required this.api});
  final StoreApi api;
  @override
  State<GatewayDeposits> createState() => _GatewayDepositsState();
}

class _GatewayDepositsState extends State<GatewayDeposits> {
  final amount = TextEditingController();
  String? method, currency;
  dynamic quote, payment;
  String? quotedInput, reference, referenceInput;
  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  String signature() => '$method/$currency/${amount.text.trim()}';
  @override
  Widget build(BuildContext context) => LiveView(
    load: () async => [
      await widget.api.request('GET', 'wallet/gateways'),
      await widget.api.request('GET', 'wallet/methods'),
    ],
    builder: (data, _) {
      final gateways = rows(data[0]);
      final selected = rows(data[1])
          .where((m) => m['code'] == method)
          .firstOrNull;
      final currencies = rows(selected?['currencies']);
      return panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading(
              'Pay through a provider',
              'Top up your wallet with a hosted payment. Your balance changes only after server verification.',
            ),
            if (gateways.isEmpty)
              const Text(
                'Online top-ups are not available yet. You can use the bank deposit request or contact customer care.',
              ),
            if (gateways.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: method,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Payment provider',
                ),
                items: gateways
                    .map(
                      (g) => DropdownMenuItem(
                        value: '${g['code']}',
                        child: Text('${g['label']}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() {
                  method = v;
                  currency =
                      '${rows(rows(data[1]).where((m) => m['code'] == v).firstOrNull?['currencies']).firstOrNull?['currency'] ?? 'IRR'}';
                  quote = null;
                  payment = null;
                  reference = null;
                }),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey(method),
                initialValue: currency,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Payment currency',
                ),
                items: currencies
                    .map(
                      (c) => DropdownMenuItem(
                        value: '${c['currency']}',
                        child: Text('${c['currency']}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() {
                  currency = v;
                  quote = null;
                  payment = null;
                }),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Amount in ${currency ?? 'selected currency'}',
                ),
                onChanged: (_) => setState(() {
                  quote = null;
                  payment = null;
                }),
              ),
              const SizedBox(height: 16),
              ActionButton(
                label: 'Review provider fees',
                secondary: true,
                action: () async {
                  if (method == null || numeric(amount.text) <= 0) {
                    throw const FormatException(
                      'Choose a provider and enter a positive amount.',
                    );
                  }
                  final value = await widget.api.request(
                    'POST',
                    'wallet/quotes',
                    body: {
                      'method': method,
                      'direction': 'credit',
                      'amount': amount.text.trim(),
                      'currency': currency,
                    },
                  );
                  setState(() {
                    quote = value;
                    quotedInput = signature();
                  });
                },
              ),
              if (quote != null) ...[
                heading('Review your top-up'),
                Text('Requested: ${quote['gross']} ${quote['currency']}'),
                Text('Fees: ${quote['fee_total']} ${quote['currency']}'),
                Text(
                  'Wallet credit: ${quote['wallet_amount']} ${quote['wallet_currency']}',
                ),
                for (final c in rows(quote['charges']))
                  ListTile(
                    title: Text('${c['label']}'),
                    trailing: Text('${c['amount']}'),
                  ),
              ],
              const SizedBox(height: 16),
              ActionButton(
                label: 'Create hosted top-up',
                action: () async {
                  if (quote == null || quotedInput != signature()) {
                    throw const FormatException(
                      'Review the current fees before continuing.',
                    );
                  }
                  if (referenceInput != signature()) {
                    referenceInput = signature();
                    reference =
                        'hosted-${DateTime.now().microsecondsSinceEpoch}';
                  }
                  final value = await widget.api.request(
                    'POST',
                    'wallet/gateways/$method/deposits',
                    body: {
                      'amount': amount.text.trim(),
                      'currency': currency,
                      'reference': reference,
                      'description': 'Storefront hosted top-up',
                    },
                  );
                  setState(() => payment = value);
                },
              ),
              if (payment != null) ...[
                heading(
                  'Top-up ${fieldName('${record(payment['entry'])['status']}')}',
                ),
                Text('Reference: ${record(payment['entry'])['reference']}'),
                if (payment['redirect'] is Map)
                  ActionButton(
                    label: 'Continue to payment provider',
                    action: () async {
                      final redirect = record(payment['redirect']);
                      if (redirect['method'] == 'POST') {
                        submitGateway(
                          '${redirect['url']}',
                          record(redirect['fields'])
                              .map((k, v) => MapEntry(k, '$v')),
                        );
                      } else {
                        await launchUrl(
                          Uri.parse('${redirect['url']}'),
                          webOnlyWindowName: '_blank',
                        );
                      }
                    },
                  ),
                ActionButton(
                  label: 'Check payment status',
                  secondary: true,
                  action: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => MovementDetails(
                          api: widget.api,
                          id: '${record(payment['entry'])['id']}',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ],
        ),
      );
    },
  );
}

class GatewayReturnStatus extends StatelessWidget {
  const GatewayReturnStatus({
    super.key,
    required this.api,
    required this.entry,
  });
  final StoreApi api;
  final String entry;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'wallet/entries/$entry'),
    builder: (data, refresh) => panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            data['status'] == 'done'
                ? 'Your top-up is confirmed'
                : data['status'] == 'pending'
                ? 'Your top-up is awaiting confirmation'
                : 'Your top-up was not completed',
            'This status comes from your wallet ledger.',
          ),
          StatusBadge(
            label: fieldName('${data['status']}'),
            status: '${data['status']}',
          ),
          Text('Reference: ${data['reference']}'),
          const SizedBox(height: 16),
          ActionButton(
            label: 'Refresh payment status',
            secondary: true,
            action: () async => refresh(),
          ),
          ActionButton(
            label: 'Open receipt',
            action: () async {
              await Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => MovementDetails(api: api, id: entry),
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({super.key, required this.api, required this.profile});
  final StoreApi api;
  final Map<String, dynamic> profile;
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor>
    with DialogFeedback<ProfileEditor> {
  late final fields = {
    for (final key in [
      'display_name',
      'avatar_url',
      'bio',
      'locale',
      'timezone',
    ])
      key: TextEditingController(text: '${widget.profile[key] ?? ''}'),
  };
  late bool marketing = widget.profile['marketing_opt_in'] == true;
  late DateTime? birthday = DateTime.tryParse(
    '${widget.profile['date_of_birth'] ?? ''}',
  );
  @override
  void dispose() {
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Your profile'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ?dialogError,
            for (final field in fields.entries) ...[
              TextField(
                controller: field.value,
                maxLines: field.key == 'bio' ? 3 : 1,
                decoration: InputDecoration(
                  labelText: {
                    'display_name': 'Display name',
                    'avatar_url': 'Avatar image URL',
                    'bio': 'A little about you',
                    'locale': 'Preferred locale',
                    'timezone': 'Time zone',
                  }[field.key],
                ),
              ),
              const SizedBox(height: 16),
            ],
            Wrap(
              spacing: 12,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(
                    birthday == null
                        ? 'Add date of birth'
                        : day(birthday!.toIso8601String()),
                  ),
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: birthday ?? DateTime(1995),
                      firstDate: DateTime(1900),
                      lastDate: DateTime.now(),
                    );
                    if (date != null) setState(() => birthday = date);
                  },
                ),
                if (birthday != null)
                  TextButton(
                    onPressed: () => setState(() => birthday = null),
                    child: const Text('Clear birthday'),
                  ),
              ],
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Send me news and collection updates'),
              value: marketing,
              onChanged: (value) => setState(() => marketing = value ?? false),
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
        label: 'Save profile',
        onError: reportError,
        action: () async {
          await widget.api.request(
            'PATCH',
            'users/me/profile',
            body: {
              for (final field in fields.entries)
                field.key: field.value.text.trim(),
              'date_of_birth': birthday == null
                  ? ''
                  : day(birthday!.toIso8601String()),
              'marketing_opt_in': marketing,
            },
          );
          if (context.mounted) Navigator.pop(context);
        },
      ),
    ],
  );
}
