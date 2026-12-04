import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../app/theme_controller.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../shared/profile_page.dart';
import '../staff/devices_screen.dart';
import '../staff/staff_shell.dart';

class OwnerShell extends ConsumerStatefulWidget {
  const OwnerShell({super.key});
  @override
  ConsumerState<OwnerShell> createState() => _OwnerShellState();
}

class _OwnerShellState extends ConsumerState<OwnerShell> {
  int get _tab => ref.read(shellTabProvider);
  set _tab(int v) => ref.read(shellTabProvider.notifier).state = v;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tab, children: const [
          OwnerDashboard(),
          StaffBookingsPage(),
          DevicesScreen(owner: true, embedded: true),
          ManagePage(),
          ProfilePage(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.insights_rounded), label: 'Dashboard'),
            NavigationDestination(icon: Icon(Icons.event_note_rounded), label: 'Bookings'),
            NavigationDestination(icon: Icon(Icons.devices_other_rounded), label: 'Devices'),
            NavigationDestination(icon: Icon(Icons.tune_rounded), label: 'Manage'),
            NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Profile'),
          ],
        ),
      );
}

class ManagePage extends StatelessWidget {
  const ManagePage({super.key});
  @override
  Widget build(BuildContext context) {
    Widget tile(IconData i, String t, String sub, String path) => PxCard(
          onTap: () => context.push(path),
          child: Row(children: [
            Icon(i, color: PX.secondary, size: 28),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(sub, style: TextStyle(color: PX.muted, fontSize: 12)),
              ]),
            ),
            Icon(Icons.chevron_right, color: PX.muted),
          ]),
        );
    return SafeArea(
      child: ListView(padding: const EdgeInsets.all(20), children: [
        const Text('Manage', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        const SizedBox(height: 16),
        tile(Icons.price_change_rounded, 'Pricing & peak hours', 'Hourly rates and peak rules', '/owner/pricing'),
        tile(Icons.settings_rounded, 'Booking settings', 'Deposit, hours, grace time, refund policy', '/owner/settings'),
        tile(Icons.emoji_events_rounded, 'Tournaments', 'Create and manage free tournaments', '/owner/tournaments'),
        tile(Icons.reviews_rounded, 'Feedback moderation', 'Hide inappropriate reviews', '/owner/moderation'),
        tile(Icons.policy_rounded, 'Payment review', 'Transactions needing attention', '/owner/payment-review'),
        tile(Icons.badge_rounded, 'Add staff member', 'Create a STAFF account', '/owner/new-staff'),
      ]),
    );
  }
}

final _todayTotalProvider = FutureProvider.autoDispose<int>((ref) async {
  final d = (await ref.watch(todayBookingsProvider.future));
  return (d['pagination']?['total'] ?? (d['bookings'] as List).length) as int;
});

