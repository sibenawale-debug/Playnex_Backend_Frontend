import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';

// ---------- shared / gamer ----------
final seatsProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/seats'))['seats'] as List);

final myBookingsProvider = FutureProvider.autoDispose<List>((ref) async =>
    (await Api.i.get('/bookings/my', q: {'limit': 50}))['bookings'] as List);

final notificationsProvider = FutureProvider<Map>(
    (ref) async => Map.from(await Api.i.get('/notifications', q: {'limit': 50})));

final profileProvider = FutureProvider.autoDispose<Map>(
    (ref) async => Map.from((await Api.i.get('/profile'))['profile']));

final settingsProvider = FutureProvider.autoDispose<Map>(
    (ref) async => Map.from((await Api.i.get('/settings'))['settings']));

final myPaymentsProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/payments/my'))['payments'] as List);

final waitlistProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/waitlist/my'))['entries'] as List);

final tournamentsProvider = FutureProvider.autoDispose<List>((ref) async =>
    (await Api.i.get('/tournaments', q: {'limit': 50}))['tournaments'] as List);

final myTournamentsProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/tournaments/my'))['entries'] as List);

final feedbackSummaryProvider = FutureProvider.autoDispose<Map>(
    (ref) async => Map.from(await Api.i.get('/feedback/summary')));

final feedbackListProvider = FutureProvider.autoDispose<List>((ref) async =>
    (await Api.i.get('/feedback', q: {'limit': 50}))['items'] as List);

final myFeedbackProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/feedback/my'))['feedback'] as List);

// ---------- staff / owner ----------
/// Staff/Owner booking list. Family key = status filter ('' = all).
final allBookingsProvider = FutureProvider.autoDispose.family<List, String>((ref, status) async {
  final q = <String, dynamic>{'limit': 50};
  if (status.isNotEmpty) q['status'] = status;
  return (await Api.i.get('/bookings', q: q))['bookings'] as List;
});

final activeSessionsProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/sessions/active'))['sessions'] as List);

final dashboardProvider = FutureProvider.autoDispose<Map>(
    (ref) async => Map.from(await Api.i.get('/admin/dashboard')));

final dailyRevenueProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/admin/revenue/daily'))['rows'] as List);

final deviceUsageProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/admin/devices'))['devices'] as List);

final pricingRulesProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/pricing/rules'))['rules'] as List);

final reviewPaymentsProvider = FutureProvider.autoDispose<List>(
    (ref) async => (await Api.i.get('/payments/review'))['payments'] as List);
