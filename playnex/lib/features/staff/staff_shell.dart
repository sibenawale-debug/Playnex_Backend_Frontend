import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../app/theme.dart';
import '../../app/theme_controller.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../shared/profile_page.dart';
import 'devices_screen.dart';

class StaffShell extends ConsumerStatefulWidget {
  const StaffShell({super.key});
  @override
  ConsumerState<StaffShell> createState() => _StaffShellState();
}

class _StaffShellState extends ConsumerState<StaffShell> {
  int get _tab => ref.read(shellTabProvider);
  set _tab(int v) => ref.read(shellTabProvider.notifier).state = v;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tab, children: [
          const StaffDashboard(),
          const StaffBookingsPage(),
          _tab == 2 ? const ScanPage() : const SizedBox.shrink(), // camera only while visible
          const ActiveSessionsPage(),
          const ProfilePage(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard_rounded), label: 'Today'),
            NavigationDestination(icon: Icon(Icons.event_note_rounded), label: 'Bookings'),
            NavigationDestination(icon: Icon(Icons.qr_code_scanner_rounded), label: 'Scan'),
            NavigationDestination(icon: Icon(Icons.timer_rounded), label: 'Sessions'),
            NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Profile'),
          ],
        ),
      );
}

final todayBookingsProvider = FutureProvider.autoDispose<Map>((ref) async {
  final n = nptNow();
  final start = DateTime(n.year, n.month, n.day);
  final d = await Api.i.get('/bookings', q: {
    'limit': 50,
    'from': nptToIso(start),
    'to': nptToIso(start.add(const Duration(days: 1))),
  });
  return Map.from(d);
});

class _Stat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color? color;
  const _Stat(this.label, this.value, this.icon, [this.color]);
  @override
  Widget build(BuildContext context) {
    final color = this.color ?? PX.secondary;
    return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: PX.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: PX.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: tint(color, 45), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 20)),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
            Text(label, style: TextStyle(color: PX.muted, fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ]),
    );
  }
}

/// Reusable 2-column stat grid.
Widget statGrid(List<Widget> items) => GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.35,
      children: items,
    );

Widget statTile(String label, String value, IconData icon, [Color? color]) =>
    _Stat(label, value, icon, color);

class StaffDashboard extends ConsumerWidget {
  const StaffDashboard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayBookingsProvider);
    final sessions = ref.watch(activeSessionsProvider);
    final seats = ref.watch(seatsProvider);
    final grace = numOf(ref.watch(settingsProvider).valueOrNull?['checkInGraceMinutes'] ?? 10).toInt();

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(todayBookingsProvider);
          ref.invalidate(activeSessionsProvider);
          ref.invalidate(seatsProvider);
        },
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('Today', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          Text(fmtDate(DateTime.now()), style: TextStyle(color: PX.muted)),
          const SizedBox(height: 16),
          asyncView<Map>(today, (d) {
            final list = (d['bookings'] as List?) ?? [];
            final now = DateTime.now().toUtc();
            final upcoming = list.where((b) => sv(b['status']) == 'CONFIRMED' && DateTime.parse(sv(b['startAt'])).isAfter(now)).length;
            final missed = list.where((b) => sv(b['status']) == 'CONFIRMED' && DateTime.parse(sv(b['startAt'])).add(Duration(minutes: grace)).isBefore(now)).length;
            final total = (d['pagination']?['total']) ?? list.length;
            final active = sessions.valueOrNull?.length;
            final activeSeats = (seats.valueOrNull ?? []).where((s) => sv(s['status']) == 'ACTIVE').length;
            final inUse = (sessions.valueOrNull ?? []).fold<int>(0, (a, s) => a + ((s['lines'] as List?)?.length ?? 0));
            return statGrid([
              statTile("Today's bookings", '$total', Icons.event_note_rounded),
              statTile('Upcoming check-ins', '$upcoming', Icons.login_rounded, PX.success),
              statTile('Missed check-ins', '$missed', Icons.warning_amber_rounded, missed > 0 ? PX.warning : PX.muted),
              statTile('Active sessions', '${active ?? '…'}', Icons.timer_rounded, PX.primary),
              statTile('Occupancy', activeSeats == 0 ? '—' : '$inUse / $activeSeats', Icons.chair_alt_rounded),
              statTile('In maintenance', '${(seats.valueOrNull ?? []).where((s) => sv(s['status']) == 'MAINTENANCE').length}', Icons.build_rounded, PX.warning),
            ]);
          }, onRetry: () => ref.invalidate(todayBookingsProvider)),
          const SizedBox(height: 16),
          PxButton('Monitor devices', outlined: true, icon: Icons.devices_other_rounded,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DevicesScreen()))),
          const SizedBox(height: 10),
          PxButton('Tournaments', outlined: true, icon: Icons.emoji_events_rounded, onPressed: () => context.push('/staff/tournaments')),
        ]),
      ),
    );
  }
}

