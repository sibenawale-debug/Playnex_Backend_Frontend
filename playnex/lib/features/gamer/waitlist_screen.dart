import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

class WaitlistScreen extends ConsumerWidget {
  const WaitlistScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(waitlistProvider);
    final seats = ref.watch(seatsProvider).valueOrNull ?? [];
    String codes(dynamic ids) => (ids as List? ?? [])
        .map((id) {
          final m = seats.where((s) => sv(s['id']) == sv(id));
          return m.isEmpty ? '?' : sv(m.first['code']);
        })
        .join(', ');
    return Scaffold(
      appBar: AppBar(title: const Text('My waitlist')),
      body: asyncView<List>(data, (list) {
        if (list.isEmpty) {
          return const EmptyState(Icons.hourglass_empty_rounded, 'No waitlist requests',
              message: 'When a seat you want is taken, tap it in the seat map to join the waitlist.');
        }
        return RefreshIndicator(
          onRefresh: () async => ref.refresh(waitlistProvider.future),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final w = list[i];
              final status = sv(w['status']);
              return PxCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(codes(w['seatIds']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                    StatusBadge(status),
                  ]),
                  const SizedBox(height: 8),
                  Text('${fmtDate(w['startAt'])} • ${fmtTime(w['startAt'])} – ${fmtTime(w['endAt'])}'),
                  if (status == 'NOTIFIED') ...[
                    const SizedBox(height: 8),
                    Text('A seat may be free. Book quickly — availability is not guaranteed.',
                        style: TextStyle(color: PX.warning, fontSize: 12)),
                    const SizedBox(height: 8),
                    PxButton('Open booking', onPressed: () => context.push('/gamer/book')),
                  ],
                  if (status == 'WAITING' || status == 'NOTIFIED')
                    TextButton(
                        onPressed: () async {
                          final ok = await guard(context, () => Api.i.delete('/waitlist/${w['id']}'), ok: 'Request cancelled');
                          if (ok) ref.invalidate(waitlistProvider);
                        },
                        child: const Text('Cancel request')),
                ]),
              );
            },
          ),
        );
      }, onRetry: () => ref.invalidate(waitlistProvider)),
    );
  }
}
