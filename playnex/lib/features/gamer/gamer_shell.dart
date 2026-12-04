import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../app/theme_controller.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/ui_kit.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import '../shared/notifications_page.dart';
import '../shared/profile_page.dart';

class GamerShell extends ConsumerStatefulWidget {
  const GamerShell({super.key});
  @override
  ConsumerState<GamerShell> createState() => _GamerShellState();
}

class _GamerShellState extends ConsumerState<GamerShell> {
  int get _tab => ref.read(shellTabProvider);
  set _tab(int v) => ref.read(shellTabProvider.notifier).state = v;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    // Lightweight refresh of in-app notifications while the app is open.
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => ref.invalidate(notificationsProvider));
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unread = (ref.watch(notificationsProvider).valueOrNull?['unreadCount'] ?? 0) as int;
    return Scaffold(
      body: IndexedStack(index: _tab, children: [
        HomePage(goTab: (i) => setState(() => _tab = i)),
        const BookingsPage(),
        const GamesPage(),
        const NotificationsPage(),
        ProfilePage(onBookings: () => setState(() => _tab = 1)),
      ]),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          _tab <= 1 ? GradientFab('Book a seat', Icons.add_rounded, () => context.push('/gamer/book')) : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
          const NavigationDestination(icon: Icon(Icons.confirmation_number_outlined), selectedIcon: Icon(Icons.confirmation_number_rounded), label: 'Bookings'),
          const NavigationDestination(icon: Icon(Icons.sports_esports_outlined), selectedIcon: Icon(Icons.sports_esports_rounded), label: 'Games'),
          NavigationDestination(
              icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_outlined)),
              selectedIcon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_rounded)),
              label: 'Alerts'),
          const NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profile'),
        ],
      ),
    );
  }
}

// ======================= HOME =======================
class HomePage extends ConsumerWidget {
  final void Function(int) goTab;
  const HomePage({super.key, required this.goTab});