// ---------------- bookings (shared with owner) ----------------
class StaffBookingsPage extends ConsumerStatefulWidget {
  const StaffBookingsPage({super.key});
  @override
  ConsumerState<StaffBookingsPage> createState() => _StaffBookingsState();
}

class _StaffBookingsState extends ConsumerState<StaffBookingsPage> {
  String _status = '';
  String _q = '';
  static const _filters = ['', 'PENDING_DEPOSIT', 'CONFIRMED', 'CHECKED_IN', 'IN_PROGRESS', 'COMPLETED', 'NO_SHOW', 'CANCELLED'];

  Future<void> _run(Future<dynamic> Function() f, String ok) async {
    if (await guard(context, f, ok: ok)) {
      ref.invalidate(allBookingsProvider(_status));
      ref.invalidate(activeSessionsProvider);
      ref.invalidate(todayBookingsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(allBookingsProvider(_status));
    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Bookings', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            TextField(
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name, email, seat, reference'),
            ),
          ]),
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final f in _filters)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(label: Text(f.isEmpty ? 'All' : f.replaceAll('_', ' ')), selected: _status == f, onSelected: (_) => setState(() => _status = f)),
                ),
            ],
          ),
        ),
        Expanded(
          child: asyncView<List>(data, (all) {
            final list = all.where((b) {
              if (_q.isEmpty) return true;
              final hay = '${b['gamer']?['name']} ${b['gamer']?['email']} ${seatCodes(b)} ${b['pxRef']} ${b['id']}'.toLowerCase();
              return hay.contains(_q);
            }).toList();
            if (list.isEmpty) return const EmptyState(Icons.search_off_rounded, 'No bookings found');
            return RefreshIndicator(
              onRefresh: () async => ref.refresh(allBookingsProvider(_status).future),
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final b = list[i];
                  final st = sv(b['status']);
                  final id = sv(b['id']);
                  return PxCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(seatCodes(b), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                        StatusBadge(st),
                      ]),
                      const SizedBox(height: 6),
                      Text('${b['gamer']?['name'] ?? ''}  •  ${b['gamer']?['email'] ?? ''}', style: TextStyle(color: PX.muted, fontSize: 12)),
                      Text('${fmtDate(b['startAt'])}  ${fmtTime(b['startAt'])} – ${fmtTime(b['endAt'])}'),
                      Text(npr(b['totalAmount']), style: TextStyle(color: PX.secondary, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        if (st == 'CONFIRMED')
                          OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(110, 40), foregroundColor: PX.warning, side: BorderSide(color: PX.warning)),
                              onPressed: () async {
                                if (await confirmDialog(context, 'Mark no-show?', 'Seats will be released and the deposit handled per policy.', yes: 'Mark no-show')) {
                                  _run(() => Api.i.post('/bookings/$id/no-show'), 'Marked as no-show');
                                }
                              },
                              child: const Text('No-show')),
                        if (st == 'CHECKED_IN')
                          FilledButton(
                              style: FilledButton.styleFrom(minimumSize: const Size(130, 40)),
                              onPressed: () => _run(() => Api.i.post('/sessions/$id/start'), 'Session started'),
                              child: const Text('Start session')),
                        if (st == 'IN_PROGRESS' || st == 'COMPLETED')
                          OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(110, 40)),
                              onPressed: () => context.push('/staff/session/$id'),
                              child: const Text('Session')),
                      ]),
                    ]),
                  );
                },
              ),
            );
          }, onRetry: () => ref.invalidate(allBookingsProvider(_status))),
        ),
      ]),
    );
  }
}

