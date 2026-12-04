import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/ui_kit.dart';
import '../../core/widgets.dart';

class BookScreen extends ConsumerStatefulWidget {
  const BookScreen({super.key});
  @override
  ConsumerState<BookScreen> createState() => _BookState();
}

class _BookState extends ConsumerState<BookScreen> {
  late DateTime _date; // Kathmandu calendar day
  TimeOfDay? _time;
  int _minutes = 60;
  Map? _avail;
  bool _loading = false, _booking = false, _quoting = false;
  String? _error, _quoteError;
  final Set<String> _sel = {};
  Map? _quote;
  int _quoteSeq = 0;

  static const _durations = [60, 90, 120, 180, 240];

  @override
  void initState() {
    super.initState();
    final n = nptNow();
    _date = DateTime(n.year, n.month, n.day);
  }

  int _mins(String? hhmm, int fallback) {
    final p = (hhmm ?? '').split(':');
    if (p.length != 2) return fallback;
    return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
  }

  DateTime _wall(TimeOfDay t) => DateTime(_date.year, _date.month, _date.day, t.hour, t.minute);
  bool _isPast(TimeOfDay t) => DateTime.parse(nptToIso(_wall(t))).isBefore(DateTime.now().toUtc().add(const Duration(minutes: 5)));
  String get _startIso => nptToIso(_wall(_time!));
  String get _endIso => nptToIso(_wall(_time!).add(Duration(minutes: _minutes)));

