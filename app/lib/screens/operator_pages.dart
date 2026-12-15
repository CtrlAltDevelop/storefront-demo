import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/store_api.dart';
import '../design/store_design.dart';
import 'commerce.dart';
import 'feature_pages.dart' show fieldName;
import 'package_workspace.dart' show ContentBrowser;

/// The role gate is presentation only. Every request is independently authorised
/// by the package or the explicit demo adapter on the server.
class OperatorGate extends StatelessWidget {
  const OperatorGate({super.key, required this.api, required this.child});
  final StoreApi api;
  final Widget child;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => api.request('GET', 'users/me'),
    builder: (user, _) => user['is_staff'] == true
        ? child
        : panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(
                  'Operator access',
                  'Switch to the local operator account to manage the store.',
                ),
                const Text(
                  'Customer accounts cannot read or change back-office records.',
                ),
              ],
            ),
          ),
  );
}

class FinanceDesk extends StatefulWidget {
  const FinanceDesk({super.key, required this.api});
  final StoreApi api;
  @override
  State<FinanceDesk> createState() => _FinanceDeskState();
}

class _FinanceDeskState extends State<FinanceDesk> {
  StoreApi get api => widget.api;
  String section = 'review';
  int offset = 0;
  @override
  Widget build(BuildContext context) => OperatorGate(
    api: api,
    child: LiveView(
      key: ValueKey('$section/$offset'),
      load: () => api.request(
        'GET',
        'demo/operator/finance',
        query: {'offset': '$offset'},
      ),
      builder: (data, refresh) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            'Financial operations',
            'Review requests before applying them. Approval and settlement are separate decisions.',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tab in {
                'review': 'Review queue',
                'history': 'Recent movements',
                'wallets': 'Wallet controls',
              }.entries)
                ChoiceChip(
                  label: Text(tab.value),
                  selected: section == tab.key,
                  onSelected: (_) => setState(() {
                    section = tab.key;
                    offset = 0;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (section == 'review')
            Text(
              '${data['queue_count'] ?? rows(data['queue']).length} requests awaiting review',
            ),
          if (section == 'review' && rows(data['queue']).isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('No requests are waiting for a decision.'),
            ),
          for (final e in rows(
            section == 'review'
                ? data['queue']
                : section == 'history'
                ? data['entries']
                : [],
          ))
            panel(
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  '${e['description']}'.isEmpty
                      ? fieldName('${e['kind']}')
                      : '${e['description']}',
                ),
                subtitle: Text(
                  '${displayAmount(e['amount'], e['wallet_currency'])} · ${fieldName('${e['status']}')} · ${fieldName('${e['approval']}')}',
                ),
                children: [
                  ListTile(
                    title: const Text('Reference'),
                    subtitle: SelectableText('${e['reference']}'),
                  ),
                  ListTile(
                    title: const Text('Method / destination'),
                    subtitle: Text(
                      '${e['payment_method_name']} / ${e['destination']}',
                    ),
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      if (e['status'] == 'pending' &&
                          e['approval'] == 'requested') ...[
                        decision(
                          context,
                          refresh,
                          e,
                          'approve',
                          'Apply request',
                        ),
                        decision(
                          context,
                          refresh,
                          e,
                          'reject',
                          'Reject request',
                        ),
                      ],
                      if (e['status'] == 'pending') ...[
                        decision(
                          context,
                          refresh,
                          e,
                          'settle',
                          'Confirm settlement',
                        ),
                        decision(context, refresh, e, 'fail', 'Mark failed'),
                        decision(
                          context,
                          refresh,
                          e,
                          'expire',
                          'Expire request',
                        ),
                      ],
                      if (e['status'] == 'done')
                        decision(
                          context,
                          refresh,
                          e,
                          'reverse',
                          'Reverse movement',
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          if (section == 'wallets')
            heading(
              'Wallet controls',
              'Frozen wallets can receive money but cannot pay out. Closing requires zero balance and no pending movements.',
            ),
          for (final wallet in rows(
            section == 'wallets' ? data['wallets'] : [],
          ))
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${wallet['username']}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text('${wallet['status']} · ${wallet['currency']}'),
                  Wrap(
                    spacing: 12,
                    children: [
                      for (final status in ['active', 'frozen', 'closed'])
                        if (wallet['status'] != status &&
                            wallet['status'] != 'closed')
                          ActionButton(
                            label: status == 'active'
                                ? 'Unfreeze'
                                : status == 'frozen'
                                ? 'Freeze'
                                : 'Close wallet',
                            secondary: true,
                            action: () async {
                              await showDialog<void>(
                                context: context,
                                builder: (_) => EntryDialog(
                                  title: 'Set wallet to $status',
                                  fields: const {'reason': ''},
                                  labels: const {
                                    'reason': 'Reason for this change',
                                  },
                                  submit: (v) async {
                                    await api.request(
                                      'POST',
                                      'demo/operator/wallets/${wallet['id']}/status',
                                      body: {
                                        'status': status,
                                        'reason': v['reason'],
                                      },
                                    );
                                  },
                                ),
                              );
                              refresh();
                            },
                          ),
                      ActionButton(
                        label: 'Balance adjustment',
                        secondary: true,
                        action: () async {
                          await showDialog<void>(
                            context: context,
                            builder: (_) => AdjustmentDialog(
                              api: api,
                              account: '${wallet['account']}',
                            ),
                          );
                          refresh();
                        },
                      ),
                    ],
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
              if (offset + 25 <
                  (section == 'review'
                      ? data['queue_count'] ?? 0
                      : section == 'history'
                      ? data['entry_count'] ?? 0
                      : data['wallet_count'] ?? 0))
                TextButton(
                  onPressed: () => setState(() => offset += 25),
                  child: const Text('Next'),
                ),
            ],
          ),
        ],
      ),
    ),
  );
  Widget decision(
    BuildContext context,
    VoidCallback refresh,
    Map<String, dynamic> entry,
    String action,
    String label,
  ) => ActionButton(
    label: label,
    secondary: action != 'approve',
    action: () async {
      await showDialog<void>(
        context: context,
        builder: (_) => EntryDialog(
          title: label,
          fields: {
            'reason': '',
            if (action == 'settle') 'external_reference': '',
          },
          labels: const {
            'reason': 'Decision reason',
            'external_reference': 'Bank or processor reference',
          },
          optional: const {'external_reference'},
          submit: (v) async {
            await api.request(
              'POST',
              'demo/operator/movements/${entry['id']}/decision',
              body: {...v, 'action': action},
            );
          },
        ),
      );
      refresh();
    },
  );
}

class AdjustmentDialog extends StatefulWidget {
  const AdjustmentDialog({super.key, required this.api, required this.account});
  final StoreApi api;
  final String account;
  @override
  State<AdjustmentDialog> createState() => _AdjustmentDialogState();
}

class _AdjustmentDialogState extends State<AdjustmentDialog>
    with DialogFeedback<AdjustmentDialog> {
  final amount = TextEditingController(), reason = TextEditingController();
  String kind = 'bonus';
  late final reference = 'adjust-${DateTime.now().microsecondsSinceEpoch}';
  @override
  void dispose() {
    amount.dispose();
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Balance adjustment'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?dialogError,
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: kind,
              decoration: const InputDecoration(labelText: 'Adjustment type'),
              items: [
                for (final k in [
                  'bonus',
                  'fee',
                  'adjustment_credit',
                  'adjustment_debit',
                ])
                  DropdownMenuItem(value: k, child: Text(fieldName(k))),
              ],
              onChanged: (v) => setState(() => kind = v!),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: amount,
              decoration: const InputDecoration(
                labelText: 'Amount in wallet currency',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reason,
              decoration: const InputDecoration(
                labelText: 'Reason for the audit record',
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
        label: 'Record adjustment',
        onError: reportError,
        action: () async {
          await widget.api.request(
            'POST',
            'demo/operator/adjustments',
            body: {
              'account': widget.account,
              'kind': kind,
              'amount': amount.text.trim(),
              'reason': reason.text.trim(),
              'reference': reference,
            },
          );
          if (context.mounted) Navigator.pop(context);
        },
      ),
    ],
  );
}

class OrderDesk extends StatefulWidget {
  const OrderDesk({super.key, required this.api});
  final StoreApi api;
  @override
  State<OrderDesk> createState() => _OrderDeskState();
}

class _OrderDeskState extends State<OrderDesk> {
  String status = 'all', search = '';
  int offset = 0;
  final searchField = TextEditingController();
  @override
  void dispose() {
    searchField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OperatorGate(
    api: widget.api,
    child: LiveView(
      key: ValueKey('$status/$search/$offset'),
      load: () => widget.api.request(
        'GET',
        'demo/operator/orders',
        query: {
          'offset': '$offset',
          if (status != 'all') 'status': status,
          if (search.isNotEmpty) 'search': search,
        },
      ),
      builder: (data, refresh) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            'Order fulfilment',
            'Process a paid order, dispatch it with tracking and confirm delivery.',
          ),
          TextField(
            controller: searchField,
            decoration: const InputDecoration(
              labelText: 'Search order or customer',
            ),
            onSubmitted: (v) => setState(() {
              search = v.trim();
              offset = 0;
            }),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final s in [
                'all',
                'pending',
                'paid',
                'processing',
                'shipped',
                'completed',
                'cancelled',
                'refunded',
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
          for (final o in rows(
            data,
          ).where((o) => status == 'all' || o['status'] == status))
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${o['number']}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${o['account']} · ${displayAmount(o['total'], o['currency'])}',
                  ),
                  StatusBadge(
                    label: fieldName('${o['status']}'),
                    status: '${o['status']}',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final action in switch (o['status']) {
                        'pending' => ['settle', 'cancel'],
                        'paid' => ['process', 'refund'],
                        'processing' => ['ship', 'refund'],
                        'shipped' => ['complete', 'refund'],
                        'completed' => ['refund'],
                        _ => <String>[],
                      })
                        ActionButton(
                          label: {
                            'settle': 'Confirm manual payment',
                            'process': 'Start picking',
                            'ship': 'Dispatch order',
                            'complete': 'Confirm delivery',
                            'cancel': 'Cancel order',
                            'refund': 'Refund order',
                          }[action]!,
                          secondary: ['cancel', 'refund'].contains(action),
                          action: () async {
                            await showDialog<void>(
                              context: context,
                              builder: (_) => EntryDialog(
                                title: fieldName(action),
                                fields: {
                                  'reason': '',
                                  if (action == 'ship')
                                    ...'carrier,tracking_number,tracking_url'
                                        .split(',')
                                        .asMap()
                                        .map((_, v) => MapEntry(v, '')),
                                },
                                labels: const {
                                  'reason': 'Operator note',
                                  'carrier': 'Carrier',
                                  'tracking_number': 'Tracking number',
                                  'tracking_url': 'Tracking URL',
                                },
                                optional: const {
                                  'reason',
                                  'carrier',
                                  'tracking_number',
                                  'tracking_url',
                                },
                                submit: (v) async {
                                  await widget.api.request(
                                    'POST',
                                    'demo/operator/orders/${o['number']}/decision',
                                    body: {...v, 'action': action},
                                  );
                                },
                              ),
                            );
                            refresh();
                          },
                        ),
                    ],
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
              if (offset + 25 < (data['total'] as num))
                TextButton(
                  onPressed: () => setState(() => offset += 25),
                  child: const Text('Next'),
                ),
            ],
          ),
          const EditorialLinks(area: 'shop'),
        ],
      ),
    ),
  );
}

