import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

IconData _icon(String t) {
  switch (t) {
    case 'WAITLIST_AVAILABLE':
      return Icons.event_available_rounded;
    case 'BOOKING_CONFIRMED':
      return Icons.check_circle_rounded;
    case 'BOOKING_REMINDER':
      return Icons.alarm_rounded;
    case 'SESSION_ENDING':
      return Icons.timer_rounded;
    case 'TOURNAMENT_UPDATE':
      return Icons.emoji_events_rounded;
    case 'NO_SHOW_ALERT':
      return Icons.warning_amber_rounded;
  }
  return Icons.notifications_rounded;
}

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  void _open(BuildContext c, String type) {
    if (type == 'WAITLIST_AVAILABLE') c.push('/gamer/book');
    if (type == 'TOURNAMENT_UPDATE') c.push('/gamer/tournaments');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(notificationsProvider);
    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
          child: Row(children: [
            const Expanded(
                child: Text('Notifications', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
            TextButton(
                onPressed: () async {
                  final ok = await guard(context, () => Api.i.patch('/notifications/read-all'));
                  if (ok) ref.invalidate(notificationsProvider);
                },
                child: const Text('Mark all read')),
          ]),
        ),
        Expanded(
          child: asyncView<Map>(data, (d) {
            final list = (d['notifications'] as List?) ?? [];
            return RefreshIndicator(
              onRefresh: () async => ref.refresh(notificationsProvider.future),
              child: list.isEmpty
                  ? ListView(children: const [
                      SizedBox(height: 80),
                      EmptyState(Icons.notifications_none_rounded, 'All caught up',
                          message: 'Waitlist, booking and session alerts will appear here.')
                    ])
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final n = list[i];
                        final unread = n['readAt'] == null;
                        return PxCard(
                          color: unread ? PX.surface2 : PX.surface,
                          onTap: () async {
                            if (unread) {
                              await guard(context, () => Api.i.patch('/notifications/${n['id']}/read'));
                              ref.invalidate(notificationsProvider);
                            }
                            if (context.mounted) _open(context, sv(n['type']));
                          },
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Icon(_icon(sv(n['type'])), color: unread ? PX.secondary : PX.muted),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(sv(n['title']), style: const TextStyle(fontWeight: FontWeight.w800)),
                                const SizedBox(height: 4),
                                Text(sv(n['message']), style: TextStyle(color: PX.muted)),
                                const SizedBox(height: 6),
                                Text(fmtDateTime(n['createdAt']),
                                    style: TextStyle(color: PX.muted, fontSize: 11)),
                              ]),
                            ),
                            if (unread)
                              Icon(Icons.circle, size: 10, color: PX.secondary),
                          ]),
                        );
                      }),
            );
          }, onRetry: () => ref.invalidate(notificationsProvider)),
        ),
      ]),
    );
  }
}