// ---------------- QR scanning ----------------
class ScanPage extends ConsumerStatefulWidget {
  const ScanPage({super.key});
  @override
  ConsumerState<ScanPage> createState() => _ScanState();
}

class _ScanState extends ConsumerState<ScanPage> {
  final _controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  final _manual = TextEditingController();
  bool _busy = false;
  String? _last;
  Map? _result;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _manual.dispose();
    super.dispose();
  }

  Future<void> _checkIn(String text) async {
    if (_busy || text == _last) return;
    setState(() {
      _busy = true;
      _last = text;
      _error = null;
      _result = null;
    });
    try {
      final d = await Api.i.post('/bookings/check-in', body: {'qrText': text});
      if (mounted) setState(() => _result = Map.from(d['booking']));
      ref.invalidate(todayBookingsProvider);
      ref.invalidate(allBookingsProvider(''));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
      Future.delayed(const Duration(seconds: 3), () => _last = null); // allow re-scan later
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Scan ticket', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 300,
              child: MobileScanner(
                controller: _controller,
                onDetect: (cap) {
                  final v = cap.barcodes.isEmpty ? null : cap.barcodes.first.rawValue;
                  if (v != null) _checkIn(v);
                },
                errorBuilder: (context, error, child) => const ErrorView('Camera unavailable. Allow camera permission, or paste the QR text below.'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_busy) const LinearProgressIndicator(),
          if (_result != null)
            PxCard(
              color: tint(PX.success, 40),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Icon(Icons.check_circle_rounded, color: PX.success), SizedBox(width: 8), Text('Checked in', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18))]),
                const SizedBox(height: 8),
                Text('${_result!['gamer']?['name'] ?? ''}'),
                Text(seatCodes(_result)),
                Text('${fmtTime(_result!['startAt'])} – ${fmtTime(_result!['endAt'])}'),
                const SizedBox(height: 8),
                PxButton('Start session', onPressed: () async {
                  if (await guard(context, () => Api.i.post('/sessions/${_result!['id']}/start'), ok: 'Session started')) {
                    ref.invalidate(activeSessionsProvider);
                    if (context.mounted) context.push('/staff/session/${_result!['id']}');
                  }
                }),
              ]),
            ),
          if (_error != null)
            PxCard(color: tint(PX.error, 40), child: Row(children: [const Icon(Icons.error_rounded, color: PX.error), const SizedBox(width: 8), Expanded(child: Text(_error!))])),
          const SectionTitle('Manual entry'),
          PxField(_manual, 'Paste QR text'),
          PxButton('Check in', outlined: true, onPressed: () => _manual.text.trim().isEmpty ? null : _checkIn(_manual.text.trim())),
        ]),
      );
}

// ---------------- active sessions ----------------
class ActiveSessionsPage extends ConsumerWidget {
  const ActiveSessionsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(activeSessionsProvider);
    return SafeArea(
      child: Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Align(alignment: Alignment.centerLeft, child: Text('Active sessions', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
        ),
        Expanded(
          child: asyncView<List>(data, (list) {
            if (list.isEmpty) return const EmptyState(Icons.timer_off_rounded, 'No active sessions');
            return RefreshIndicator(
              onRefresh: () async => ref.refresh(activeSessionsProvider.future),
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final s = list[i];
                  final lines = (s['lines'] as List?) ?? [];
                  return PxCard(
                    onTap: () => context.push('/staff/session/${s['bookingId']}'),
                    child: Row(children: [
                      Icon(Icons.sports_esports_rounded, color: PX.secondary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(lines.map((l) => sv(l['seatCode'])).join(', '), style: const TextStyle(fontWeight: FontWeight.w900)),
                          Text('Started ${fmtTime(s['startedAt'])} • ${s['bookedMinutes']} min booked', style: TextStyle(color: PX.muted, fontSize: 12)),
                        ]),
                      ),
                      Icon(Icons.chevron_right, color: PX.muted),
                    ]),
                  );
                },
              ),
            );
          }, onRetry: () => ref.invalidate(activeSessionsProvider)),
        ),
      ]),
    );
  }
}
