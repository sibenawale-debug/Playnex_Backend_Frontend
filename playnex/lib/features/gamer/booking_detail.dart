import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/ui_kit.dart';
import '../../core/widgets.dart';

class BookingDetailScreen extends ConsumerWidget {
  final String id;
  const BookingDetailScreen({super.key, required this.id});

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    Map? settings;
    try {
      settings = await ref.read(settingsProvider.future);
    } catch (_) {}
    if (!context.mounted) return;
    final policy = settings == null
        ? 'Refunds depend on how close to the start time you cancel.'
        : '${settings['refundPolicy']}\n\nRefund cutoff: ${settings['refundCutoffMinutes']} minutes before start.';
    final yes = await confirmDialog(context, 'Cancel this booking?', policy, yes: 'Cancel booking');
    if (!yes || !context.mounted) return;
    final ok = await guard(context, () => Api.i.post('/bookings/$id/cancel'));
    if (ok) {
      ref.invalidate(myBookingsProvider);
      if (context.mounted) toast(context, Api.i.lastMessage ?? 'Booking cancelled.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(myBookingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Booking')),
      body: asyncView<List>(data, (list) {
        final matches = list.where((b) => sv(b['id']) == id);
        if (matches.isEmpty) return const EmptyState(Icons.search_off_rounded, 'Booking not found');
        final b = matches.first;
        final status = sv(b['status']);
        final hold = b['holdExpiresAt'];
        final type = firstSeatType(b);
        final bad = ['CANCELLED', 'EXPIRED', 'NO_SHOW'].contains(status);
        return RefreshIndicator(
          onRefresh: () async => ref.refresh(myBookingsProvider.future),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
            FadeIn(
              child: TicketCard(
                gradient: bad
                    ? const LinearGradient(colors: [Color(0xFF3F1D2B), Color(0xFF1F2937)])
                    : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: deviceColors(type)),
                top: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(sv(b['pxRef']).isEmpty ? 'PLAYNEX' : sv(b['pxRef']), style: const TextStyle(fontSize: 12, letterSpacing: 1.6, fontWeight: FontWeight.w800, color: Colors.white70))),
                    StatusBadge(status),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    DeviceArt(type, size: 62),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(seatCodes(b), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900), maxLines: 2, overflow: TextOverflow.ellipsis),
                        Text('${((b['reservations'] as List?) ?? []).length} player${((b['reservations'] as List?) ?? []).length == 1 ? '' : 's'} • ${minutesBetween(b['startAt'], b['endAt'])}', style: const TextStyle(color: Colors.white70)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 18),
                  Text(fmtDate(b['startAt']), style: const TextStyle(color: Colors.white70)),
                  Text('${fmtTime(b['startAt'])} – ${fmtTime(b['endAt'])}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                ]),
                bottom: Column(children: [
                  KV('Total (estimate)', npr(b['totalAmount']), bold: true),
                  KV('Deposit', npr(b['depositAmount'])),
                  if (status == 'PENDING_DEPOSIT' && hold != null) KV('Pay deposit before', fmtDateTime(hold)),
                  if (sv(b['refundStatus']).isNotEmpty && sv(b['refundStatus']) != 'NONE') KV('Refund', '${sv(b['refundStatus'])}  ${npr(b['refundAmount'])}'),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            if (status == 'PENDING_DEPOSIT') ...[
              PxButton('Pay deposit with Khalti', icon: Icons.account_balance_wallet_rounded, onPressed: () => context.push('/gamer/pay/$id/DEPOSIT')),
              const SizedBox(height: 10),
              Text('Your seats are held until the deadline. The booking is confirmed only after the server verifies your Khalti payment.', style: TextStyle(color: PX.muted, fontSize: 12)),
            ],
            if (status == 'CONFIRMED') PxButton('Show QR ticket', icon: Icons.qr_code_2_rounded, onPressed: () => context.push('/gamer/ticket/$id')),
            if (['CHECKED_IN', 'IN_PROGRESS', 'COMPLETED'].contains(status)) ...[
              PxButton('Gaming session', icon: Icons.timer_rounded, onPressed: () => context.push('/gamer/session/$id')),
              const SizedBox(height: 10),
            ],
            if (status == 'COMPLETED') PxButton('Rate your experience', outlined: true, icon: Icons.star_rounded, onPressed: () => context.push('/gamer/feedback/$id')),
            if (['PENDING_DEPOSIT', 'CONFIRMED'].contains(status)) ...[
              const SizedBox(height: 10),
              PxButton('Cancel booking', outlined: true, icon: Icons.cancel_outlined, onPressed: () => _cancel(context, ref)),
            ],
          ]),
        );
      }, onRetry: () => ref.invalidate(myBookingsProvider)),
    );
  }
}
