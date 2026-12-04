import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../gamer/feedback_screens.dart';

// ---------------- pricing rules ----------------
class PricingScreen extends ConsumerWidget {
  const PricingScreen({super.key});

  Future<void> _form(BuildContext context, WidgetRef ref, [dynamic rule]) async {
    final name = TextEditingController(text: sv(rule?['name']));
    final rate = TextEditingController(text: rule == null ? '' : numOf(rule['ratePerHour']).toString());
    final start = TextEditingController(text: sv(rule?['startTime']).isEmpty ? '18:00' : sv(rule['startTime']));
    final end = TextEditingController(text: sv(rule?['endTime']).isEmpty ? '22:00' : sv(rule['endTime']));
    final minD = TextEditingController(text: rule == null ? '60' : sv(rule['minDurationMinutes']));
    String type = rule == null ? 'PC' : sv(rule['seatType']);
    bool peak = rule == null ? true : rule['isPeak'] == true;
    final r = await showDialog<Map>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: PX.surface,
          title: Text(rule == null ? 'Add pricing rule' : 'Edit rule'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PxField(name, 'Name (e.g. PC peak)'),
              DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Device type'),
                  items: const [
                    DropdownMenuItem(value: 'PC', child: Text('Gaming PC')),
                    DropdownMenuItem(value: 'PS5', child: Text('PlayStation 5')),
                    DropdownMenuItem(value: 'VR', child: Text('VR')),
                  ],
                  onChanged: (v) => set(() => type = v ?? type)),
              const SizedBox(height: 14),
              PxField(rate, 'Rate per hour (NPR)', keyboard: const TextInputType.numberWithOptions(decimal: true)),
              PxField(start, 'Start time (HH:mm)'),
              PxField(end, 'End time (HH:mm)'),
              PxField(minD, 'Minimum minutes', keyboard: TextInputType.number),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Peak-hour rule'), value: peak, onChanged: (v) => set(() => peak = v)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, {
                      'name': name.text.trim(),
                      'seatType': type,
                      'ratePerHour': double.tryParse(rate.text) ?? 0,
                      'isPeak': peak,
                      'startTime': start.text.trim(),
                      'endTime': end.text.trim(),
                      'minDurationMinutes': int.tryParse(minD.text) ?? 60,
                    }),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (r == null || !context.mounted) return;
    final ok = await guard(context, () => rule == null ? Api.i.post('/pricing/rules', body: r) : Api.i.patch('/pricing/rules/${rule['id']}', body: r), ok: 'Pricing rule saved');
    if (ok) ref.invalidate(pricingRulesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(pricingRulesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Pricing rules')),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _form(context, ref), icon: const Icon(Icons.add), label: const Text('Add rule')),
      body: asyncView<List>(data, (list) {
        if (list.isEmpty) return const EmptyState(Icons.price_change_rounded, 'No pricing rules', message: 'Device hourly rates apply when no rule matches.');
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final r = list[i];
            return PxCard(
              child: Row(children: [
                Icon(seatIcon(sv(r['seatType'])), color: r['isPeak'] == true ? PX.warning : PX.secondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sv(r['name']), style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('${npr(r['ratePerHour'])}/h • ${sv(r['startTime'])}–${sv(r['endTime'])} • min ${r['minDurationMinutes']} min${r['isPeak'] == true ? ' • PEAK' : ''}',
                        style: TextStyle(color: PX.muted, fontSize: 12)),
                  ]),
                ),
                Switch(
                    value: r['isActive'] == true,
                    onChanged: (v) async {
                      if (await guard(context, () => Api.i.patch('/pricing/rules/${r['id']}', body: {'isActive': v}))) ref.invalidate(pricingRulesProvider);
                    }),
                IconButton(icon: const Icon(Icons.edit_rounded), onPressed: () => _form(context, ref, r)),
              ]),
            );
          },
        );
      }, onRetry: () => ref.invalidate(pricingRulesProvider)),
    );
  }
}

