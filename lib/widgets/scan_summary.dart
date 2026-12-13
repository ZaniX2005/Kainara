import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../models/scan_record.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';

Future<void> showScanSummary(
  BuildContext context,
  ScanRecord record, {
  bool justSaved = false,
  bool? profileSaved,
}) async {
  final isSkin = record.kind == ScanKind.skintone;
  final selected = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.page,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isSkin ? 'Perkiraan warna kulit' : 'Hasil scan motif',
              style: AppText.sans(13, color: AppColors.maroon),
            ),
            Row(
              children: [
                if (record.skinColor != null) ...[
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(record.skinColor!),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    record.name,
                    style: AppText.serif(26, color: AppColors.dark),
                  ),
                ),
              ],
            ),
            if (record.skinLabel.isNotEmpty)
              Text('Pilihan kamu: ${record.skinLabel}'),
            if (record.detail.isNotEmpty) Text(record.detail),
            if (record.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(record.note),
              ),
            if (record.colors.isNotEmpty) ...[
              Text(
                isSkin ? 'Rekomendasi warna Tapis' : 'Warna dominan',
                style: AppText.sans(
                  13,
                  color: AppColors.dark,
                  weight: FontWeight.w600,
                ),
              ),
              Wrap(
                spacing: 8,
                children: [for (final c in record.colors) Chip(label: Text(c))],
              ),
            ],
            if (isSkin)
              const Text('Pencahayaan dan kamera dapat memengaruhi hasil.'),
            if (justSaved)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Tersimpan di Riwayat'),
              ),
            if (profileSaved == true)
              const Text('Warna kulit tersimpan di profil.'),
            if (profileSaved == false)
              const Text(
                'Riwayat tersimpan, tetapi warna di profil belum terverifikasi. Periksa warna kulit di Profil.',
              ),
            if (isSkin)
              TextButton(
                onPressed: () => Navigator.pop(sheet, '/profil'),
                child: const Text('Koreksi di Profil'),
              ),
            if (!isSkin && record.motifId != null)
              FilledButton(
                onPressed: () => Navigator.pop(sheet, record.motifId),
                child: const Text('Lihat detail motif'),
              ),
            if (isSkin && record.recommendations.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Rekomendasi motif',
                style: AppText.sans(
                  14,
                  color: AppColors.dark,
                  weight: FontWeight.w600,
                ),
              ),
              for (final item in record.recommendations.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.value),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(sheet, item.key),
                ),
            ],
            TextButton(
              onPressed: () => Navigator.pop(sheet),
              child: const Text('Tutup'),
            ),
          ],
        ),
      ),
    ),
  );
  if (selected != null && context.mounted) {
    context.push(
      selected == '/profil'
          ? '/profil'
          : '/motif/${Uri.encodeComponent(selected)}',
    );
  }
}
