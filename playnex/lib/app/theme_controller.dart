import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// User's appearance choice (System / Light / Dark), remembered between launches.
class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController() : super(ThemeMode.system) {
    _load();
  }
  final _store = const FlutterSecureStorage();

  Future<void> _load() async {
    try {
      final v = await _store.read(key: 'theme_mode');
      state = v == 'light' ? ThemeMode.light : v == 'dark' ? ThemeMode.dark : ThemeMode.system;
    } catch (_) {}
  }

  Future<void> set(ThemeMode m) async {
    state = m;
    try {
      await _store.write(key: 'theme_mode', value: m.name);
    } catch (_) {}
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeController, ThemeMode>((ref) => ThemeModeController());

/// Selected bottom-navigation tab. Kept in a provider so a theme switch
/// (which rebuilds the app) does not send the user back to the first tab.
final shellTabProvider = StateProvider<int>((ref) => 0);
