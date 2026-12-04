import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme.dart';
import '../../app/theme_controller.dart';
import '../../core/api.dart';
import '../../core/widgets.dart';
import 'auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true, _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      ref.read(shellTabProvider.notifier).state = 0;
      await ref.read(authProvider.notifier).login(_email.text, _pass.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: () => context.go('/welcome'))),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const Text('Welcome back', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('Sign in to book and manage your gaming sessions.', style: TextStyle(color: PX.muted)),
            const SizedBox(height: 20),
            const SizedBox(height: 8),
            Form(
              key: _form,
              child: Column(children: [
                PxField(_email, 'Email',
                    keyboard: TextInputType.emailAddress,
                    validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null),
                PxField(_pass, 'Password',
                    obscure: _hide,
                    validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                    suffix: IconButton(
                        icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _hide = !_hide))),
              ]),
            ),
            if (_error != null)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!, style: const TextStyle(color: PX.error))),
            PxButton('Sign in', loading: _busy, onPressed: _submit),
            TextButton(onPressed: () => context.push('/forgot'), child: const Text('Forgot password?')),
            TextButton(onPressed: () => context.go('/register'), child: const Text('New here? Create an account')),
          ]),
        ),
      );
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterState();
}

class _RegisterState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _hide = true, _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      ref.read(shellTabProvider.notifier).state = 0;
      await ref.read(authProvider.notifier).register(_name.text, _email.text, _pass.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: () => context.go('/welcome'))),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const Text('Create account', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('Join Playnex as a gamer.', style: TextStyle(color: PX.muted)),
            const SizedBox(height: 28),
            Form(
              key: _form,
              child: Column(children: [
                PxField(_name, 'Full name',
                    validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your name (2+ characters)' : null),
                PxField(_email, 'Email',
                    keyboard: TextInputType.emailAddress,
                    validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null),
                PxField(_pass, 'Password (12+ characters)',
                    obscure: _hide,
                    validator: (v) => (v == null || v.length < 12) ? 'Use at least 12 characters' : null,
                    suffix: IconButton(
                        icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _hide = !_hide))),
              ]),
            ),
            if (_error != null)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!, style: const TextStyle(color: PX.error))),
            PxButton('Create account', loading: _busy, onPressed: _submit),
            TextButton(onPressed: () => context.go('/login'), child: const Text('Already registered? Sign in')),
          ]),
        ),
      );
}

class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotState();
}

class _ForgotState extends State<ForgotScreen> {
  final _email = TextEditingController();
  bool _busy = false, _sent = false;
  String? _error;

  Future<void> _submit() async {
    if (!_email.text.contains('@')) {
      setState(() => _error = 'Enter a valid email');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.i.post('/auth/forgot-password', body: {'email': _email.text.trim().toLowerCase()});
      if (mounted) setState(() => _sent = true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Forgot password')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          if (!_sent) ...[
            Text('Enter your email and we will send reset instructions if an account exists.',
                style: TextStyle(color: PX.muted)),
            const SizedBox(height: 20),
            PxField(_email, 'Email', keyboard: TextInputType.emailAddress),
            if (_error != null)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: PX.error))),
            PxButton('Send reset link', loading: _busy, onPressed: _submit),
          ] else ...[
            const EmptyState(Icons.mark_email_read_rounded, 'Check your inbox',
                message: 'If an account exists for that email, a reset link has been sent.'),
            PxButton('I have a reset token', onPressed: () => context.push('/reset')),
          ],
        ]),
      );
}

class ResetScreen extends StatefulWidget {
  final String initialToken;
  const ResetScreen({super.key, this.initialToken = ''});
  @override
  State<ResetScreen> createState() => _ResetState();
}

class _ResetState extends State<ResetScreen> {
  late final _token = TextEditingController(text: widget.initialToken);
  final _pass = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    final tok = RegExp(r'[a-f0-9]{64}').firstMatch(_token.text.trim())?.group(0);
    if (tok == null || _pass.text.length < 12) {
      setState(() => _error = 'Paste the reset link or 64-character token from your email, and a new password of 12+ characters');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.i.post('/auth/reset-password',
          body: {'token': tok, 'newPassword': _pass.text});
      if (!mounted) return;
      toast(context, 'Password updated. Please sign in.');
      context.go('/login');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _token.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reset password')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          PxField(_token, 'Reset link or token from email', maxLines: 2),
          PxField(_pass, 'New password (12+ characters)', obscure: true),
          if (_error != null)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: PX.error))),
          PxButton('Update password', loading: _busy, onPressed: _submit),
        ]),
      );
}
