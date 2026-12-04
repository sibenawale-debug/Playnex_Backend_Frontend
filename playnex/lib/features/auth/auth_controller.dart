import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/api.dart';

class AuthState {
  final bool ready;
  final Map? user;
  const AuthState({this.ready = false, this.user});
  String get role => (user?['role'] ?? '').toString();
}

class AuthController extends StateNotifier<AuthState> {
  AuthController() : super(const AuthState()) {
    Api.i.onUnauthorized = logout;
    _init();
  }

  Future<void> _init() async {
    final t = await Api.i.token();
    if (t == null) {
      state = const AuthState(ready: true);
      return;
    }
    try {
      final d = await Api.i.get('/auth/me');
      state = AuthState(ready: true, user: Map.from(d['user']));
    } on ApiException catch (e) {
      // Only drop the session when the token is really rejected.
      if (e.status == 401) await Api.i.clearToken();
      state = const AuthState(ready: true);
    }
  }

  Future<void> login(String email, String password) async {
    final d = await Api.i.post('/auth/login',
        body: {'email': email.trim().toLowerCase(), 'password': password});
    await Api.i.saveToken(d['token'] as String);
    state = AuthState(ready: true, user: Map.from(d['user']));
  }

  Future<void> register(String name, String email, String password) async {
    await Api.i.post('/auth/register',
        body: {'name': name.trim(), 'email': email.trim().toLowerCase(), 'password': password});
    await login(email, password);
  }

  Future<void> refreshUser() async {
    try {
      final d = await Api.i.get('/auth/me');
      state = AuthState(ready: true, user: Map.from(d['user']));
    } catch (_) {}
  }

  Future<void> logout() async {
    await Api.i.clearToken();
    state = const AuthState(ready: true);
  }
}

final authProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) => AuthController());
