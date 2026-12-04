import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app/theme.dart';

// ------------------------------------------------------------------ logo
class PxLogo extends StatelessWidget {
  final double size;
  const PxLogo({super.key, this.size = 84});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.28),
          gradient: PX.gradMain,
          boxShadow: [BoxShadow(color: tint(PX.primary, 120), blurRadius: size * 0.4, spreadRadius: 1)],
        ),
        child: Icon(Icons.sports_esports_rounded, size: size * 0.56, color: Colors.white),
      );
}

// --------------------------------------------------------------- shimmer
class _Slide extends GradientTransform {
  final double p;
  const _Slide(this.p);
  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * p, 0, 0);
}

class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            colors: [PX.surface2, Color.lerp(PX.surface2, PX.text, 0.10)!, PX.surface2],
            stops: const [0.1, 0.3, 0.4],
            begin: const Alignment(-1, -0.3),
            end: const Alignment(1, 0.3),
            transform: _Slide(_c.value * 3 - 1),
          ).createShader(r),
          child: child,
        ),
      );
}

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const SkeletonBox({super.key, this.width, this.height = 16, this.radius = 10});
  @override
  Widget build(BuildContext context) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: PX.surface2, borderRadius: BorderRadius.circular(radius)));
}

class SkeletonList extends StatelessWidget {
  final int count;
  const SkeletonList({super.key, this.count = 3});
  @override
  Widget build(BuildContext context) => Shimmer(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(children: [
            for (var i = 0; i < count; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: PX.surface, borderRadius: BorderRadius.circular(20)),
                child: const Row(children: [
                  SkeletonBox(width: 56, height: 56, radius: 16),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SkeletonBox(width: 140, height: 16),
                      SizedBox(height: 10),
                      SkeletonBox(height: 12),
                      SizedBox(height: 8),
                      SkeletonBox(width: 90, height: 12),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
      );
}

// ------------------------------------------------------------- animation
/// Fade + slide-up entrance. [delayMs] staggers siblings.
class FadeIn extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const FadeIn({super.key, required this.child, this.delayMs = 0});
  @override
  Widget build(BuildContext context) {
    final total = 450 + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delayMs / total, 1, curve: Curves.easeOutCubic),
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 18), child: c)),
      child: child,
    );
  }
}

class Floating extends StatefulWidget {
  final Widget child;
  const Floating({super.key, required this.child});
  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, c) => Transform.translate(offset: Offset(0, math.sin(_c.value * math.pi) * -10), child: c),
      );
}

class Pulse extends StatefulWidget {
  final Color? color;
  const Pulse({super.key, this.color});
  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final col = widget.color ?? PX.success;
    return AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: col,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: tint(col, (40 + 120 * _c.value).toInt()), blurRadius: 4 + 8 * _c.value, spreadRadius: 1 + 3 * _c.value)],
          ),
        ),
      );
  }
}

class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Pressable({super.key, required this.child, this.onTap});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onTap!();
              },
        child: AnimatedScale(scale: _down ? 0.97 : 1, duration: const Duration(milliseconds: 110), child: widget.child),
      );
}

// ---------------------------------------------------------- device art
List<Color> deviceColors(String type) {
  switch (type) {
    case 'PS5':
      return const [Color(0xFF2563EB), Color(0xFF06B6D4)];
    case 'VR':
      return const [Color(0xFFEC4899), Color(0xFF8B5CF6)];
    default:
      return const [Color(0xFF7C3AED), Color(0xFF3B82F6)];
  }
}

