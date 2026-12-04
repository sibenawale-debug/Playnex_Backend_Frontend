import 'package:intl/intl.dart';

/// Nepal is UTC+05:45 all year (no daylight saving).
const _npOffset = Duration(hours: 5, minutes: 45);

/// UTC/ISO instant -> a DateTime whose fields are Kathmandu wall-clock time.
DateTime npt(dynamic v) {
  final d = v is DateTime ? v : DateTime.parse(v.toString());
  return d.toUtc().add(_npOffset);
}

DateTime nptNow() => npt(DateTime.now());

/// Kathmandu wall-clock fields -> ISO-8601 UTC string (ends with Z).
String nptToIso(DateTime wall) =>
    DateTime.utc(wall.year, wall.month, wall.day, wall.hour, wall.minute)
        .subtract(_npOffset)
        .toIso8601String();

String fmtDateTime(dynamic v) => DateFormat('EEE, d MMM y • h:mm a').format(npt(v));
String fmtDate(dynamic v) => DateFormat('EEE, d MMM y').format(npt(v));
String fmtTime(dynamic v) => DateFormat('h:mm a').format(npt(v));

String sv(dynamic v) => v == null ? '' : v.toString();
num numOf(dynamic v) => v is num ? v : (num.tryParse(sv(v).replaceAll(',', '')) ?? 0);
String npr(dynamic v) => 'NPR ${NumberFormat('#,##0.00').format(numOf(v))}';

String durationText(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  final h = (s ~/ 3600).toString().padLeft(2, '0');
  final m = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
  final x = (s % 60).toString().padLeft(2, '0');
  return '$h:$m:$x';
}

String minutesBetween(dynamic a, dynamic b) {
  final m = DateTime.parse(sv(b)).difference(DateTime.parse(sv(a))).inMinutes;
  return m % 60 == 0 ? '${m ~/ 60} h' : '${m ~/ 60} h ${m % 60} min';
}

/// "PC-01, PC-02" from a booking's reservations.
String seatCodes(dynamic booking) {
  final list = (booking['reservations'] as List?) ?? const [];
  return list
      .map((r) => sv(r['seat'] == null ? '' : r['seat']['code']))
      .where((s) => s.isNotEmpty)
      .toSet()
      .join(', ');
}

String firstSeatType(dynamic booking) {
  final list = (booking['reservations'] as List?) ?? const [];
  return list.isEmpty || list.first['seat'] == null ? 'PC' : sv(list.first['seat']['type']);
}
