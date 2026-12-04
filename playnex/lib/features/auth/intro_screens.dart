import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../core/ui_kit.dart';
import '../../core/widgets.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: Alignment(0, -0.2), radius: 1.1, colors: [(PX.dark ? const Color(0xFF241657) : const Color(0xFFE6DEFF)), PX.bg]),
          ),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutBack,
              builder: (_, v, c) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: v, child: c)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                PxLogo(size: 104),
                SizedBox(height: 22),
                Text('PLAYNEX', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 6)),
                SizedBox(height: 6),
                Text('GAMING ZONE • KATHMANDU', style: TextStyle(color: PX.muted, fontSize: 11, letterSpacing: 2)),
              ]),
            ),
          ),
        ),
      );
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeState();
}

class _WelcomeState extends State<WelcomeScreen> {
  final _page = PageController();
  int _i = 0;

  static const _slides = [
    ('PC', 'Pick your station', 'High-end gaming PCs, PS5 and VR — see what is free in real time.'),
    ('PS5', 'Squad up', 'Book several seats at once. Everyone plays together or nobody loses a seat.'),
    ('VR', 'Skip the queue', 'Pay the deposit with Khalti, scan your QR at the door and start playing.'),
  ];

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [(PX.dark ? const Color(0xFF1B1245) : const Color(0xFFE3DBFF)), PX.bg]),
          ),
          child: SafeArea(
            child: Column(children: [
              const Padding(padding: EdgeInsets.fromLTRB(24, 16, 24, 0), child: Row(children: [PxLogo(size: 36), SizedBox(width: 10), Text('PLAYNEX', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3))])),
              Expanded(
                child: PageView.builder(
                  controller: _page,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _i = i),
                  itemBuilder: (_, i) {
                    final s = _slides[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Floating(child: DeviceArt(s.$1, size: 200)),
                        const SizedBox(height: 40),
                        Text(s.$2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 12),
                        Text(s.$3, textAlign: TextAlign.center, style: TextStyle(color: PX.muted, height: 1.5, fontSize: 15)),
                      ]),
                    );
                  },
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < _slides.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.all(4),
                    width: i == _i ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(color: i == _i ? PX.secondary : PX.surface2, borderRadius: BorderRadius.circular(8)),
                  ),
              ]),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  PxButton('Get started', onPressed: () => context.go('/register')),
                  const SizedBox(height: 10),
                  PxButton('I already have an account', outlined: true, onPressed: () => context.go('/login')),
                ]),
              ),
            ]),
          ),
        ),
      );
}