IconData deviceIcon(String type) =>
    type == 'PS5' ? Icons.sports_esports_rounded : type == 'VR' ? Icons.vrpano_rounded : Icons.desktop_windows_rounded;

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0x14FFFFFF)
      ..strokeWidth = 1;
    const step = 14.0;
    for (var x = 0.0; x < s.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, s.height), p);
    }
    for (var y = 0.0; y < s.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Illustrated device tile (no external images needed).
class DeviceArt extends StatelessWidget {
  final String type;
  final double size;
  final double? height;
  const DeviceArt(this.type, {super.key, this.size = 56, this.height});
  @override
  Widget build(BuildContext context) {
    final h = height ?? size;
    final r = math.min(size, h) * 0.28;
    return ClipRRect(
      borderRadius: BorderRadius.circular(r),
      child: Container(
        width: size,
        height: h,
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: deviceColors(type))),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _GridPainter())),
          Positioned(right: -size * 0.2, top: -h * 0.25, child: Container(width: size * 0.7, height: size * 0.7, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x26FFFFFF)))),
          Center(child: Icon(deviceIcon(type), size: math.min(size, h) * 0.52, color: Colors.white)),
        ]),
      ),
    );
  }
}

// -------------------------------------------------------- progress ring
class _RingPainter extends CustomPainter {
  final double progress;
  final double stroke;
  final List<Color> colors;
  _RingPainter(this.progress, this.stroke, this.colors);
  @override
  void paint(Canvas canvas, Size s) {
    final rect = (Offset.zero & s).deflate(stroke / 2);
    canvas.drawArc(rect, 0, math.pi * 2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..color = PX.surface2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(colors: colors, transform: const GradientRotation(-math.pi / 2)).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress.clamp(0.0, 1.0), false, p);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress || old.colors != colors;
}

class ProgressRing extends StatelessWidget {
  final double progress;
  final double size;
  final double stroke;
  final List<Color>? colors;
  final Widget child;
  const ProgressRing({super.key, required this.progress, required this.child, this.size = 240, this.stroke = 14, this.colors});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _RingPainter(progress, stroke, colors ?? [PX.primary, PX.secondary]), child: Center(child: child)),
      );
}

/// Forces white text/icons on top of accent gradients (readable in light and dark mode).
class OnGradient extends StatelessWidget {
  final Widget child;
  const OnGradient({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: IconTheme.merge(data: const IconThemeData(color: Colors.white), child: child),
      );
}

// ---------------------------------------------------------------- ticket
class _NotchClipper extends CustomClipper<Path> {
  final bool top;
  final double r;
  _NotchClipper(this.top, this.r);
  @override
  Path getClip(Size s) {
    const c = Radius.circular(24);
    final base = Path()
      ..addRRect(RRect.fromRectAndCorners(Offset.zero & s,
          topLeft: top ? c : Radius.zero, topRight: top ? c : Radius.zero, bottomLeft: top ? Radius.zero : c, bottomRight: top ? Radius.zero : c));
    final y = top ? s.height : 0.0;
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: r))
      ..addOval(Rect.fromCircle(center: Offset(s.width, y), radius: r));
    return Path.combine(PathOperation.difference, base, holes);
  }

  @override
  bool shouldReclip(covariant _NotchClipper old) => false;
}

class _Dashes extends StatelessWidget {
  const _Dashes();
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, c) {
          final n = (c.maxWidth / 12).floor();
          return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i < n; i++) Container(width: 6, height: 2, color: PX.muted.withAlpha(90)),
          ]);
        },
      );
}

/// Boarding-pass style card: gradient top, notched dashed divider, solid bottom.
class TicketCard extends StatelessWidget {
  final Widget top;
  final Widget bottom;
  final Gradient? gradient;
  const TicketCard({super.key, required this.top, required this.bottom, this.gradient});
  @override
  Widget build(BuildContext context) => Column(children: [
        ClipPath(
          clipper: _NotchClipper(true, 12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            decoration: BoxDecoration(gradient: gradient ?? PX.gradMain),
            child: OnGradient(child: top),
          ),
        ),
        ClipPath(
          clipper: _NotchClipper(false, 12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            color: PX.surface,
            child: Column(children: [
              const Padding(padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4), child: _Dashes()),
              const SizedBox(height: 8),
              bottom,
            ]),
          ),
        ),
      ]);
}

class GradientFab extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const GradientFab(this.label, this.icon, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            gradient: PX.gradMain,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [BoxShadow(color: tint(PX.primary, 110), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
          ]),
        ),
      );
}
