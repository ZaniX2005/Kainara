import '../data/notification_store.dart';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../data/l10n.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../models/scan_record.dart';
import '../services/scan_api.dart';
import '../widgets/scan_summary.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/asset_img.dart';

class RiwayatPage extends StatefulWidget {
  const RiwayatPage({super.key, this.load});
  final Future<List<ScanRecord>> Function()? load;

  @override
  State<RiwayatPage> createState() => _RiwayatPageState();
}

class _RiwayatPageState extends State<RiwayatPage> {
  @override
  void initState() {
    super.initState();
    if (widget.load == null) {
      Future.microtask(NotificationStore.instance.refresh);
    }
  }

  int _tab = 0; // 0 = Motif, 1 = Skintone
  bool _searching = false;
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap, {bool dot = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFDDDDDD)),
            ),
            child: Icon(icon, size: 20, color: AppColors.dark),
          ),
          if (dot)
            Positioned(
              top: 8,
              right: 10,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFFC0392B),
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _toggle() {
    Widget seg(int i, String label) {
      final active = _tab == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = i),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AppColors.maroon : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: AppText.serif(
                14,
                color: active ? Colors.white : AppColors.dark,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE8E8E8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD8D8D8)),
      ),
      child: Row(children: [seg(0, tr('Motif')), seg(1, tr('Skintone'))]),
    );
  }

  late Future<List<ScanRecord>> _future = _load();
  Future<List<ScanRecord>> _load() async {
    if (widget.load != null) return widget.load!();
    final client = Supabase.instance.client;
    final owner = client.auth.currentUser?.id;
    if (owner == null) throw const ScanFailure('Masuk kembali.');
    final results = await ScanHistory(client).load(owner);
    if (client.auth.currentUser?.id != owner) return [];
    return results;
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    try {
      await _future;
    } catch (_) {
      /* FutureBuilder displays the retry action. */
    }
  }

  Widget _card(ScanRecord r) {
    final date = r.createdAt;
    final stamp = date == null
        ? ''
        : '${MaterialLocalizations.of(context).formatShortDate(date)}  ${TimeOfDay.fromDateTime(date).format(context)}';
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: r.skinColor != null
              ? ColoredBox(
                  key: const Key('history-skin-color'),
                  color: Color(r.skinColor!),
                  child: const SizedBox.square(dimension: 48),
                )
              : r.image.isEmpty
              ? Container(
                  width: 48,
                  height: 48,
                  color: const Color(0xfffbf0e6),
                  child: Icon(
                    r.kind == ScanKind.motif
                        ? Icons.grid_view
                        : Icons.palette_outlined,
                    color: AppColors.maroon,
                  ),
                )
              : AssetImg(r.image, width: 48, height: 48),
        ),
        title: Text(r.name, style: AppText.serif(18, color: AppColors.maroon)),
        subtitle: Text([if (r.detail.isNotEmpty) r.detail, stamp].join('\n')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showScanSummary(context, r),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Container(height: mq.padding.top, color: const Color(0xFFF2F2F2)),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 18, 12),
            child: Row(
              children: [
                Expanded(
                  child: _searching
                      ? TextField(
                          controller: _q,
                          autofocus: true,
                          onChanged: (_) => setState(() {}),
                          style: AppText.sans(13, color: AppColors.dark),
                          decoration: InputDecoration(
                            hintText: tr('Cari riwayat...'),
                            hintStyle: AppText.sans(12, color: Colors.black45),
                            isDense: true,
                            border: InputBorder.none,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('Riwayat Scan'),
                              style: AppText.serif(24, color: AppColors.maroon),
                            ),
                            Text(
                              _tab == 0
                                  ? tr('Arsip Identifikasi tapis')
                                  : tr('Arsip Analisis Warna Kulit & Wastra'),
                              style: AppText.sans(11, color: Colors.black54),
                            ),
                          ],
                        ),
                ),
                _iconBtn(_searching ? Icons.close : Icons.search, () {
                  setState(() {
                    _searching = !_searching;
                    if (!_searching) _q.clear();
                  });
                }),
                const SizedBox(width: 10),
                ListenableBuilder(
                  listenable: NotificationStore.instance,
                  builder: (_, _) => _iconBtn(
                    Icons.notifications_none,
                    () => context.push('/notifikasi'),
                    dot: NotificationStore.instance.unread,
                  ),
                ),
              ],
            ),
          ),
          _toggle(),
          const SizedBox(height: 14),
          Expanded(
            child: FutureBuilder<List<ScanRecord>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: _refresh,
                      child: const Text('Gagal memuat riwayat. Coba lagi'),
                    ),
                  );
                }
                final rows = snapshot.requireData
                    .where(
                      (r) =>
                          r.kind == ScanKind.values[_tab] && r.matches(_q.text),
                    )
                    .toList();
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(bottom: 120 + mq.padding.bottom),
                    itemCount: rows.isEmpty ? 1 : rows.length,
                    itemBuilder: (_, i) => rows.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(32),
                            child: Center(
                              child: Text(
                                _q.text.trim().isEmpty
                                    ? 'Belum ada hasil scan.'
                                    : 'Hasil tidak ditemukan.',
                              ),
                            ),
                          )
                        : _card(rows[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