/// Editorial forms are the package's real, model-aware editor, rather than a
/// duplicate generic CRUD API. Deep links enter the exact editorial workflow.
class EditorialLinks extends StatelessWidget {
  const EditorialLinks({super.key, required this.area});
  final String area;
  @override
  Widget build(BuildContext context) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          area == 'cms' ? 'Editorial studio' : 'Catalogue studio',
          'Open the package editor in a separate tab. It uses its own authenticated operator session.',
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final e
                in (area == 'cms'
                        ? {
                            'cms/page/': 'Pages & publishing',
                            'cms/section/': 'Shared sections',
                            'cms/menu/': 'Navigation menus',
                            'cms/sitesettings/': 'Site & SEO settings',
                            'cms/siteevent/': 'Site events',
                          }
                        : {
                            'shop/product/': 'Products & variants',
                            'shop/category/': 'Category attributes',
                            'shop/productoffer/': 'Seller offers',
                            'shop/seller/': 'Sellers',
                            'shop/brand/': 'Brands',
                            'shop/collection/': 'Curated collections',
                            'shop/discount/': 'Campaign discounts',
                            'shop/coupon/': 'Coupons',
                            'shop/review/': 'Review moderation',
                            'shop/shippingmethod/': 'Delivery methods',
                            'wallet/paymentmethod/': 'Payment methods & fees',
                            'wallet/exchangerate/': 'Exchange rates',
                          })
                    .entries)
              OutlinedButton.icon(
                icon: const Icon(Icons.open_in_new),
                label: Text(e.value),
                onPressed: () => launchUrl(
                  Uri.parse('${StoreApi.baseUrl}/admin/${e.key}'),
                  webOnlyWindowName: '_blank',
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class SupportDesk extends StatefulWidget {
  const SupportDesk({super.key, required this.api});
  final StoreApi api;
  @override
  State<SupportDesk> createState() => _SupportDeskState();
}

class _SupportDeskState extends State<SupportDesk> {
  String status = '', queue = 'all', kind = 'ticket';
  int offset = 0;
  @override
  Widget build(BuildContext context) => OperatorGate(
    api: widget.api,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LiveView(
          load: () => widget.api.request('GET', 'support/stats'),
          builder: (data, _) => panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Support desk'),
                for (final e in record(data).entries)
                  if (e.value is! Map && e.value is! List)
                    Text('${fieldName(e.key)}: ${e.value ?? 'Not rated yet'}'),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final s in [
              '',
              'open',
              'pending',
              'on_hold',
              'resolved',
              'closed',
            ])
              ChoiceChip(
                label: Text(s.isEmpty ? 'All tickets' : fieldName(s)),
                selected: status == s,
                onSelected: (_) => setState(() => status = s),
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in {
              'all': 'All assignments',
              'unassigned': 'Unassigned',
              'mine': 'Assigned to me',
              'breached': 'SLA breached',
            }.entries)
              ChoiceChip(
                label: Text(q.value),
                selected: queue == q.key,
                onSelected: (_) => setState(() {
                  queue = q.key;
                  offset = 0;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final k in ['ticket', 'chat'])
              ChoiceChip(
                label: Text(k == 'ticket' ? 'Tickets' : 'Live chats'),
                selected: kind == k,
                onSelected: (_) => setState(() {
                  kind = k;
                  offset = 0;
                }),
              ),
          ],
        ),
        LiveView(
          key: ValueKey('$status/$queue/$kind/$offset'),
          load: () => widget.api.request(
            'GET',
            'support',
            query: {
              'kind': kind,
              if (status.isNotEmpty) 'status': status,
              if (queue == 'unassigned') 'unassigned': 'true',
              if (queue == 'mine') 'mine': 'true',
              if (queue == 'breached') 'breached': 'true',
              'limit': '25',
              'offset': '$offset',
            },
          ),
          builder: (data, refresh) => Column(
            children: [
              for (final t in rows(data))
                panel(
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${t['subject']}'),
                    subtitle: Text(
                      '${t['reference']} · ${t['status']} · ${t['priority']}\n${record(t['assignee'])['username'] ?? 'Unassigned'}${record(t['sla'])['breached'] == true ? ' · SLA breached' : ''}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              ConversationScreen(api: widget.api, ticket: t),
                        ),
                      );
                      refresh();
                    },
                  ),
                ),
              if (rows(data).isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No conversations match this queue.'),
                ),
              Wrap(
                spacing: 12,
                children: [
                  if (offset > 0)
                    TextButton(
                      onPressed: () => setState(() => offset -= 25),
                      child: const Text('Previous'),
                    ),
                  if (offset + 25 < (data['total'] as num))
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
    ),
  );
}

class TicketControls extends StatelessWidget {
  const TicketControls({
    super.key,
    required this.api,
    required this.ticket,
    required this.refresh,
  });
  final StoreApi api;
  final Map<String, dynamic> ticket;
  final VoidCallback refresh;
  @override
  Widget build(BuildContext context) => LiveView(
    load: () async => [
      await api.request('GET', 'support/tags'),
      await api.request('GET', 'support/canned-replies'),
      await api.request('GET', 'demo/directory'),
    ],
    builder: (data, _) => panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TicketParticipants(api: api, ticket: ticket, refresh: refresh),
          heading(
            'Desk controls',
            record(ticket['sla'])['breached'] == true
                ? 'SLA breached'
                : 'Within SLA',
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              ActionButton(
                label: 'Assign to me',
                action: () async {
                  await api.request('POST', 'support/${ticket['id']}/claim');
                  refresh();
                },
              ),
              ActionButton(
                label: 'Return to queue',
                secondary: true,
                action: () async {
                  await api.request(
                    'POST',
                    'support/${ticket['id']}/assign',
                    body: {'agent': null},
                  );
                  refresh();
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: ticket['priority'],
            decoration: const InputDecoration(labelText: 'Priority'),
            items: [
              for (final p in ['low', 'normal', 'high', 'urgent'])
                DropdownMenuItem(value: p, child: Text(fieldName(p))),
            ],
            onChanged: (p) async {
              try {
                await api.request(
                  'POST',
                  'support/${ticket['id']}/priority',
                  body: {'priority': p},
                );
                refresh();
              } catch (e) {
                if (context.mounted) notify(context, e);
              }
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: ticket['status'],
            decoration: const InputDecoration(labelText: 'Ticket status'),
            items: [
              for (final s in [
                'open',
                'pending',
                'on_hold',
                'resolved',
                'closed',
              ])
                DropdownMenuItem(value: s, child: Text(fieldName(s))),
            ],
            onChanged: (s) async {
              try {
                await api.request(
                  'POST',
                  'support/${ticket['id']}/status',
                  body: {'status': s},
                );
                refresh();
              } catch (e) {
                if (context.mounted) notify(context, e);
              }
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            decoration: const InputDecoration(labelText: 'Assign an operator'),
            items: rows(data[2]['accounts'])
                .where((p) => p['is_staff'] == true)
                .map(
                  (p) => DropdownMenuItem(
                    value: '${p['id']}',
                    child: Text('${p['username']}'),
                  ),
                )
                .toList(),
            onChanged: (p) async {
              try {
                await api.request(
                  'POST',
                  'support/${ticket['id']}/assign',
                  body: {'agent': p},
                );
                refresh();
              } catch (e) {
                if (context.mounted) notify(context, e);
              }
            },
          ),
          heading('Tags'),
          Wrap(
            spacing: 8,
            children: [
              for (final tag in rows(data[0]))
                FilterChip(
                  label: Text('${tag['name']}'),
                  selected: (ticket['tags'] as List? ?? []).contains(
                    tag['slug'],
                  ),
                  onSelected: (selected) async {
                    final tags = List<String>.from(
                      ticket['tags'] as List? ?? [],
                    );
                    if (selected) {
                      tags.add('${tag['slug']}');
                    } else {
                      tags.remove(tag['slug']);
                    }
                    try {
                      await api.request(
                        'POST',
                        'support/${ticket['id']}/tags',
                        body: {'tags': tags},
                      );
                      refresh();
                    } catch (e) {
                      if (context.mounted) notify(context, e);
                    }
                  },
                ),
            ],
          ),
          heading('Saved replies'),
          for (final reply in rows(data[1]))
            ActionButton(
              label: 'Send: ${reply['title']}',
              secondary: true,
              action: () async {
                await showDialog<void>(
                  context: context,
                  builder: (_) => EntryDialog(
                    title: 'Review saved reply',
                    fields: {'body': '${reply['body']}'},
                    labels: const {'body': 'Reply to customer'},
                    submit: (v) async {
                      await api.request(
                        'POST',
                        'support/${ticket['id']}/messages',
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
  );
}

class TicketParticipants extends StatefulWidget {
  const TicketParticipants({
    super.key,
    required this.api,
    required this.ticket,
    required this.refresh,
  });
  final StoreApi api;
  final Map<String, dynamic> ticket;
  final VoidCallback refresh;
  @override
  State<TicketParticipants> createState() => _TicketParticipantsState();
}

class _TicketParticipantsState extends State<TicketParticipants> {
  String? person;
  String role = 'observer';
  @override
  Widget build(BuildContext context) => LiveView(
    load: () => widget.api.request('GET', 'demo/directory'),
    builder: (data, _) => ExpansionTile(
      title: const Text('Conversation participants'),
      children: [
        for (final participant in rows(widget.ticket['participants']))
          ListTile(
            title: Text('${record(participant['user'])['username']}'),
            subtitle: Text('${participant['role']}'),
          ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: person,
          decoration: const InputDecoration(labelText: 'Invite an account'),
          items: rows(data['accounts'])
              .map(
                (p) => DropdownMenuItem(
                  value: '${p['id']}',
                  child: Text('${p['username']}'),
                ),
              )
              .toList(),
          onChanged: (v) => setState(() => person = v),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: role,
          decoration: const InputDecoration(labelText: 'Participant role'),
          items: const [
            DropdownMenuItem(value: 'observer', child: Text('Observer')),
            DropdownMenuItem(value: 'agent', child: Text('Support agent')),
          ],
          onChanged: (v) => setState(() => role = v!),
        ),
        const SizedBox(height: 12),
        ActionButton(
          label: 'Add participant',
          secondary: true,
          action: () async {
            if (person == null) {
              throw const FormatException('Choose an account.');
            }
            await widget.api.request(
              'POST',
              'support/${widget.ticket['id']}/participants',
              body: {'account': person, 'role': role},
            );
            widget.refresh();
          },
        ),
      ],
    ),
  );
}

class ClubStudio extends StatelessWidget {
  const ClubStudio({super.key});
  @override
  Widget build(BuildContext context) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Club studio',
          'Configure missions and their event criteria, maintain the level ladder, suspend memberships and grant XP with a recorded reason.',
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final entry in {
              'club/club/': 'Clubs & level ladders',
              'club/mission/': 'Missions & event criteria',
              'club/membership/': 'Memberships, suspension & XP grants',
              'club/xpaward/': 'Immutable award ledger',
            }.entries)
              OutlinedButton.icon(
                icon: const Icon(Icons.open_in_new),
                onPressed: () => launchUrl(
                  Uri.parse('${StoreApi.baseUrl}/admin/${entry.key}'),
                  webOnlyWindowName: '_blank',
                ),
                label: Text(entry.value),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Amount arithmetic stays on the server; this helper formats a receipt only.
String displayAmount(dynamic amount, dynamic currency) => currency == 'IRR'
    ? money(amount)
    : '${numeric(amount).toStringAsFixed(2)} $currency';

/// Editors own their domain validation and complex inline forms. The studio
/// gives operators live record selection, publication and preview journeys,
/// then enters the exact package editor rather than an API request builder.
class EditorialStudio extends StatefulWidget {
  const EditorialStudio({super.key, required this.api, required this.area});
  final StoreApi api;
  final String area;
  @override
  State<EditorialStudio> createState() => _EditorialStudioState();
}

class _EditorialStudioState extends State<EditorialStudio> {
  int offset = 0;
  @override
  Widget build(BuildContext context) => OperatorGate(
    api: widget.api,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          widget.area == 'content'
              ? 'Publishing studio'
              : widget.area == 'reviews'
              ? 'Review moderation'
              : 'Catalogue studio',
          widget.area == 'content'
              ? 'Preview drafts, publish pages and open their translated content in the editor.'
              : widget.area == 'reviews'
              ? 'Publish or reject reviews. Product ratings and club events follow the package moderation action.'
              : 'Select a product to edit its attributes, variations, offers and imagery.',
        ),
        if (widget.area != 'reviews')
          ActionButton(
            label: widget.area == 'content'
                ? 'Create a page'
                : 'Create a product',
            action: () async {
              await launchUrl(
                Uri.parse(
                  '${StoreApi.baseUrl}/admin/${widget.area == 'content' ? 'cms/page' : 'shop/product'}/add/',
                ),
                webOnlyWindowName: '_blank',
              );
            },
          ),
        const SizedBox(height: 16),
        LiveView(
          key: ValueKey('${widget.area}/$offset'),
          load: () => widget.api.request(
            'GET',
            'demo/operator/studio/${widget.area}',
            query: {'offset': '$offset'},
          ),
          builder: (data, refresh) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${data['total']} records'),
              for (final row in rows(data))
                panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${row['name'] ?? row['title']}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (widget.area == 'catalogue')
                        Text(
                          '${row['category']} · ${money(row['price'])} · ${row['stock'] ?? 'Variant'} in stock',
                        ),
                      if (widget.area == 'content')
                        Text(
                          row['is_live'] == true
                              ? 'Published and visible'
                              : row['status'] == 'published'
                              ? 'Scheduled for ${row['published_at']}'
                              : 'Draft · only visible with a preview',
                        ),
                      if (widget.area == 'reviews') ...[
                        Text(
                          '${row['product']} · ${row['rating']} of 5 · ${row['author']}',
                        ),
                        Text('${row['body']}'),
                      ],
                      const SizedBox(height: 12),
                      StatusBadge(
                        label: fieldName('${row['status']}'),
                        status: '${row['status']}',
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          if (widget.area != 'reviews')
                            ActionButton(
                              label: widget.area == 'content'
                                  ? 'Edit translated content'
                                  : 'Edit product & variants',
                              secondary: true,
                              action: () async {
                                await launchUrl(
                                  Uri.parse(
                                    '${StoreApi.baseUrl}/admin/${widget.area == 'content' ? 'cms/page' : 'shop/product'}/${row['id']}/change/',
                                  ),
                                  webOnlyWindowName: '_blank',
                                );
                              },
                            ),
                          if (widget.area == 'content')
                            ActionButton(
                              label: 'Preview this page',
                              secondary: true,
                              action: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => Scaffold(
                                      appBar: AppBar(
                                        title: const Text('Editorial preview'),
                                      ),
                                      body: SingleChildScrollView(
                                        padding: const EdgeInsets.all(24),
                                        child: ContentBrowser(
                                          api: widget.api,
                                          initialPage: '${row['slug']}',
                                          preview: '${row['preview']}',
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                                refresh();
                              },
                            ),
                          if (widget.area == 'catalogue' &&
                              row['status'] == 'active')
                            ActionButton(
                              label: 'View in store',
                              secondary: true,
                              action: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => ProductScreen(
                                      api: widget.api,
                                      slug: '${row['slug']}',
                                      ensureLogin: () async =>
                                          widget.api.token != null,
                                      onCartChanged: () {},
                                    ),
                                  ),
                                );
                              },
                            ),
                          if (widget.area == 'content' ||
                              widget.area == 'reviews')
                            ActionButton(
                              label:
                                  row[widget.area == 'content'
                                          ? 'is_live'
                                          : 'status'] ==
                                      (widget.area == 'content'
                                          ? true
                                          : 'approved')
                                  ? (widget.area == 'content'
                                        ? 'Move back to draft'
                                        : 'Reject review')
                                  : 'Publish now',
                              action: () async {
                                await widget.api.request(
                                  'POST',
                                  'demo/operator/${widget.area == 'content' ? 'pages' : 'reviews'}/${row['id']}/publication',
                                  body: {
                                    'publish': widget.area == 'content'
                                        ? row['is_live'] != true
                                        : row['status'] != 'approved',
                                  },
                                );
                                refresh();
                              },
                            ),
                        ],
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
                  if (offset + 25 < (data['total'] as num))
                    TextButton(
                      onPressed: () => setState(() => offset += 25),
                      child: const Text('Next'),
                    ),
                  TextButton(
                    onPressed: refresh,
                    child: const Text('Refresh records'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (widget.area != 'reviews')
          EditorialLinks(area: widget.area == 'content' ? 'cms' : 'shop'),
      ],
    ),
  );
}