  String _greeting() {
    final h = nptNow().hour;
    return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final photo = ref.watch(profileProvider).valueOrNull?['profilePhotoUrl']?.toString();
    final unread = (ref.watch(notificationsProvider).valueOrNull?['unreadCount'] ?? 0) as int;
    final seats = ref.watch(seatsProvider);
    final bookings = ref.watch(myBookingsProvider);
    final tournaments = ref.watch(tournamentsProvider);
    final rating = ref.watch(feedbackSummaryProvider).valueOrNull;
    final first = '${auth.user?['name'] ?? 'Gamer'}'.split(' ').first;
    final active = (seats.valueOrNull ?? []).where((s) => sv(s['status']) == 'ACTIVE').length;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(seatsProvider);
          ref.invalidate(myBookingsProvider);
          ref.invalidate(tournamentsProvider);
          ref.invalidate(notificationsProvider);
        },
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 110), children: [
          FadeIn(
            child: Row(children: [
              Avatar(photo, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_greeting(), style: TextStyle(color: PX.muted, fontSize: 13)),
                  Text('$first 👋', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900), overflow: TextOverflow.ellipsis),
                ]),
              ),
              Pressable(
                onTap: () => goTab(3),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: PX.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: PX.border)),
                  child: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_rounded)),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 20),

          // live session banner
          bookings.maybeWhen(
            data: (list) {
              final live = list.where((b) => sv(b['status']) == 'IN_PROGRESS').toList();
              if (live.isEmpty) return const SizedBox.shrink();
              final b = live.first;
              return FadeIn(
                delayMs: 40,
                child: PxCard(
                  gradient: const LinearGradient(colors: [Color(0xFF065F46), Color(0xFF0E7490)]),
                  onTap: () => context.push('/gamer/session/${b['id']}'),
                  child: Row(children: [
                    const Pulse(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('SESSION IN PROGRESS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
                        const SizedBox(height: 2),
                        Text('${seatCodes(b)} • tap to view your timer', style: const TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                    ),
                    const Icon(Icons.timer_rounded),
                  ]),
                ),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),

          // hero
          FadeIn(
            delayMs: 80,
            child: Container(
              height: 190,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: PX.gradMain,
                boxShadow: [BoxShadow(color: tint(PX.primary, 90), blurRadius: 24, offset: const Offset(0, 10))],
              ),
              child: Stack(children: [
                Positioned(right: -30, top: -30, child: Container(width: 160, height: 160, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x1FFFFFFF)))),
                Positioned(right: 24, bottom: 20, child: Floating(child: Icon(Icons.sports_esports_rounded, size: 84, color: Colors.white.withAlpha(235)))),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Text('Squad up.\nBook your seats.', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.15, color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(active == 0 ? 'Stations ready for you' : '$active stations in service', style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => context.push('/gamer/book'),
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF0B1020), minimumSize: const Size(150, 44)),
                      child: const Text('Quick Book'),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
          if (rating != null && numOf(rating['totalReviews']) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Pressable(
                onTap: () => context.push('/gamer/reviews'),
                child: Row(children: [
                  Icon(Icons.star_rounded, color: PX.warning, size: 20),
                  const SizedBox(width: 6),
                  Text('${numOf(rating['averageRating']).toStringAsFixed(1)} rating', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('  •  ${rating['totalReviews']} reviews from gamers', style: TextStyle(color: PX.muted)),
                ]),
              ),
            ),

          const SectionTitle('Choose your setup'),
          SizedBox(
            height: 184,
            child: seats.when(
              data: (list) {
                final cats = ['PC', 'PS5', 'VR'].where((t) => list.any((s) => sv(s['type']) == t)).toList();
                if (cats.isEmpty) return const EmptyState(Icons.devices_other_rounded, 'No devices yet');
                return ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final t in cats)
                      Builder(builder: (_) {
                        final items = list.where((s) => sv(s['type']) == t && sv(s['status']) == 'ACTIVE').toList();
                        final rates = items.map((s) => numOf(s['ratePerHour'])).toList()..sort();
                        return Pressable(
                          onTap: () => context.push('/gamer/book'),
                          child: Container(
                            width: 158,
                            margin: const EdgeInsets.only(right: 12),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: PX.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: PX.border)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              DeviceArt(t, size: 142, height: 84),
                              const SizedBox(height: 10),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(seatTypeName(t), style: const TextStyle(fontWeight: FontWeight.w800)),
                                  Text('${items.length} in service', style: TextStyle(color: PX.muted, fontSize: 12)),
                                  if (rates.isNotEmpty) Text('from ${npr(rates.first).replaceAll('.00', '')}/h', style: TextStyle(color: PX.secondary, fontWeight: FontWeight.w700, fontSize: 12)),
                                ]),
                              ),
                            ]),
                          ),
                        );
                      }),
                  ],
                );
              },
              loading: () => Shimmer(child: Row(children: List.generate(2, (_) => const Padding(padding: EdgeInsets.only(right: 12), child: SkeletonBox(width: 158, height: 176, radius: 22))))),
              error: (e, _) => ErrorView('$e', onRetry: () => ref.invalidate(seatsProvider)),
            ),
          ),

          const SectionTitle('Next up'),
          asyncView<List>(bookings, (list) {
            final now = DateTime.now().toUtc();
            final up = list
                .where((b) => ['PENDING_DEPOSIT', 'CONFIRMED', 'CHECKED_IN'].contains(sv(b['status'])) && DateTime.parse(sv(b['endAt'])).isAfter(now))
                .take(2)
                .toList();
            if (up.isEmpty) {
              return PxCard(child: Row(children: [Icon(Icons.event_available_rounded, color: PX.muted), SizedBox(width: 12), Expanded(child: Text('Nothing booked yet. Tap “Book a seat” to reserve your spot.', style: TextStyle(color: PX.muted)))]));
            }
            return Column(children: [for (var i = 0; i < up.length; i++) FadeIn(delayMs: i * 70, child: BookingCard(up[i]))]);
          }, onRetry: () => ref.invalidate(myBookingsProvider)),

          SectionTitle('Tournaments', trailing: TextButton(onPressed: () => context.push('/gamer/tournaments'), child: const Text('See all'))),
          SizedBox(
            height: 160,
            child: tournaments.when(
              data: (list) {
                final open = list.where((t) => sv(t['status']) == 'OPEN').toList();
                if (open.isEmpty) return PxCard(child: Text('No upcoming tournaments right now.', style: TextStyle(color: PX.muted)));
                return ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (var i = 0; i < open.length; i++)
                      Pressable(
                        onTap: () => context.push('/gamer/tournaments'),
                        child: Container(
                          width: 260,
                          margin: const EdgeInsets.only(right: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [deviceColors(i.isEven ? 'VR' : 'PS5')[0], deviceColors(i.isEven ? 'VR' : 'PS5')[1]]),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              const Icon(Icons.emoji_events_rounded, size: 22, color: Colors.white),
                              const Spacer(),
                              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(20)), child: const Text('FREE ENTRY', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Colors.white))),
                            ]),
                            const Spacer(),
                            Text(sv(open[i]['title']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
                            Text(fmtDateTime(open[i]['startAt']), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: (numOf(open[i]['registeredCount']) / (numOf(open[i]['maxParticipants']) == 0 ? 1 : numOf(open[i]['maxParticipants']))).toDouble().clamp(0.0, 1.0),
                                minHeight: 6,
                                backgroundColor: Colors.black26,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text('${open[i]['registeredCount']}/${open[i]['maxParticipants']} joined', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                          ]),
                        ),
                      ),
                  ],
                );
              },
              loading: () => Shimmer(child: Row(children: const [SkeletonBox(width: 260, height: 150, radius: 22)])),
              error: (e, _) => ErrorView('$e', onRetry: () => ref.invalidate(tournamentsProvider)),
            ),
          ),
        ]),
      ),
    );
  }
}

