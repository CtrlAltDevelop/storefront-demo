import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../data/store_api.dart';
import 'commerce.dart';

/// A bounded reconnect loop refreshes authoritative REST data after domain
/// events. Tokens use the bearer subprotocol, never a URL or persistent log.
/// The current session is re-read on reconnect after refresh-token rotation.
class LiveUpdates extends StatefulWidget {
  const LiveUpdates({
    super.key,
    required this.api,
    required this.service,
    required this.builder,
    this.ticket,
  });
  final StoreApi api;
  final String service;
  final String? ticket;
  final Widget Function(int revision, String status, String? typing) builder;
  @override
  State<LiveUpdates> createState() => _LiveUpdatesState();
}

class _LiveUpdatesState extends State<LiveUpdates> {
  WebSocketChannel? channel;
  StreamSubscription<dynamic>? subscription;
  Timer? retry, heartbeat, typingExpiry;
  int revision = 0, attempt = 0;
  String status = 'Connecting';
  String? typing;
  @override
  void initState() {
    super.initState();
    connect();
  }

  Future<void> connect() async {
    if (!mounted) return;
    if (widget.api.token == null) {
      setState(() => status = 'Sign in to connect');
      return;
    }
    final uri = Uri.parse(StoreApi.baseUrl).replace(
      scheme: StoreApi.baseUrl.startsWith('https') ? 'wss' : 'ws',
      path: '/ws/${widget.service}',
    );
    final next = WebSocketChannel.connect(
      uri,
      protocols: ['bearer', widget.api.token!],
    );
    channel = next;
    subscription = next.stream.listen(
      (raw) {
        if (!mounted) return;
        try {
          final e = record(jsonDecode('$raw'));
          final type = '${e['type']}';
          if (type == 'ready') {
            attempt = 0;
            setState(() => status = 'Live');
            if (widget.ticket != null) {
              next.sink.add(
                jsonEncode({'command': 'subscribe', 'ticket': widget.ticket}),
              );
            }
          }
          if (type == 'typing' && e['ticket'] == widget.ticket) {
            typingExpiry?.cancel();
            setState(
              () => typing = e['typing'] == false
                  ? null
                  : record(e['user'])['username']?.toString() ?? 'Someone',
            );
            typingExpiry = Timer(const Duration(seconds: 4), () {
              if (mounted) setState(() => typing = null);
            });
          }
          if ([
            'message',
            'ticket',
            'read',
            'unread',
            'created',
            'joined',
            'left',
            'state',
            'notification',
            'updated',
            'dismissed',
            'restored',
          ].contains(type)) {
            setState(() => revision++);
          }
        } catch (_) {
          /* A malformed frame must not discard the current conversation. */
        }
      },
      onError: (_) => reconnect(),
      onDone: reconnect,
      cancelOnError: true,
    );
    try {
      await next.ready;
      if (!mounted) return;
      setState(() => status = 'Live');
      heartbeat?.cancel();
      heartbeat = Timer.periodic(
        const Duration(seconds: 25),
        (_) => next.sink.add(jsonEncode({'command': 'ping'})),
      );
    } catch (_) {
      reconnect();
    }
  }

  void reconnect() {
    if (!mounted || retry?.isActive == true) return;
    heartbeat?.cancel();
    setState(() => status = 'Reconnecting');
    final seconds = [1, 2, 5, 10, 20][attempt.clamp(0, 4)];
    attempt++;
    retry = Timer(Duration(seconds: seconds), () async {
      await subscription?.cancel();
      await channel?.sink.close();
      if (mounted) connect();
    });
  }

  @override
  void dispose() {
    retry?.cancel();
    heartbeat?.cancel();
    typingExpiry?.cancel();
    subscription?.cancel();
    channel?.sink.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(revision, status, typing);
}

class NotificationCenter extends StatefulWidget {
  const NotificationCenter({super.key, required this.api});
  final StoreApi api;
  @override
  State<NotificationCenter> createState() => _NotificationCenterState();
}

class _NotificationCenterState extends State<NotificationCenter> {
  String filter = 'active';
  int offset = 0, changes = 0;
  @override
  Widget build(BuildContext context) => LiveUpdates(
    api: widget.api,
    service: 'notifications',
    builder: (revision, status, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Your updates',
          '$status · Order, membership and account updates in one place.',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in ['active', 'unread', 'dismissed'])
              ChoiceChip(
                label: Text(
                  f == 'active'
                      ? 'Inbox'
                      : f == 'unread'
                      ? 'Unread'
                      : 'Dismissed',
                ),
                selected: filter == f,
                onSelected: (_) => setState(() {
                  filter = f;
                  offset = 0;
                }),
              ),
            ActionButton(
              label: 'Mark all read',
              secondary: true,
              action: () async {
                await widget.api.request('POST', 'notifications/read-all');
                setState(() => changes++);
              },
            ),
            ActionButton(
              label: 'Dismiss all',
              secondary: true,
              action: () async {
                await widget.api.request('POST', 'notifications/dismiss-all');
                setState(() => changes++);
              },
            ),
          ],
        ),
        LiveView(
          key: ValueKey('$revision/$changes/$filter/$offset'),
          load: () => widget.api.request(
            'GET',
            'notifications',
            query: {
              'limit': '20',
              'offset': '$offset',
              'include_dismissed': filter == 'dismissed' ? 'true' : 'false',
              if (filter == 'unread') 'unread': 'true',
            },
          ),
          builder: (data, refresh) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${data['total'] ?? rows(data).length} updates'),
              if (rows(data).isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('You are all caught up.'),
                ),
              for (final n in rows(
                data,
              ).where((n) => filter != 'dismissed' || n['dismissed'] == true))
                panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${n['subject']}',
                        style: TextStyle(
                          fontWeight: n['read'] == true
                              ? FontWeight.normal
                              : FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      Text('${n['body']}'),
                      Text(day(n['created_at'])),
                      Wrap(
                        spacing: 12,
                        children: [
                          ActionButton(
                            label: n['read'] == true
                                ? 'Mark unread'
                                : 'Mark read',
                            secondary: true,
                            action: () async {
                              await widget.api.request(
                                'POST',
                                'notifications/${n['id']}/${n['read'] == true ? 'unread' : 'read'}',
                              );
                              refresh();
                            },
                          ),
                          ActionButton(
                            label: n['dismissed'] == true
                                ? 'Restore'
                                : 'Dismiss',
                            secondary: true,
                            action: () async {
                              await widget.api.request(
                                'POST',
                                'notifications/${n['id']}/${n['dismissed'] == true ? 'restore' : 'dismiss'}',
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
                      onPressed: () => setState(() => offset -= 20),
                      child: const Text('Previous'),
                    ),
                  if (rows(data).length == 20)
                    TextButton(
                      onPressed: () => setState(() => offset += 20),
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