class OwnerDashboard extends ConsumerWidget {
  const OwnerDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(dashboardProvider);
    final daily = ref.watch(dailyRevenueProvider);
    final usage = ref.watch(deviceUsageProvider);
    final today = ref.watch(_todayTotalProvider).valueOrNull;
    final active = ref.watch(activeSessionsProvider).valueOrNull?.length;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardProvider);
          ref.invalidate(dailyRevenueProvider);
          ref.invalidate(deviceUsageProvider);
          ref.invalidate(activeSessionsProvider);
          ref.invalidate(todayBookingsProvider);
        },
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('Owner dashboard', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          Text('Last 30 days • verified payments only', style: TextStyle(color: PX.muted)),
          const SizedBox(height: 16),
          asyncView<Map>(dash, (d) {
            final rev = (d['revenue'] as Map?) ?? {};
            final bookings = (d['bookings'] as Map?) ?? {};
            final totalBookings = bookings.values.fold<num>(0, (a, v) => a + numOf(v));
            final refunds = (d['pendingRefunds'] as Map?) ?? {};
            final out = d['outstandingSessionBalances'];
            return Column(children: [
              statGrid([
                statTile('Verified revenue', npr(rev['total']), Icons.payments_rounded, PX.success),
                statTile('Deposit revenue', npr(rev['deposit']), Icons.savings_rounded),
                statTile('Balance revenue', npr(rev['balance']), Icons.account_balance_rounded),
                statTile('Outstanding balances', npr(out is Map ? out['total'] : out), Icons.hourglass_bottom_rounded, PX.warning),
                statTile("Today's bookings", '${today ?? '…'}', Icons.today_rounded),
                statTile('Bookings (30d)', '${totalBookings.toInt()}', Icons.event_note_rounded),
                statTile('Active sessions', '${active ?? '…'}', Icons.timer_rounded, PX.primary),
                statTile('Pending refunds', '${refunds['count'] ?? 0} • ${npr(refunds['amount'])}', Icons.currency_exchange_rounded, PX.warning),
                statTile('New gamers', '${d['newGamers'] ?? 0}', Icons.group_add_rounded),
                statTile('Waitlist requests', '${d['waitingRequests'] ?? 0}', Icons.hourglass_top_rounded),
                statTile('Upcoming tournaments', '${d['activeTournaments'] ?? 0}', Icons.emoji_events_rounded, PX.warning),
                statTile('Completed sessions', '${(d['sessions'] as Map?)?['completed'] ?? 0}', Icons.check_circle_rounded, PX.success),
              ]),
              const SectionTitle('Booking status'),
              PxCard(child: SizedBox(height: 200, child: _statusPie(bookings))),
            ]);
          }, onRetry: () => ref.invalidate(dashboardProvider)),
          const SectionTitle('Daily revenue (NPR)'),
          PxCard(
            child: SizedBox(
              height: 220,
              child: asyncView<List>(daily, (rows) => rows.isEmpty ? const EmptyState(Icons.bar_chart_rounded, 'No verified revenue yet') : _revenueBars(rows), onRetry: () => ref.invalidate(dailyRevenueProvider)),
            ),
          ),
          const SectionTitle('Popular devices (sessions)'),
          PxCard(
            child: SizedBox(
              height: 220,
              child: asyncView<List>(usage, (rows) => rows.isEmpty ? const EmptyState(Icons.bar_chart_rounded, 'No session data yet') : _usageBars(rows), onRetry: () => ref.invalidate(deviceUsageProvider)),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _statusPie(Map bookings) {
    final entries = bookings.entries.where((e) => numOf(e.value) > 0).toList();
    if (entries.isEmpty) return const EmptyState(Icons.pie_chart_rounded, 'No bookings yet');
    return Row(children: [
      Expanded(
        child: PieChart(PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 34,
          sections: [
            for (final e in entries)
              PieChartSectionData(
                value: numOf(e.value).toDouble(),
                color: statusColor(sv(e.key)),
                radius: 44,
                title: '${e.value}',
                titleStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Colors.black),
              ),
          ],
        )),
      ),
      Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              Icon(Icons.circle, size: 10, color: statusColor(sv(e.key))),
              const SizedBox(width: 6),
              Text(sv(e.key).replaceAll('_', ' '), style: const TextStyle(fontSize: 11)),
            ]),
          ),
      ]),
    ]);
  }

  Widget _bars(List<double> values, List<String> labels, Color color) {
    final maxV = values.fold<double>(0, (a, b) => a > b ? a : b);
    return BarChart(BarChartData(
      maxY: maxV == 0 ? 1 : maxV * 1.2,
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 28,
            getTitlesWidget: (v, meta) {
              final i = v.toInt();
              if (i < 0 || i >= labels.length) return const SizedBox.shrink();
              if (labels.length > 8 && i % 2 == 1) return const SizedBox.shrink();
              return Padding(padding: const EdgeInsets.only(top: 6), child: Text(labels[i], style: TextStyle(fontSize: 9, color: PX.muted)));
            },
          ),
        ),
      ),
      barGroups: [
        for (var i = 0; i < values.length; i++)
          BarChartGroupData(x: i, barRods: [BarChartRodData(toY: values[i], color: color, width: 10, borderRadius: BorderRadius.circular(4))]),
      ],
    ));
  }

  Widget _revenueBars(List rows) {
    final vals = rows.map((r) => numOf(r['total']).toDouble()).toList();
    final labels = rows.map((r) {
      final s = sv(r['day']);
      return s.length >= 10 ? s.substring(5, 10) : s;
    }).toList();
    return _bars(vals, labels, PX.secondary);
  }

  Widget _usageBars(List rows) {
    final vals = rows.map((r) => numOf(r['sessions']).toDouble()).toList();
    final labels = rows.map((r) => sv(r['seatCode'])).toList();
    return _bars(vals, labels, PX.primary);
  }
}