// ======================= BOOKINGS =======================
class BookingCard extends StatelessWidget {
  final dynamic b;
  const BookingCard(this.b, {super.key});
  @override
  Widget build(BuildContext context) {
    final st = sv(b['status']);
    return PxCard(
      onTap: () => context.push('/gamer/booking/${b['id']}'),
      child: Row(children: [
        DeviceArt(firstSeatType(b), size: 58),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(seatCodes(b), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16), overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Text(fmtDate(b['startAt']), style: TextStyle(color: PX.muted, fontSize: 12)),
            Text('${fmtTime(b['startAt'])} – ${fmtTime(b['endAt'])}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          StatusBadge(st),
          const SizedBox(height: 8),
          Text(npr(b['totalAmount']).replaceAll('.00', ''), style: TextStyle(color: PX.secondary, fontWeight: FontWeight.w800)),
        ]),
      ]),
    );
  }
}

class BookingsPage extends ConsumerWidget {
  const BookingsPage({super.key});
  static const _groups = {
    'Upcoming': ['PENDING_DEPOSIT', 'CONFIRMED'],
    'Active': ['CHECKED_IN', 'IN_PROGRESS'],
    'Done': ['COMPLETED'],
    'Cancelled': ['CANCELLED', 'EXPIRED', 'NO_SHOW'],
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(myBookingsProvider);
    return SafeArea(
      child: DefaultTabController(
        length: _groups.length,
        child: Column(children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Align(alignment: Alignment.centerLeft, child: Text('My bookings', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: PX.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: PX.border)),
            child: TabBar(
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(gradient: PX.gradMain, borderRadius: BorderRadius.circular(12)),
              labelColor: Colors.white,
              unselectedLabelColor: PX.muted,
              labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
              tabs: _groups.keys.map((k) => Tab(height: 38, text: k)).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: asyncView<List>(
              data,
              (list) => TabBarView(
                children: _groups.values.map((statuses) {
                  final items = list.where((b) => statuses.contains(sv(b['status']))).toList();
                  return RefreshIndicator(
                    onRefresh: () async => ref.refresh(myBookingsProvider.future),
                    child: items.isEmpty
                        ? ListView(children: const [SizedBox(height: 60), EmptyState(Icons.event_busy_rounded, 'Nothing here yet', message: 'Your bookings in this category will appear here.')])
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                            itemCount: items.length,
                            itemBuilder: (_, i) => FadeIn(delayMs: i * 50, child: BookingCard(items[i]))),
                  );
                }).toList(),
              ),
              onRetry: () => ref.invalidate(myBookingsProvider),
            ),
          ),
        ]),
      ),
    );
  }
}

// ======================= GAMES =======================
/// The backend has no games catalog yet (no model, route or image storage).
/// Flip [kGamesApiAvailable] after adding GET /api/games and map it in a GameCard.
const bool kGamesApiAvailable = false;

class GamesPage extends StatefulWidget {
  const GamesPage({super.key});
  @override
  State<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends State<GamesPage> {
  String _platform = 'All';
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('Games', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          TextField(controller: _search, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search games')),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final p in ['All', 'PC Games', 'PS5 Games']) ChoiceChip(label: Text(p), selected: _platform == p, onSelected: (_) => setState(() => _platform = p)),
          ]),
          const SizedBox(height: 28),
          const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Floating(child: DeviceArt('PS5', size: 110)), SizedBox(width: 16), Floating(child: DeviceArt('PC', size: 110))]),
          const SizedBox(height: 8),
          const EmptyState(Icons.sports_esports_rounded, 'Game library coming soon',
              message: 'Ask staff which titles are installed on each station today. The catalog will appear here once your zone publishes it.'),
        ]),
      );
}
