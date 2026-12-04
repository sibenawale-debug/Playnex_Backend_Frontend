import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';

/// Device list. Staff can change status; owners can also add, edit and disable.
class DevicesScreen extends ConsumerWidget {
  final bool owner;
  final bool embedded; // inside a shell tab (no app bar back button)
  const DevicesScreen({super.key, this.owner = false, this.embedded = false});

  Future<void> _form(BuildContext context, WidgetRef ref, [dynamic seat]) async {
    final code = TextEditingController(text: sv(seat?['code']));
    final rate = TextEditingController(text: seat == null ? '' : numOf(seat['ratePerHour']).toString());
    final desc = TextEditingController(text: sv(seat?['description']));
    String type = seat == null ? 'PC' : sv(seat['type']);
    String status = seat == null ? 'ACTIVE' : sv(seat['status']);
    final result = await showDialog<Map>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          backgroundColor: PX.surface,
          title: Text(seat == null ? 'Add device' : 'Edit ${seat['code']}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PxField(code, 'Code (e.g. PC-01)'),
              DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: 'PC', child: Text('Gaming PC')),
                    DropdownMenuItem(value: 'PS5', child: Text('PlayStation 5')),
                    DropdownMenuItem(value: 'VR', child: Text('VR')),
                  ],
                  onChanged: (v) => set(() => type = v ?? type)),
              const SizedBox(height: 14),
              PxField(rate, 'Rate per hour (NPR)', keyboard: const TextInputType.numberWithOptions(decimal: true)),
              PxField(desc, 'Description', maxLines: 2),
              DropdownButtonFormField<String>(
                  value: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                    DropdownMenuItem(value: 'MAINTENANCE', child: Text('Maintenance')),
                    DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
                  ],
                  onChanged: (v) => set(() => status = v ?? status)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, {
                      'code': code.text.trim(),
                      'type': type,
                      'ratePerHour': double.tryParse(rate.text) ?? 0,
                      'description': desc.text.trim(),
                      'status': status,
                    }),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (result == null || !context.mounted) return;
    final ok = await guard(
        context,
        () => seat == null ? Api.i.post('/seats', body: result) : Api.i.patch('/seats/${seat['id']}', body: result),
        ok: seat == null ? 'Device added' : 'Device updated');
    if (ok) ref.invalidate(seatsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(seatsProvider);
    final body = asyncView<List>(data, (list) {
      if (list.isEmpty) return const EmptyState(Icons.devices_other_rounded, 'No devices', message: 'Add your first PC or PlayStation station.');
      return RefreshIndicator(
        onRefresh: () async => ref.refresh(seatsProvider.future),
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final s = list[i];
            return PxCard(
              child: Row(children: [
                Icon(seatIcon(sv(s['type'])), color: PX.secondary, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sv(s['code']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    Text('${seatTypeName(sv(s['type']))} • ${npr(s['ratePerHour'])}/h', style: TextStyle(color: PX.muted, fontSize: 12)),
                    if (sv(s['description']).isNotEmpty) Text(sv(s['description']), style: TextStyle(color: PX.muted, fontSize: 12)),
                  ]),
                ),
                StatusBadge(sv(s['status'])),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'edit') {
                      _form(context, ref, s);
                    } else if (v == 'delete') {
                      if (await confirmDialog(context, 'Disable ${s['code']}?', 'The device will be taken out of service.', yes: 'Disable')) {
                        if (context.mounted && await guard(context, () => Api.i.delete('/seats/${s['id']}'), ok: 'Device disabled')) ref.invalidate(seatsProvider);
                      }
                    } else {
                      if (await guard(context, () => Api.i.patch('/seats/${s['id']}/status', body: {'status': v}), ok: 'Status updated')) ref.invalidate(seatsProvider);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'ACTIVE', child: Text('Set active')),
                    const PopupMenuItem(value: 'MAINTENANCE', child: Text('Set maintenance')),
                    const PopupMenuItem(value: 'INACTIVE', child: Text('Set inactive')),
                    if (owner) const PopupMenuItem(value: 'edit', child: Text('Edit / pricing')),
                    if (owner) const PopupMenuItem(value: 'delete', child: Text('Disable device')),
                  ],
                ),
              ]),
            );
          },
        ),
      );
    }, onRetry: () => ref.invalidate(seatsProvider));
    return Scaffold(
      appBar: AppBar(title: const Text('Devices'), automaticallyImplyLeading: !embedded),
      floatingActionButton: owner ? FloatingActionButton.extended(onPressed: () => _form(context, ref), icon: const Icon(Icons.add), label: const Text('Add')) : null,
      body: body,
    );
  }
}
