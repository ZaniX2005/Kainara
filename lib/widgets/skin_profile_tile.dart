import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../models/scan_record.dart';
import '../services/scan_api.dart';
import '../services/supabase_config.dart';
import '../theme/app_colors.dart';
import 'skin_choice_dialog.dart';

class SkinProfileTile extends StatefulWidget {
  const SkinProfileTile({super.key, this.record});
  final ScanRecord? record;
  @override
  State<SkinProfileTile> createState() => _SkinProfileTileState();
}

class _SkinProfileTileState extends State<SkinProfileTile> {
  List<SkinChoice> options = [];
  SkinChoice? current;
  String? owner;
  bool busy = true;
  String? error;
  @override
  void initState() {
    super.initState();
    if (isSupabaseConfigured) _load();
  }

  Future<void> _load() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser?.id;
    if (user == null) return;
    owner = user;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final palette = await ScanHistory(client).palette();
      if (palette.isEmpty) throw const ScanFailure('Palet tidak tersedia.');
      final saved = await SkinProfile(client).read(user);
      if (!mounted || client.auth.currentUser?.id != user) return;
      options = palette;
      current = palette.where((e) => e.id == saved).firstOrNull;
    } catch (_) {
      error = 'Gagal membaca profil. Ketuk untuk mencoba lagi.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _edit() async {
    final user = owner;
    if (user == null || options.isEmpty) {
      await _load();
      return;
    }
    final chosen = await showDialog<SkinChoice>(
      context: context,
      builder: (_) => SkinChoiceDialog(
        forProfile: true,
        estimate: widget.record?.name ?? '',
        options: options,
        initialId: widget.record?.skinId ?? current?.id,
      ),
    );
    if (!mounted || chosen == null) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await SkinProfile(Supabase.instance.client).save(user, chosen.id);
      current = chosen;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Warna kulit tersimpan di profil.')),
        );
      }
    } catch (_) {
      error = 'Penyimpanan belum terverifikasi. Ketuk untuk mencoba lagi.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!isSupabaseConfigured ||
        owner == null ||
        Supabase.instance.client.auth.currentUser?.id != owner) {
      return const SizedBox.shrink();
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: busy ? null : _edit,
      leading: current == null
          ? const Icon(Icons.palette_outlined, color: AppColors.maroon)
          : CircleAvatar(radius: 16, backgroundColor: Color(current!.color)),
      title: Text(
        widget.record == null ? 'Warna kulit' : 'Simpan warna di profil',
      ),
      subtitle: Text(
        busy
            ? 'Memeriksa profil...'
            : error ??
                  (current == null
                      ? 'Belum dipilih'
                      : 'Di profil: ${current!.name}'),
      ),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}
