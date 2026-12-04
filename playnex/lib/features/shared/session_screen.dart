import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/ui_kit.dart';
import '../../core/widgets.dart';

/// Live gaming session. The server owns start/end times; the clock here only
/// interpolates between server snapshots, so reopening the app never resets it.
class SessionScreen extends ConsumerStatefulWidget {
  final String bookingId;
  final bool staff;
  const SessionScreen({super.key, required this.bookingId, this.staff = false});
  @override
  ConsumerState<SessionScreen> createState() => _SessionState();
}

class _SessionState extends ConsumerState<SessionScreen> {
  Map? _s;
  String? _error;
  bool _loading = true, _acting = false;
  DateTime _fetchedAt = DateTime.now();
  Timer? _tick, _refresh;

  @override
  void initState() {
    super.initState();
    _load();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _running) setState(() {});
    });
    _refresh = Timer.periodic(const Duration(seconds: 30), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _tick?.cancel();
    _refresh?.cancel();
    super.dispose();
  }

  bool get _running => _s != null && sv(_s!['status']) == 'RUNNING';

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final d = await Api.i.get('/sessions/${widget.bookingId}');
      if (mounted) setState(() {
        _s = Map.from(d['session']);
        _fetchedAt = DateTime.now();
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() {
        _s = null;
        _error = e.message;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _act(Future<dynamic> Function() f, {String? ok}) async {
    setState(() => _acting = true);
    final success = await guard(context, f, ok: ok);
    if (mounted) setState(() => _acting = false);
    if (success) {
      ref.invalidate(activeSessionsProvider);
      ref.invalidate(myBookingsProvider);
      _load(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading && _s == null) {
      body = const LoadingView();
    } else if (_s == null) {
      body = Column(children: [
        ErrorView(_error ?? 'No session found for this booking yet.', onRetry: _load),
        if (widget.staff)
          PxButton('Start session', loading: _acting, onPressed: () => _act(() => Api.i.post('/sessions/${widget.bookingId}/start'), ok: 'Session started')),
      ]);
    } else {
      final s = _s!;
      final t = (s['timer'] as Map?) ?? {};
      final bill = (s['billingPreview'] as Map?) ?? {};
      final delta = _running ? DateTime.now().difference(_fetchedAt).inSeconds : 0;
      final elapsed = numOf(t['elapsedSeconds']).toInt() + delta;
      final remaining = (numOf(t['remainingSeconds']).toInt() - delta).clamp(0, 1 << 30);
      final lines = (s['lines'] as List?) ?? [];
      final status = sv(s['status']);
      final due = numOf(bill['balanceDue']);
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          FadeIn(
            child: Column(children: [
              Center(child: StatusBadge(status)),
              const SizedBox(height: 16),
              Center(
                child: ProgressRing(
                  progress: (elapsed + remaining) == 0 ? 1 : elapsed / (elapsed + remaining),
                  colors: remaining < 600 && status == 'RUNNING' ? [PX.warning, PX.error] : [PX.primary, PX.secondary],
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(durationText(remaining), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900)),
                    Text(status == 'RUNNING' ? 'remaining' : 'finished', style: TextStyle(color: PX.muted)),
                    const SizedBox(height: 6),
                    Text('Elapsed ${durationText(elapsed)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  ]),
                ),
              ),
              const SizedBox(height: 20),
            ]),
          ),
          PxCard(
            child: Column(children: [
              KV('Devices', lines.map((l) => sv(l['seatCode'])).join(', ')),
              KV('Started', fmtDateTime(s['startedAt'])),
              KV('Scheduled end', fmtDateTime(t['scheduledEndAt'] ?? (s['booking'] != null ? s['booking']['endAt'] : null))),
              if (s['endedAt'] != null) KV('Ended', fmtDateTime(s['endedAt'])),
              KV('Booked time', '${s['bookedMinutes']} min'),
              KV('Billed time', '${t['billedMinutes'] ?? s['billedMinutes'] ?? '-'} min'),
            ]),
          ),
          PxCard(
            child: Column(children: [
              KV(status == 'RUNNING' ? 'Charge so far' : 'Total charge', npr(bill['totalCharge']), bold: true),
              KV('Deposit applied', npr(bill['depositApplied'])),
              KV('Outstanding balance', npr(bill['balanceDue']), bold: true),
              if (numOf(bill['creditAmount']) > 0) KV('Credit', npr(bill['creditAmount'])),
            ]),
          ),
          if (status == 'RUNNING' && widget.staff) ...[
            PxButton('Extend session', outlined: true, icon: Icons.add_alarm_rounded, loading: _acting, onPressed: () async {
              final m = await showDialog<int>(
                context: context,
                builder: (_) => SimpleDialog(
                  backgroundColor: PX.surface,
                  title: const Text('Extend by'),
                  children: [
                    for (final m in [30, 60, 120]) SimpleDialogOption(onPressed: () => Navigator.pop(context, m), child: Text('$m minutes')),
                  ],
                ),
              );
              if (m == null) return;
              _act(() async {
                final d = await Api.i.post('/sessions/${widget.bookingId}/extend', body: {'minutes': m});
                if (mounted) toast(context, 'Extended. Extra charge ${npr(d['extensionCharge'])}');
              });
            }),
            const SizedBox(height: 10),
            PxButton('Stop session', loading: _acting, icon: Icons.stop_circle_rounded, onPressed: () async {
              if (await confirmDialog(context, 'Stop session?', 'Billing will be calculated and seats released.', yes: 'Stop')) {
                _act(() => Api.i.post('/sessions/${widget.bookingId}/stop'), ok: 'Session completed');
              }
            }),
          ],
          if (status == 'RUNNING' && !widget.staff)
            Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Need more time? Ask a staff member to extend your session.', style: TextStyle(color: PX.muted, fontSize: 12))),
          if (status == 'COMPLETED' && !widget.staff && due > 0)
            PxButton('Pay balance ${npr(due)}', icon: Icons.account_balance_wallet_rounded,
                onPressed: () => context.push('/gamer/pay/${widget.bookingId}/BALANCE')),
        ]),
      );
    }
    return Scaffold(appBar: AppBar(title: const Text('Gaming session')), body: body);
  }
}