  Future<void> _loadAvailability() async {
    setState(() {
      _sel.clear();
      _quote = null;
      _quoteError = null;
      _error = null;
    });
    if (_time == null) {
      setState(() => _avail = null);
      return;
    }
    setState(() => _loading = true);
    try {
      final d = await Api.i.get('/availability', q: {'startAt': _startIso, 'endAt': _endIso});
      if (mounted) setState(() => _avail = Map.from(d));
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _avail = null;
        _error = e.message;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _requote() async {
    final seq = ++_quoteSeq;
    if (_sel.isEmpty) {
      setState(() {
        _quote = null;
        _quoteError = null;
      });
      return;
    }
    setState(() {
      _quoting = true;
      _quoteError = null;
    });
    try {
      final d = await Api.i.post('/pricing/quote', body: {'seatIds': _sel.toList(), 'startAt': _startIso, 'endAt': _endIso});
      if (mounted && seq == _quoteSeq) setState(() => _quote = Map.from(d['quote']));
    } on ApiException catch (e) {
      if (mounted && seq == _quoteSeq) setState(() {
        _quote = null;
        _quoteError = e.message;
      });
    } finally {
      if (mounted && seq == _quoteSeq) setState(() => _quoting = false);
    }
  }

  Future<void> _joinWaitlist(List<String> ids) async {
    final ok = await guard(context, () => Api.i.post('/waitlist', body: {'seatIds': ids, 'startAt': _startIso, 'endAt': _endIso}),
        ok: 'Added to waitlist. We will notify you if a seat frees up.');
    if (ok) ref.invalidate(waitlistProvider);
  }

  Future<void> _book() async {
    setState(() => _booking = true);
    try {
      final d = await Api.i.post('/bookings', body: {'seatIds': _sel.toList(), 'startAt': _startIso, 'endAt': _endIso});
      ref.invalidate(myBookingsProvider);
      final id = (d['booking'] ?? d)['id'];
      if (mounted) context.pushReplacement('/gamer/booking/$id');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 409) {
        final ids = _sel.toList();
        final wait = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: PX.surface,
            title: const Text('Seats unavailable'),
            content: Text('${e.message}\n\nSquad bookings are all-or-nothing, so no seats were reserved. Join the waitlist for these seats instead?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Close')),
              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Join waitlist')),
            ],
          ),
        );
        if (wait == true) await _joinWaitlist(ids);
        _loadAvailability();
      } else {
        toast(context, e.message, error: true);
      }
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }

  // ---------------------------------------------------------- widgets
  Widget _step(int n, String title, [String? sub]) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 22, 0, 12),
        child: Row(children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: const BoxDecoration(gradient: PX.gradMain, shape: BoxShape.circle),
            child: Text('$n', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white)),
          ),
          const SizedBox(width: 10),
          Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          if (sub != null) ...[const Spacer(), Text(sub, style: TextStyle(color: PX.muted, fontSize: 12))],
        ]),
      );

  Widget _dateStrip() {
    final today = nptNow();
    final base = DateTime(today.year, today.month, today.day);
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 14,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final d = base.add(Duration(days: i));
          final sel = d == _date;
          return Pressable(
            onTap: () {
              setState(() {
                _date = d;
                if (_time != null && _isPast(_time!)) _time = null;
              });
              _loadAvailability();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 62,
              decoration: BoxDecoration(
                gradient: sel ? PX.gradMain : null,
                color: sel ? null : PX.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: sel ? Colors.transparent : PX.border),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(i == 0 ? 'Today' : DateFormat('EEE').format(d), style: TextStyle(fontSize: 11, color: sel ? Colors.white : PX.muted, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('${d.day}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: sel ? Colors.white : PX.text)),
                Text(DateFormat('MMM').format(d), style: TextStyle(fontSize: 11, color: sel ? Colors.white70 : PX.muted)),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _timeChips(int open, int close) {
    final slots = <TimeOfDay>[];
    for (var m = open; m < close; m += 30) {
      slots.add(TimeOfDay(hour: m ~/ 60, minute: m % 60));
    }
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: slots.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final t = slots[i];
          final past = _isPast(t);
          final sel = _time == t;
          return ChoiceChip(
            label: Text(MaterialLocalizations.of(context).formatTimeOfDay(t)),
            selected: sel,
            onSelected: past
                ? null
                : (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _time = t);
                    _loadAvailability();
                  },
          );
        },
      ),
    );
  }

  Widget _seatTile(Map s, double w) {
    final id = sv(s['id']);
    final avail = sv(s['availability']);
    final sel = _sel.contains(id);
    final c = statusColor(avail);
    final free = avail == 'available';
    return Pressable(
      onTap: () {
        if (sv(s['status']) != 'ACTIVE' || avail == 'maintenance') {
          toast(context, '${s['code']} is not in service.');
        } else if (free) {
          setState(() => sel ? _sel.remove(id) : _sel.add(id));
          _requote();
        } else if (avail == 'yours') {
          toast(context, 'You already have ${s['code']} booked for this time.');
        } else {
          showDialog(
            context: context,
            builder: (_) => AlertDialog(
              backgroundColor: PX.surface,
              title: Text('${s['code']} is ${avail.toUpperCase()}'),
              content: const Text('Join the waitlist for this seat at the selected time? A notification does not guarantee a reservation.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
                TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _joinWaitlist([id]);
                    },
                    child: const Text('Join waitlist')),
              ],
            ),
          );
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: w,
        height: 104,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: sel ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: deviceColors(sv(s['type']))) : null,
          color: sel ? null : PX.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: sel ? Colors.white54 : (free ? PX.border : tint(c, 110)), width: sel ? 1.5 : 1),
        ),
        child: Stack(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(deviceIcon(sv(s['type'])), size: 24, color: sel ? Colors.white : free ? PX.secondary : c),
            const Spacer(),
            Text(sv(s['code']), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: sel ? Colors.white : free ? PX.text : PX.muted)),
            Text(sel ? 'Selected' : free ? npr(s['ratePerHour']).replaceAll('NPR ', 'Rs ').replaceAll('.00', '') + '/h' : avail,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: sel ? Colors.white : free ? PX.muted : c)),
          ]),
          if (sel) const Positioned(right: 0, top: 0, child: Icon(Icons.check_circle_rounded, size: 20, color: Colors.white)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(settingsProvider).valueOrNull;
    final open = _mins(st?['openingTime']?.toString(), 9 * 60);
    final close = _mins(st?['closingTime']?.toString(), 22 * 60);
    final seats = ((_avail?['seats'] as List?) ?? const []).cast<dynamic>();
    final players = _sel.length;
    final width = MediaQuery.of(context).size.width - 40;
    final tileW = (width - 20) / 3;

    return Scaffold(
      appBar: AppBar(title: const Text('Book your seats')),
      bottomNavigationBar: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        child: players == 0
            ? const SizedBox(width: double.infinity)
            : Container(
                padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + MediaQuery.of(context).padding.bottom),
                decoration: BoxDecoration(
                  color: PX.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                  border: Border(top: BorderSide(color: PX.border)),
                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 24)],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    height: 34,
                    child: ListView(scrollDirection: Axis.horizontal, children: [
                      for (final s in seats.where((s) => _sel.contains(sv(s['id']))))
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: tint(PX.primary, 90), borderRadius: BorderRadius.circular(20)),
                          child: Text(sv(s['code']), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        ),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  if (_quoteError != null)
                    Text(_quoteError!, style: const TextStyle(color: PX.error))
                  else if (_quote != null)
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('$players player${players > 1 ? 's' : ''} • ${minutesBetween(_startIso, _endIso)}', style: TextStyle(color: PX.muted, fontSize: 12)),
                          Text(npr(_quote!['total']), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                          Text('Deposit now: ${npr(_quote!['depositAmount'])}', style: TextStyle(color: PX.secondary, fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                      ),
                      SizedBox(width: 150, child: PxButton('Continue', loading: _booking, onPressed: _quoting ? null : _book)),
                    ])
                  else
                    const LinearProgressIndicator(),
                ]),
              ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 30), children: [
        _step(1, 'Pick a day', 'Kathmandu time'),
        _dateStrip(),
        _step(2, 'Start time'),
        _timeChips(open, close),
        _step(3, 'How long?'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in _durations)
            ChoiceChip(
              label: Text(m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h 30'),
              selected: _minutes == m,
              onSelected: (_) {
                setState(() => _minutes = m);
                _loadAvailability();
              },
            ),
        ]),
        _step(4, 'Choose seats', players == 0 ? null : '$players selected'),
        if (_time == null)
          PxCard(child: Row(children: [Icon(Icons.schedule_rounded, color: PX.muted), SizedBox(width: 12), Expanded(child: Text('Pick a start time to see which seats are free.', style: TextStyle(color: PX.muted)))]))
        else if (_loading)
          const SkeletonList(count: 2)
        else if (_error != null)
          ErrorView(_error!, onRetry: _loadAvailability)
        else if (seats.isEmpty)
          const EmptyState(Icons.devices_other_rounded, 'No devices found')
        else ...[
          Wrap(spacing: 12, runSpacing: 6, children: [
            for (final k in ['available', 'held', 'reserved', 'occupied', 'maintenance', 'yours'])
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.circle, size: 9, color: statusColor(k)),
                const SizedBox(width: 4),
                Text(k, style: TextStyle(fontSize: 11, color: PX.muted)),
              ]),
          ]),
          for (final t in ['PC', 'PS5', 'VR'])
            if (seats.any((s) => sv(s['type']) == t)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 18, bottom: 10),
                child: Row(children: [
                  DeviceArt(t, size: 34),
                  const SizedBox(width: 10),
                  Text(seatTypeName(t), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const Spacer(),
                  Text('${seats.where((s) => sv(s['type']) == t && sv(s['availability']) == 'available').length} free', style: TextStyle(color: PX.success, fontWeight: FontWeight.w700, fontSize: 12)),
                ]),
              ),
              Wrap(spacing: 10, runSpacing: 10, children: [for (final s in seats.where((s) => sv(s['type']) == t)) _seatTile(s as Map, tileW)]),
            ],
          const SizedBox(height: 20),
          Text('Availability is checked again by the server when you book. If any seat is taken, nothing is booked.', style: TextStyle(color: PX.muted, fontSize: 12)),
        ],
      ]),
    );
  }
}
