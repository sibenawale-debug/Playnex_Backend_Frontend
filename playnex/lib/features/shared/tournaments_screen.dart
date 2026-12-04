import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

class TournamentsScreen extends ConsumerWidget {
  final bool manage; // staff/owner view
  const TournamentsScreen({super.key, this.manage = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(tournamentsProvider);
    final mine = manage ? const <dynamic>[] : (ref.watch(myTournamentsProvider).valueOrNull ?? []);
    bool registered(String id) =>
        mine.any((e) => sv(e['tournamentId']) == id && sv(e['status']) == 'REGISTERED');
    Future<void> act(BuildContext c, Future<dynamic> Function() f, String ok) async {
      if (await guard(c, f, ok: ok)) {
        ref.invalidate(tournamentsProvider);
        ref.invalidate(myTournamentsProvider);
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(manage ? 'Manage tournaments' : 'Tournaments')),
      floatingActionButton: manage
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CreateTournamentScreen()));
                if (created == true) ref.invalidate(tournamentsProvider);
              },
              icon: const Icon(Icons.add),
              label: const Text('New'))
          : null,
      body: asyncView<List>(data, (list) {
        if (list.isEmpty) return const EmptyState(Icons.emoji_events_rounded, 'No tournaments yet', message: 'Free-entry tournaments will be listed here.');
        return RefreshIndicator(
          onRefresh: () async => ref.refresh(tournamentsProvider.future),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final t = list[i];
              final id = sv(t['id']);
              final status = sv(t['status']);
              final max = numOf(t['maxParticipants']).toInt();
              final count = numOf(t['registeredCount']).toInt();
              final closes = DateTime.parse(sv(t['registrationClosesAt']));
              final open = status == 'OPEN' && closes.isAfter(DateTime.now().toUtc());
              final isIn = registered(id);
              return PxCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.emoji_events_rounded, color: PX.warning),
                    const SizedBox(width: 10),
                    Expanded(child: Text(sv(t['title']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                    StatusBadge(status),
                  ]),
                  if (sv(t['description']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(sv(t['description']), style: TextStyle(color: PX.muted))),
                  const SizedBox(height: 10),
                  KV('Starts', fmtDateTime(t['startAt'])),
                  KV('Registration closes', fmtDateTime(t['registrationClosesAt'])),
                  KV('Places', '${max - count} left of $max'),
                  const KV('Entry', 'Free'),
                  const SizedBox(height: 8),
                  if (manage)
                    Wrap(spacing: 8, children: [
                      if (status == 'OPEN') OutlinedButton(onPressed: () => act(context, () => Api.i.post('/tournaments/$id/close'), 'Registration closed'), style: OutlinedButton.styleFrom(minimumSize: const Size(100, 40)), child: const Text('Close')),
                      if (status == 'OPEN' || status == 'CLOSED') OutlinedButton(onPressed: () => act(context, () => Api.i.post('/tournaments/$id/complete'), 'Marked completed'), style: OutlinedButton.styleFrom(minimumSize: const Size(100, 40)), child: const Text('Complete')),
                      if (status == 'OPEN' || status == 'CLOSED') OutlinedButton(onPressed: () async {
                        if (await confirmDialog(context, 'Cancel tournament?', 'Registered gamers will be notified.', yes: 'Cancel tournament')) {
                          if (context.mounted) act(context, () => Api.i.post('/tournaments/$id/cancel'), 'Tournament cancelled');
                        }
                      }, style: OutlinedButton.styleFrom(minimumSize: const Size(100, 40), foregroundColor: PX.error, side: const BorderSide(color: PX.error)), child: const Text('Cancel')),
                    ])
                  else if (isIn)
                    PxButton('Cancel my registration', outlined: true, onPressed: () => act(context, () => Api.i.delete('/tournaments/$id/register'), 'Registration cancelled'))
                  else
                    PxButton(open ? (count >= max ? 'Full' : 'Register (free)') : 'Registration closed',
                        onPressed: (open && count < max) ? () => act(context, () => Api.i.post('/tournaments/$id/register'), 'You are registered!') : null),
                ]),
              );
            },
          ),
        );
      }, onRetry: () => ref.invalidate(tournamentsProvider)),
    );
  }
}

class CreateTournamentScreen extends ConsumerStatefulWidget {
  const CreateTournamentScreen({super.key});
  @override
  ConsumerState<CreateTournamentScreen> createState() => _CreateState();
}

class _CreateState extends ConsumerState<CreateTournamentScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _max = TextEditingController(text: '16');
  final Set<String> _seats = {};
  DateTime? _start, _end, _closes;
  bool _busy = false;

  Future<DateTime?> _pick(DateTime? cur) async {
    final now = nptNow();
    final d = await showDatePicker(
        context: context,
        initialDate: cur ?? DateTime(now.year, now.month, now.day),
        firstDate: DateTime(now.year, now.month, now.day),
        lastDate: DateTime(now.year + 1));
    if (d == null || !mounted) return null;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(cur ?? now));
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Widget _dateBtn(String label, DateTime? v, void Function(DateTime) set) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: OutlinedButton.icon(
          onPressed: () async {
            final d = await _pick(v);
            if (d != null) setState(() => set(d));
          },
          icon: const Icon(Icons.event),
          label: Text(v == null ? label : '$label: ${DateFormat('EEE, d MMM • h:mm a').format(v)}'),
        ),
      );

  Future<void> _submit() async {
    if (_title.text.trim().length < 3 || _seats.isEmpty || _start == null || _end == null || _closes == null) {
      toast(context, 'Fill in title, seats and all three dates.', error: true);
      return;
    }
    setState(() => _busy = true);
    final ok = await guard(
        context,
        () => Api.i.post('/tournaments', body: {
              'title': _title.text.trim(),
              'description': _desc.text.trim(),
              'seatIds': _seats.toList(),
              'startAt': nptToIso(_start!),
              'endAt': nptToIso(_end!),
              'registrationClosesAt': nptToIso(_closes!),
              'maxParticipants': int.tryParse(_max.text) ?? 16,
            }),
        ok: 'Tournament created');
    if (mounted) setState(() => _busy = false);
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final seats = (ref.watch(seatsProvider).valueOrNull ?? []).where((s) => sv(s['status']) == 'ACTIVE').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('New tournament')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        PxField(_title, 'Title'),
        PxField(_desc, 'Game / description', maxLines: 3),
        PxField(_max, 'Max participants (2–128)', keyboard: TextInputType.number),
        _dateBtn('Starts', _start, (d) => _start = d),
        _dateBtn('Ends', _end, (d) => _end = d),
        _dateBtn('Registration closes', _closes, (d) => _closes = d),
        const SectionTitle('Seats to reserve'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in seats)
            FilterChip(
              label: Text(sv(s['code'])),
              selected: _seats.contains(sv(s['id'])),
              onSelected: (v) => setState(() => v ? _seats.add(sv(s['id'])) : _seats.remove(sv(s['id']))),
            ),
        ]),
        const SizedBox(height: 8),
        Text('Free-entry tournament. Reserved seats are blocked for normal bookings.', style: TextStyle(color: PX.muted, fontSize: 12)),
        const SizedBox(height: 16),
        PxButton('Create tournament', loading: _busy, onPressed: _submit),
      ]),
    );
  }
}
