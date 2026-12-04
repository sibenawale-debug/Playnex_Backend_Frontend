import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../app/theme_controller.dart';
import '../auth/auth_controller.dart';

class Avatar extends StatelessWidget {
  final String? photoUrl;
  final double size;
  const Avatar(this.photoUrl, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final url = assetUrl(photoUrl);
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: PX.surface2),
      child: Icon(Icons.person_rounded, size: size * 0.55, color: PX.muted),
    );
    if (url.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(url,
          width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
    );
  }
}

class ProfilePage extends ConsumerWidget {
  final VoidCallback? onBookings;
  const ProfilePage({super.key, this.onBookings});

  Future<void> _pickTheme(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: PX.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => Consumer(builder: (ctx, ref, _) {
        final mode = ref.watch(themeModeProvider);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Appearance', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final m in [
                (ThemeMode.system, 'System default', Icons.phone_android_rounded),
                (ThemeMode.light, 'Light', Icons.light_mode_rounded),
                (ThemeMode.dark, 'Dark', Icons.dark_mode_rounded),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(m.$3),
                  title: Text(m.$2),
                  trailing: mode == m.$1 ? Icon(Icons.check_circle_rounded, color: PX.secondary) : null,
                  onTap: () {
                    Navigator.pop(sheet);
                    ref.read(themeModeProvider.notifier).set(m.$1);
                  },
                ),
            ]),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final profile = ref.watch(profileProvider).valueOrNull;
    final role = auth.role;
    Widget tile(IconData i, String t, VoidCallback f) => PxCard(
          onTap: f,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            Icon(i, color: PX.secondary),
            const SizedBox(width: 14),
            Expanded(child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600))),
            Icon(Icons.chevron_right, color: PX.muted),
          ]),
        );
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async => ref.refresh(profileProvider.future),
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('Profile', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(gradient: PX.gradMain, borderRadius: BorderRadius.circular(26)),
            child: Row(children: [
              Container(padding: const EdgeInsets.all(3), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Avatar(profile?['profilePhotoUrl']?.toString(), size: 72)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${auth.user?['name'] ?? ''}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white), overflow: TextOverflow.ellipsis),
                  Text('${auth.user?['email'] ?? ''}', style: const TextStyle(color: Colors.white70, fontSize: 12), overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  StatusBadge(role),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 22),
          tile(Icons.edit_rounded, 'Edit profile & password', () => context.push('/edit-profile')),
          tile(Icons.brightness_6_rounded, 'Appearance (light / dark)', () => _pickTheme(context)),
          if (role == 'GAMER') ...[
            if (onBookings != null) tile(Icons.event_note_rounded, 'My bookings', onBookings!),
            tile(Icons.receipt_long_rounded, 'Payment history', () => context.push('/gamer/payments')),
            tile(Icons.emoji_events_rounded, 'Tournaments', () => context.push('/gamer/tournaments')),
            tile(Icons.hourglass_top_rounded, 'My waitlist', () => context.push('/gamer/waitlist')),
            tile(Icons.star_rounded, 'Ratings & reviews', () => context.push('/gamer/reviews')),
          ],
          const SizedBox(height: 10),
          PxButton('Log out', outlined: true, icon: Icons.logout_rounded, onPressed: () async {
            if (await confirmDialog(context, 'Log out', 'Sign out of Playnex?', yes: 'Log out')) {
              await ref.read(authProvider.notifier).logout();
            }
          }),
        ]),
      ),
    );
  }
}
