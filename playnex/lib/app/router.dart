import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/auth_screens.dart';
import '../features/auth/intro_screens.dart';
import '../features/gamer/gamer_shell.dart';
import '../features/gamer/book_screen.dart';
import '../features/gamer/booking_detail.dart';
import '../features/gamer/payment_screens.dart';
import '../features/gamer/ticket_screen.dart';
import '../features/gamer/waitlist_screen.dart';
import '../features/gamer/feedback_screens.dart';
import '../features/shared/session_screen.dart';
import '../features/shared/tournaments_screen.dart';
import '../features/shared/edit_profile_screen.dart';
import '../features/staff/staff_shell.dart';
import '../features/owner/owner_shell.dart';
import '../features/owner/owner_screens.dart';

String homeFor(String role) =>
    role == 'OWNER' ? '/owner' : role == 'STAFF' ? '/staff' : '/gamer';

final routerProvider = Provider<GoRouter>((ref) {
  final tick = ValueNotifier<int>(0);
  ref.listen(authProvider, (_, __) => tick.value++);
  ref.onDispose(tick.dispose);

  const publicPaths = ['/welcome', '/login', '/register', '/forgot', '/reset'];

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: tick,
    redirect: (context, state) {
      final a = ref.read(authProvider);
      final loc = state.matchedLocation;
      if (!a.ready) return loc == '/splash' ? null : '/splash';
      if (a.user == null) return publicPaths.contains(loc) ? null : '/welcome';
      final home = homeFor(a.role);
      if (loc == '/splash' || publicPaths.contains(loc) && loc != '/reset') return home;
      // Frontend role guard (the backend still enforces roles on every call).
      if (loc.startsWith('/owner') && a.role != 'OWNER') return home;
      if (loc.startsWith('/staff') && a.role != 'STAFF' && a.role != 'OWNER') return home;
      if (loc.startsWith('/gamer') && a.role != 'GAMER') return home;
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(path: '/forgot', builder: (_, __) => const ForgotScreen()),
      GoRoute(
          path: '/reset',
          builder: (_, s) => ResetScreen(initialToken: s.uri.queryParameters['token'] ?? '')),
      GoRoute(path: '/edit-profile', builder: (_, __) => const EditProfileScreen()),
      // ---- gamer ----
      GoRoute(path: '/gamer', builder: (_, __) => const GamerShell()),
      GoRoute(path: '/gamer/book', builder: (_, __) => const BookScreen()),
      GoRoute(
          path: '/gamer/booking/:id',
          builder: (_, s) => BookingDetailScreen(id: s.pathParameters['id']!)),
      GoRoute(
          path: '/gamer/pay/:bookingId/:purpose',
          builder: (_, s) => PaymentScreen(
              bookingId: s.pathParameters['bookingId']!, purpose: s.pathParameters['purpose']!)),
      GoRoute(path: '/gamer/payments', builder: (_, __) => const PaymentHistoryScreen()),
      GoRoute(
          path: '/gamer/receipt/:id',
          builder: (_, s) => ReceiptScreen(paymentId: s.pathParameters['id']!)),
      GoRoute(
          path: '/gamer/ticket/:bookingId',
          builder: (_, s) => TicketScreen(bookingId: s.pathParameters['bookingId']!)),
      GoRoute(
          path: '/gamer/session/:bookingId',
          builder: (_, s) => SessionScreen(bookingId: s.pathParameters['bookingId']!)),
      GoRoute(path: '/gamer/waitlist', builder: (_, __) => const WaitlistScreen()),
      GoRoute(path: '/gamer/tournaments', builder: (_, __) => const TournamentsScreen()),
      GoRoute(path: '/gamer/reviews', builder: (_, __) => const ReviewsScreen()),
      GoRoute(
          path: '/gamer/feedback/:bookingId',
          builder: (_, s) => FeedbackFormScreen(bookingId: s.pathParameters['bookingId']!)),
      // ---- staff ----
      GoRoute(path: '/staff', builder: (_, __) => const StaffShell()),
      GoRoute(
          path: '/staff/session/:bookingId',
          builder: (_, s) =>
              SessionScreen(bookingId: s.pathParameters['bookingId']!, staff: true)),
      GoRoute(path: '/staff/tournaments', builder: (_, __) => const TournamentsScreen(manage: true)),
      // ---- owner ----
      GoRoute(path: '/owner', builder: (_, __) => const OwnerShell()),
      GoRoute(path: '/owner/pricing', builder: (_, __) => const PricingScreen()),
      GoRoute(path: '/owner/settings', builder: (_, __) => const SettingsScreen()),
      GoRoute(path: '/owner/moderation', builder: (_, __) => const ModerationScreen()),
      GoRoute(path: '/owner/payment-review', builder: (_, __) => const PaymentReviewScreen()),
      GoRoute(path: '/owner/new-staff', builder: (_, __) => const NewStaffScreen()),
      GoRoute(path: '/owner/tournaments', builder: (_, __) => const TournamentsScreen(manage: true)),
    ],
  );
});
