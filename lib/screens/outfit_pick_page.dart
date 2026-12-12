import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/outfit_card.dart';
import '../data/outfit_store.dart';
import '../models/motif.dart';
import '../widgets/heart_button.dart';

class OutfitPickPage extends StatefulWidget {
  const OutfitPickPage({super.key, this.id, this.store});
  final String? id;
  final OutfitStore? store;

  @override
  State<OutfitPickPage> createState() => _OutfitPickPageState();
}

class _OutfitPickPageState extends State<OutfitPickPage> {
  OutfitStore get store => widget.store ?? OutfitStore.instance;

  @override
  void initState() {
    super.initState();
    final source = store;
    Future.microtask(() => source.load(refresh: true));
  }

  Widget _shareOption({
    required IconData icon,
    required String label,
    required Color color,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 68,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 27),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: AppText.sans(
                10,
                color: const Color(0xFF272727),
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showShareSheet(Outfit outfit) {
    final text = [
      outfit.name,
      outfit.description,
      outfit.image,
      'KAINARA',
    ].where((v) => v.isNotEmpty).join('\n');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.page,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD4D4D4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Spacer(),
                  Text(
                    'Share ke',
                    style: AppText.serif(
                      20,
                      color: Colors.black,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close, color: Colors.black54),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _shareOption(
                      icon: Icons.chat,
                      label: 'WhatsApp',
                      color: const Color(0xFF25D366),
                      iconColor: Colors.white,
                      onTap: () =>
                          SharePlus.instance.share(ShareParams(text: text)),
                    ),
                    _shareOption(
                      icon: Icons.camera_alt,
                      label: 'Story\nInstagram',
                      color: const Color(0xFFD62976),
                      iconColor: Colors.white,
                      onTap: () =>
                          SharePlus.instance.share(ShareParams(text: text)),
                    ),
                    _shareOption(
                      icon: Icons.camera_alt_outlined,
                      label: 'Feed\nInstagram',
                      color: const Color(0xFF833AB4),
                      iconColor: Colors.white,
                      onTap: () =>
                          SharePlus.instance.share(ShareParams(text: text)),
                    ),
                    _shareOption(
                      icon: Icons.send,
                      label: 'Telegram',
                      color: const Color(0xFF37AEE2),
                      iconColor: Colors.white,
                      onTap: () =>
                          SharePlus.instance.share(ShareParams(text: text)),
                    ),
                    _shareOption(
                      icon: Icons.facebook,
                      label: 'Facebook',
                      color: const Color(0xFF1877F2),
                      iconColor: Colors.white,
                      onTap: () =>
                          SharePlus.instance.share(ShareParams(text: text)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _shareOption(
                    icon: Icons.link,
                    label: 'Salin teks',
                    color: Colors.white,
                    iconColor: const Color(0xFF444444),
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: text));
                      if (!mounted || !sheetContext.mounted) return;
                      Navigator.pop(sheetContext);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Teks berhasil disalin')),
                      );
                    },
                  ),
                  _shareOption(
                    icon: Icons.download,
                    label: 'Simpan Foto',
                    color: Colors.white,
                    iconColor: const Color(0xFF444444),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Fitur simpan foto belum tersedia'),
                        ),
                      );
                    },
                  ),
                  _shareOption(
                    icon: Icons.more_horiz,
                    label: 'Lainnya',
                    color: Colors.white,
                    iconColor: const Color(0xFF444444),
                    onTap: () =>
                        SharePlus.instance.share(ShareParams(text: text)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.page,
      appBar: AppBar(
        backgroundColor: AppColors.maroon,
        foregroundColor: Colors.white,
        title: Text('Rekomendasi Outfit', style: AppText.serif(20)),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            if (store.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            final o = store.items.where((o) => o.id == widget.id).firstOrNull;
            if (store.failed || o == null) {
              return Center(
                child: TextButton(
                  onPressed: () => store.load(refresh: true),
                  child: Text(
                    store.failed
                        ? 'Gagal memuat outfit. Coba lagi'
                        : 'Outfit tidak tersedia. Muat ulang',
                  ),
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: () => store.load(refresh: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (o.image.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: OutfitImage(o),
                            ),
                          ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                o.name,
                                style: AppText.serif(
                                  24,
                                  color: AppColors.maroon,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            HeartButton(favKey: o.favoriteKey, size: 38),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (o.category.isNotEmpty)
                              Chip(label: Text(o.category)),
                            if (o.color.isNotEmpty) Chip(label: Text(o.color)),
                          ],
                        ),
                        if (o.description.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Text(
                              o.description,
                              style: AppText.sans(15, color: AppColors.dark),
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => _showShareSheet(o),
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('Share'),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          'Rekomendasi outfit lain',
                          style: AppText.serif(18, color: AppColors.dark),
                        ),
                      ],
                    ),
                  ),
                  OutfitStrip(excludeId: o.id, store: store),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
