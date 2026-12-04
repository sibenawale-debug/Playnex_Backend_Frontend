import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../app/theme.dart';
import 'ui_kit.dart';

class PxCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;
  final Gradient? gradient;
  const PxCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.color, this.gradient});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          decoration: BoxDecoration(
            color: gradient == null ? (color ?? PX.surface) : null,
            gradient: gradient,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: PX.border),
            boxShadow: (PX.dark || gradient != null) ? null : const [BoxShadow(color: Color(0x120F172A), blurRadius: 14, offset: Offset(0, 5))],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              child: Padding(padding: padding, child: gradient == null ? child : OnGradient(child: child)),
            ),
          ),
        ),
      );
}

class PxButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool outlined;
  final IconData? icon;
  const PxButton(this.label, {super.key, this.onPressed, this.loading = false, this.outlined = false, this.icon});
  @override
  Widget build(BuildContext context) {
    final child = loading
        ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ]);
    final cb = loading ? null : onPressed;
    return outlined
        ? OutlinedButton(onPressed: cb, child: child)
        : FilledButton(onPressed: cb, child: child);
  }
}

class PxField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool obscure;
  final TextInputType? keyboard;
  final String? Function(String?)? validator;
  final Widget? suffix;
  final int maxLines;
  const PxField(this.controller, this.label,
      {super.key, this.obscure = false, this.keyboard, this.validator, this.suffix, this.maxLines = 1});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboard,
          validator: validator,
          maxLines: obscure ? 1 : maxLines,
          decoration: InputDecoration(labelText: label, suffixIcon: suffix),
        ),
      );
}

Color statusColor(String s) {
  switch (s) {
    case 'CONFIRMED':
    case 'COMPLETED':
    case 'ACTIVE':
    case 'available':
    case 'REGISTERED':
    case 'OPEN':
      return PX.success;
    case 'PENDING_DEPOSIT':
    case 'PENDING':
    case 'INITIATED':
    case 'held':
    case 'WAITING':
    case 'REVIEW':
    case 'MAINTENANCE':
    case 'maintenance':
      return PX.warning;
    case 'CHECKED_IN':
    case 'IN_PROGRESS':
    case 'occupied':
    case 'NOTIFIED':
    case 'yours':
      return PX.secondary;
    case 'CANCELLED':
    case 'EXPIRED':
    case 'NO_SHOW':
    case 'FAILED':
    case 'INACTIVE':
      return PX.error;
    default:
      return PX.muted;
  }
}

class StatusBadge extends StatelessWidget {
  final String status;
  const StatusBadge(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: tint(c, 38), borderRadius: BorderRadius.circular(20), border: Border.all(color: tint(c, 90))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.circle, size: 7, color: c),
        const SizedBox(width: 6),
        Text(status.replaceAll('_', ' '), style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 10.5, letterSpacing: 0.4)),
      ]),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.all(16), child: SkeletonList());
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  const EmptyState(this.icon, this.title, {super.key, this.message});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [tint(PX.primary, 90), tint(PX.primary, 10)]),
                border: Border.all(color: tint(PX.secondary, 60)),
              ),
              child: Icon(icon, size: 44, color: PX.secondary),
            ),
            const SizedBox(height: 18),
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(message!, style: TextStyle(color: PX.muted, height: 1.4), textAlign: TextAlign.center),
            ],
          ]),
        ),
      );
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorView(this.message, {super.key, this.onRetry});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 48, color: PX.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                  onPressed: onRetry,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(140, 44)),
                  child: const Text('Try again')),
            ],
          ]),
        ),
      );
}

/// Renders an AsyncValue with consistent loading / error states.
Widget asyncView<T>(AsyncValue<T> v, Widget Function(T) builder, {VoidCallback? onRetry}) =>
    v.when(
      data: builder,
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(e.toString(), onRetry: onRetry),
    );

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          if (trailing != null) trailing!,
        ]),
      );
}

class KV extends StatelessWidget {
  final String k;
  final String v;
  final bool bold;
  const KV(this.k, this.v, {super.key, this.bold = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 4, child: Text(k, style: TextStyle(color: PX.muted))),
          Expanded(
              flex: 6,
              child: Text(v,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600))),
        ]),
      );
}

IconData seatIcon(String type) =>
    type == 'PS5' ? Icons.sports_esports_rounded : type == 'VR' ? Icons.vrpano_rounded : Icons.desktop_windows_rounded;
String seatTypeName(String type) => type == 'PS5' ? 'PlayStation 5' : type == 'VR' ? 'VR' : 'Gaming PC';

void toast(BuildContext c, String m, {bool error = false}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), backgroundColor: error ? PX.error : const Color(0xFF1E293B)));
}

Future<bool> confirmDialog(BuildContext c, String title, String body, {String yes = 'Confirm'}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (_) => AlertDialog(
      backgroundColor: PX.surface,
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Back')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
      ],
    ),
  );
  return r ?? false;
}

/// Runs an API action; shows backend errors as a snack bar. Returns true on success.
Future<bool> guard(BuildContext c, Future<dynamic> Function() f, {String? ok}) async {
  try {
    await f();
    if (ok != null && c.mounted) toast(c, ok);
    return true;
  } catch (e) {
    if (c.mounted) toast(c, e.toString(), error: true);
    return false;
  }
}
