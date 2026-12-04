import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../auth/auth_controller.dart';
import 'profile_page.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditState();
}

class _EditState extends ConsumerState<EditProfileScreen> {
  late final _name = TextEditingController(text: '${ref.read(authProvider).user?['name'] ?? ''}');
  final _current = TextEditingController();
  final _new = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _current.dispose();
    _new.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    setState(() => _busy = true);
    final ok = await guard(context, () => Api.i.patch('/profile', body: {'name': _name.text.trim()}), ok: 'Profile updated');
    if (ok) {
      await ref.read(authProvider.notifier).refreshUser();
      ref.invalidate(profileProvider);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 85);
    if (x == null || !mounted) return;
    final lower = x.name.toLowerCase();
    final mime = lower.endsWith('.png') ? 'image/png' : lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg';
    setState(() => _busy = true);
    final ok = await guard(context, () async {
      final form = FormData.fromMap({
        'photo': await MultipartFile.fromFile(x.path, filename: x.name, contentType: DioMediaType.parse(mime)),
      });
      await Api.i.postForm('/profile/photo', form);
    }, ok: 'Photo updated');
    if (ok) ref.invalidate(profileProvider);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _password() async {
    if (_new.text.length < 12) {
      toast(context, 'New password must be at least 12 characters.', error: true);
      return;
    }
    setState(() => _busy = true);
    final ok = await guard(context, () => Api.i.patch('/profile/password', body: {'currentPassword': _current.text, 'newPassword': _new.text}), ok: 'Password changed');
    if (ok) {
      _current.clear();
      _new.clear();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final photo = ref.watch(profileProvider).valueOrNull?['profilePhotoUrl']?.toString();
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Center(child: Avatar(photo, size: 100)),
        const SizedBox(height: 10),
        TextButton.icon(onPressed: _busy ? null : _photo, icon: const Icon(Icons.photo_camera_rounded), label: const Text('Change photo')),
        const SizedBox(height: 10),
        PxField(_name, 'Full name'),
        PxButton('Save name', loading: _busy, onPressed: _saveName),
        const SectionTitle('Change password'),
        PxField(_current, 'Current password', obscure: true),
        PxField(_new, 'New password (12+ characters)', obscure: true),
        PxButton('Change password', outlined: true, loading: _busy, onPressed: _password),
      ]),
    );
  }
}