// ---------------- booking settings ----------------
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<SettingsScreen> {
  final _c = <String, TextEditingController>{};
  bool _busy = false;
  static const _fields = {
    'depositPerSeat': 'Deposit per seat (NPR)',
    'holdMinutes': 'Deposit hold (minutes)',
    'checkInGraceMinutes': 'Check-in grace (minutes)',
    'openingTime': 'Opening time (HH:mm)',
    'closingTime': 'Closing time (HH:mm)',
    'refundCutoffMinutes': 'Refund cutoff (minutes before start)',
    'refundPolicy': 'Refund policy text',
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final body = <String, dynamic>{};
    _c.forEach((k, c) {
      final t = c.text.trim();
      if (k == 'openingTime' || k == 'closingTime' || k == 'refundPolicy') {
        body[k] = t;
      } else if (k == 'depositPerSeat') {
        body[k] = double.tryParse(t) ?? 0;
      } else {
        body[k] = int.tryParse(t) ?? 0;
      }
    });
    setState(() => _busy = true);
    final ok = await guard(context, () => Api.i.patch('/settings', body: body), ok: 'Settings saved');
    if (ok) ref.invalidate(settingsProvider);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Booking settings')),
      body: asyncView<Map>(data, (s) {
        for (final k in _fields.keys) {
          _c.putIfAbsent(k, () => TextEditingController(text: sv(s[k])));
        }
        return ListView(padding: const EdgeInsets.all(20), children: [
          for (final e in _fields.entries) PxField(_c[e.key]!, e.value, maxLines: e.key == 'refundPolicy' ? 3 : 1),
          PxButton('Save settings', loading: _busy, onPressed: _save),
        ]);
      }, onRetry: () => ref.invalidate(settingsProvider)),
    );
  }
}

// ---------------- feedback moderation ----------------
class ModerationScreen extends ConsumerWidget {
  const ModerationScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(feedbackListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Feedback moderation')),
      body: asyncView<List>(data, (list) {
        if (list.isEmpty) return const EmptyState(Icons.reviews_rounded, 'No visible reviews');
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final f = list[i];
            return PxCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(sv(f['user'] == null ? 'Gamer' : f['user']['name']), style: const TextStyle(fontWeight: FontWeight.w800))),
                  Stars(numOf(f['rating'])),
                ]),
                if (sv(f['comment']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(sv(f['comment']))),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.visibility_off_rounded, color: PX.error),
                    label: const Text('Hide', style: TextStyle(color: PX.error)),
                    onPressed: () async {
                      if (await guard(context, () => Api.i.patch('/feedback/${f['id']}/visibility', body: {'isVisible': false}), ok: 'Review hidden')) {
                        ref.invalidate(feedbackListProvider);
                        ref.invalidate(feedbackSummaryProvider);
                      }
                    },
                  ),
                ),
              ]),
            );
          },
        );
      }, onRetry: () => ref.invalidate(feedbackListProvider)),
    );
  }
}

// ---------------- payment review ----------------
class PaymentReviewScreen extends ConsumerWidget {
  const PaymentReviewScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(reviewPaymentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Payment review')),
      body: asyncView<List>(data, (list) {
        if (list.isEmpty) return const EmptyState(Icons.verified_rounded, 'Nothing to review', message: 'Payments that could not be auto-verified appear here.');
        return RefreshIndicator(
          onRefresh: () async => ref.refresh(reviewPaymentsProvider.future),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final p = list[i];
              return PxCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${sv(p['purpose'])} • ${npr(p['amount'])}', style: const TextStyle(fontWeight: FontWeight.w800))),
                    StatusBadge(sv(p['status'])),
                  ]),
                  KV('Gateway status', sv(p['gatewayStatus'])),
                  KV('Transaction', sv(p['transactionUuid'])),
                  KV('Created', fmtDateTime(p['createdAt'])),
                ]),
              );
            },
          ),
        );
      }, onRetry: () => ref.invalidate(reviewPaymentsProvider)),
    );
  }
}

// ---------------- create staff ----------------
class NewStaffScreen extends StatefulWidget {
  const NewStaffScreen({super.key});
  @override
  State<NewStaffScreen> createState() => _NewStaffState();
}

class _NewStaffState extends State<NewStaffScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await guard(context, () => Api.i.post('/auth/staff', body: {'name': _name.text.trim(), 'email': _email.text.trim().toLowerCase(), 'password': _pass.text}), ok: 'Staff account created');
    if (mounted) setState(() => _busy = false);
    if (ok && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Add staff member')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          PxField(_name, 'Full name'),
          PxField(_email, 'Email', keyboard: TextInputType.emailAddress),
          PxField(_pass, 'Temporary password (12+ characters)', obscure: true),
          PxButton('Create staff account', loading: _busy, onPressed: _save),
        ]),
      );
}
