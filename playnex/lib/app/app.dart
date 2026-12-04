import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'router.dart';
import 'theme.dart';
import 'theme_controller.dart';

class PlaynexApp extends ConsumerStatefulWidget {
  const PlaynexApp({super.key});
  @override
  ConsumerState<PlaynexApp> createState() => _PlaynexAppState();
}

class _PlaynexAppState extends ConsumerState<PlaynexApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => setState(() {}); // follow the phone when mode = System

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    final platformDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    final dark = mode == ThemeMode.dark || (mode == ThemeMode.system && platformDark);
    PX.dark = dark; // tokens read this while building

    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: PX.surface,
      systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    ));

    return MaterialApp.router(
      // New key on theme change rebuilds every screen with the new colors.
      key: ValueKey(dark),
      title: 'Playnex',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(dark ? Brightness.dark : Brightness.light),
      themeMode: ThemeMode.light, // the single theme above already carries the brightness
      routerConfig: ref.watch(routerProvider),
    );
  }
}
