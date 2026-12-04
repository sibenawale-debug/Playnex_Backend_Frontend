import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

/// Khalti checkout. The app never decides that a payment succeeded: it only
/// shows what GET /payments/:id/status (server-verified) reports.
class PaymentScreen extends ConsumerStatefulWidget {
  final String bookingId;
  final String purpose; // DEPOSIT | BALANCE
  const PaymentScreen({super.key, required this.bookingId, required this.purpose});
  @override
  ConsumerState<PaymentScreen> createState() => _PaymentState();
}

class _PaymentState extends ConsumerState<PaymentScreen> with WidgetsBindingObserver {
  String? _paymentId, _amount, _status, _error, _url;
  bool _creating = false, _checking = false;
  Timer? _poll;

  bool get _final => ['COMPLETED', 'FAILED', 'REVIEW'].contains(_status);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && _paymentId != null && !_final) _check();
  }

  Future<void> _start() async {
    if (_creating) return; // never double-submit
    setState(() {
      _creating = true;
      _error = null;
    });
    try {
      final kind = widget.purpose == 'DEPOSIT' ? 'deposit' : 'balance';
      final d = await Api.i.post('/payments/khalti/${widget.bookingId}/$kind');
      final pay = (d['payment'] ?? d) as Map;
      _paymentId = sv(pay['paymentId']);
      _amount = sv(pay['amount']);
      _status = sv(pay['status']).isEmpty ? 'PENDING' : sv(pay['status']);
      _url = sv(pay['paymentUrl']);
      await _openCheckout();
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 5), (_) => _check());
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _openCheckout() async {
    final ok = _url == null || _url!.isEmpty
        ? false
        : await launchUrl(Uri.parse(_url!), mode: LaunchMode.externalApplication);
    if (!ok && mounted) setState(() => _error = 'Could not open the Khalti checkout page.');
  }

  Future<void> _check() async {
    if (_paymentId == null || _checking || _final) return;
    _checking = true;
    try {
      final d = await Api.i.get('/payments/$_paymentId/status');
      final p = d['payment'] ?? d;
      if (!mounted) return;
      setState(() => _status = sv(p['status']));
      if (_final) {
        _poll?.cancel();
        ref.invalidate(myBookingsProvider);
        ref.invalidate(myPaymentsProvider);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final deposit = widget.purpose == 'DEPOSIT';
    Widget body;
    if (_status == 'COMPLETED') {
      body = Column(children: [
        const EmptyState(Icons.check_circle_rounded, 'Payment verified',
            message: 'Khalti confirmed your payment and the server has recorded it.'),
        if (deposit) PxButton('View QR ticket', onPressed: () => context.pushReplacement('/gamer/ticket/${widget.bookingId}')),
        const SizedBox(height: 10),
        PxButton('Back to booking', outlined: true, onPressed: () => context.pop()),
      ]);
    } else if (_status == 'FAILED') {
      body = Column(children: [
        const EmptyState(Icons.error_rounded, 'Payment not completed', message: 'No money was recorded. You can try again.'),
        PxButton('Try again', loading: _creating, onPressed: () {
          setState(() {
            _paymentId = null;
            _status = null;
          });
          _start();
        }),
      ]);
    } else if (_status == 'REVIEW') {
      body = Column(children: [
        const EmptyState(Icons.policy_rounded, 'Payment under review',
            message: 'We could not automatically verify this transaction. Staff will review it. Do not pay again.'),
        PxButton('Back to booking', outlined: true, onPressed: () => context.pop()),
      ]);
    } else if (_paymentId != null) {
      body = Column(children: [
        const SizedBox(height: 20),
        const CircularProgressIndicator(),
        const SizedBox(height: 20),
        const Text('Waiting for Khalti confirmation…', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Finish the payment in the Khalti page, then return to this app. We check with the server automatically.',
            textAlign: TextAlign.center, style: TextStyle(color: PX.muted)),
        const SizedBox(height: 24),
        PxButton('Check payment status', outlined: true, onPressed: _check),
        const SizedBox(height: 10),
        PxButton('Reopen Khalti', outlined: true, onPressed: _openCheckout),
      ]);
    } else {
      body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        PxCard(
          child: Column(children: [
            Icon(Icons.account_balance_wallet_rounded, size: 42, color: PX.secondary),
            const SizedBox(height: 10),
            Text(deposit ? 'Pay booking deposit' : 'Pay outstanding balance',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('You will be sent to Khalti to complete payment securely. Playnex never sees your Khalti PIN or password.',
                textAlign: TextAlign.center, style: TextStyle(color: PX.muted)),
          ]),
        ),
        PxButton('Pay with Khalti', icon: Icons.lock_rounded, loading: _creating, onPressed: _start),
      ]);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Khalti payment')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (_amount != null) Center(child: Text(npr(_amount), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900))),
        if (_error != null)
          Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(_error!, style: const TextStyle(color: PX.error))),
        body,
      ]),
    );
  }
}

class PaymentHistoryScreen extends ConsumerWidget {
  const PaymentHistoryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(myPaymentsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Payment history')),
      body: asyncView<List>(data, (list) {
        if (list.isEmpty) return const EmptyState(Icons.receipt_long_rounded, 'No payments yet');
        return RefreshIndicator(
          onRefresh: () async => ref.refresh(myPaymentsProvider.future),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final p = list[i];
              return PxCard(
                onTap: sv(p['status']) == 'COMPLETED' ? () => context.push('/gamer/receipt/${p['id']}') : null,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${sv(p['purpose'])} • ${sv(p['provider']) == 'ESEWA' ? 'eSewa' : 'Khalti'}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(fmtDateTime(p['createdAt']), style: TextStyle(color: PX.muted, fontSize: 12)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(npr(p['amount']), style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    StatusBadge(sv(p['status'])),
                  ]),
                ]),
              );
            },
          ),
        );
      }, onRetry: () => ref.invalidate(myPaymentsProvider)),
    );
  }
}

class ReceiptScreen extends StatelessWidget {
  final String paymentId;
  const ReceiptScreen({super.key, required this.paymentId});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Receipt')),
        body: FutureBuilder(
          future: Api.i.get('/payments/$paymentId/receipt'),
          builder: (_, snap) {
            if (snap.connectionState != ConnectionState.done) return const LoadingView();
            if (snap.hasError) return ErrorView(snap.error.toString());
            final raw = snap.data;
            final r = raw is Map ? (raw['receipt'] ?? raw['payment'] ?? raw) : {};
            final rows = <Widget>[];
            void add(String k, dynamic v) {
              if (v == null || v is Map || v is List || sv(v).isEmpty) return;
              rows.add(KV(k, sv(v)));
            }
            if (r is Map) {
              r.forEach((k, v) {
                final key = sv(k);
                if (key.toLowerCase().contains('amount')) {
                  add(key, npr(v));
                } else if (key.endsWith('At') && v != null) {
                  add(key, fmtDateTime(v));
                } else {
                  add(key, v);
                }
              });
            }
            return ListView(padding: const EdgeInsets.all(20), children: [PxCard(child: Column(children: rows))]);
          },
        ),
      );
}
