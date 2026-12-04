import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/ui_kit.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';

class TicketScreen extends ConsumerWidget {
  final String bookingId;
  const TicketScreen({super.key, required this.bookingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(authProvider).user?['name'];
    final booking = ref.watch(myBookingsProvider).valueOrNull?.where((b) => sv(b['id']) == bookingId);
    final b = (booking != null && booking.isNotEmpty) ? booking.first : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Your ticket')),
      body: FutureBuilder(
        future: Api.i.get('/bookings/$bookingId/qr'),
        builder: (_, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          if (snap.hasError) {
            return ErrorView('${snap.error}\n\nThe QR ticket is only available for confirmed bookings before the check-in deadline.');
          }
          final t = (snap.data as Map)['ticket'] as Map;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
            FadeIn(
              child: TicketCard(
                top: Column(children: [
                  const Row(children: [PxLogo(size: 30), SizedBox(width: 10), Text('PLAYNEX', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3)), Spacer(), Icon(Icons.verified_rounded, size: 20)]),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                    child: QrImageView(data: sv(t['qrText']), size: 220, backgroundColor: Colors.white),
                  ),
                  const SizedBox(height: 14),
                  const Text('Show this QR to staff at check-in', style: TextStyle(color: Colors.white70)),
                ]),
                bottom: Column(children: [
                  if (b != null) KV('Reference', sv(b['pxRef'])),
                  KV('Gamer', sv(name)),
                  if (b != null) KV('Devices', seatCodes(b)),
                  KV('Start', fmtDateTime(t['startAt'])),
                  KV('End', fmtDateTime(t['endAt'])),
                  KV('Check in before', fmtDateTime(t['checkinDeadline']), bold: true),
                  if (b != null) Padding(padding: const EdgeInsets.only(top: 8), child: Align(alignment: Alignment.centerRight, child: StatusBadge(sv(b['status'])))),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
