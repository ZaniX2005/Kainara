import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/asset_img.dart';
import '../models/outfit_details.dart';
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
      'Atasan: ${outfit.details.top.name}',
      'Bawahan: ${outfit.details.bottom.name}',
      outfit.details.accessories.map((p) => p.name).join(', '),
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

  static const _paper = Color(0xFFF9FAF0);
  static const _ink = Color(0xFF272727);
  static const _muted = Color(0xFF716861);
  static const _illustrations = ['koko', 'tunik', 'blazer', 'vest'];

  BoxDecoration get _card => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: const Color(0xFFECE9EA)),
  );

  Widget _photo(String path, {double radius = 12}) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: path.isEmpty
        ? const ColoredBox(
            color: Color(0xFFF8EEE1),
            child: Center(
              child: Icon(Icons.checkroom, color: AppColors.maroon),
            ),
          )
        : AssetImg(
            path,
            alignment: path.endsWith('/look-vest.jpg')
                ? const Alignment(-.77, 0)
                : Alignment.center,
          ),
  );

  void _inspect(OutfitPiece part) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _paper,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (part.image.isNotEmpty)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(sheet).height * .5,
                  ),
                  child: AssetImg(part.image, fit: BoxFit.contain),
                ),
              const SizedBox(height: 14),
              Text(
                part.name,
                style: AppText.serif(24, color: AppColors.maroon),
              ),
              if (part.note.isNotEmpty)
                Text(part.note, style: AppText.sans(14, color: _ink)),
              if (part.illustration)
                Text('Foto ilustrasi', style: AppText.sans(12, color: _muted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _piece(OutfitPiece part, String label, String key, double scale) {
    final side = 148 * scale;
    return Container(
      decoration: _card,
      padding: EdgeInsets.symmetric(
        horizontal: 16 * scale,
        vertical: 17 * scale,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: side,
            height: 147 * scale,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onTap: () => _inspect(part),
                  child: _photo(part.image),
                ),
                Positioned(
                  right: 6,
                  top: 5,
                  child: HeartButton(favKey: key, size: 29),
                ),
              ],
            ),
          ),
          SizedBox(width: 22 * scale),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _inspect(part),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: AppText.sans(
                      12,
                      color: const Color(0xFFC78300),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 19),
                  Text(
                    part.name,
                    style: AppText.sans(
                      12,
                      color: _ink,
                      weight: FontWeight.w700,
                      height: 1.45,
                    ),
                  ),
                  if (part.note.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      part.note,
                      style: AppText.sans(
                        12,
                        color: _muted,
                        weight: FontWeight.w500,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mix(List<OutfitPiece> parts, double scale) => Container(
    decoration: _card,
    padding: EdgeInsets.fromLTRB(15 * scale, 16, 12 * scale, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Mix & match',
              style: AppText.sans(16, color: _ink, weight: FontWeight.w600),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3F3),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEBC1C1)),
              ),
              child: Text(
                'Koleksi Aksesori',
                style: AppText.sans(
                  12,
                  color: AppColors.maroon,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        Text(
          'Rekomendasi match outfit pelengkap gaya',
          style: AppText.sans(12, color: _muted, weight: FontWeight.w500),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final columns =
                c.maxWidth < 270 ||
                    MediaQuery.textScalerOf(context).scale(12) > 15
                ? 3
                : 4;
            final w = (c.maxWidth - 10 * (columns - 1)) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final part in parts)
                  SizedBox(
                    width: w,
                    child: GestureDetector(
                      onTap: () => _inspect(part),
                      child: Column(
                        children: [
                          Container(
                            width: w,
                            height: w,
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F4F4),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: const Color(0xFFE7E4E2),
                              ),
                            ),
                            child: _photo(part.image, radius: 8),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            part.name,
                            textAlign: TextAlign.center,
                            style: AppText.sans(
                              12,
                              color: _ink,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );

  Widget _other(Outfit outfit, int index) {
    final part = outfit.details.top;
    final image = outfit.image.isNotEmpty
        ? outfit.image
        : !part.illustration
        ? part.image
        : 'assets/images/outfit/look-${_illustrations[index % _illustrations.length]}.jpg';
    final subtitle = outfit.description.isNotEmpty
        ? outfit.description
        : outfit.details.bottom.name;
    return GestureDetector(
      onTap: () => context.push(outfit.location),
      child: Container(
        decoration: _card,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(aspectRatio: .8, child: _photo(image)),
            const SizedBox(height: 8),
            Text(
              outfit.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.sans(12, color: _ink, weight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.sans(12, color: _muted, weight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(Outfit outfit, double scale) {
    final d = outfit.details;
    final others = store.items.where((o) => o.id != outfit.id).toList();
    final extraSummary =
        d.summary.isNotEmpty &&
        d.summary != d.bottom.note &&
        d.summary != d.top.note;
    return RefreshIndicator(
      onRefresh: () => store.load(refresh: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(15 * scale, 8, 17 * scale, 36),
        children: [
          _piece(d.top, 'Rekomendasi Atasan', outfit.favoriteKey, scale),
          const SizedBox(height: 14),
          _piece(
            d.bottom,
            'Rekomendasi Bawahan',
            outfit.bottomFavoriteKey,
            scale,
          ),
          if (extraSummary)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
              child: Text(d.summary, style: AppText.sans(13, color: _muted)),
            ),
          const SizedBox(height: 29),
          _mix(d.accessories, scale),
          const SizedBox(height: 26),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Rekomendasi outfit lain',
                  style: AppText.sans(
                    16,
                    color: _ink,
                    weight: FontWeight.w700,
                    letterSpacing: -.5,
                  ),
                ),
              ),
              InkWell(
                onTap: () => context.push('/outfit'),
                child: Row(
                  children: [
                    Text(
                      'Semua',
                      style: AppText.sans(
                        12,
                        color: AppColors.maroon,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: AppColors.maroon,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Text(
            'Inspirasi padu padan motif Tapis kontemporer',
            style: AppText.sans(12, color: _muted, weight: FontWeight.w500),
          ),
          const SizedBox(height: 16),
          if (others.isEmpty)
            Text(
              'Belum ada outfit lain.',
              style: AppText.sans(13, color: _muted),
            ),
          for (int i = 0; i < others.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _other(others[i], i)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: i + 1 < others.length
                        ? _other(others[i + 1], i + 1)
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          if (d.top.illustration ||
              d.bottom.illustration ||
              d.accessories.any((a) => a.illustration) ||
              others.any((o) => o.details.top.illustration && o.image.isEmpty))
            Text(
              'Foto ilustrasi digunakan jika foto produk belum tersedia.',
              style: AppText.sans(11, color: _muted),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final outfit = store.items.where((o) => o.id == widget.id).firstOrNull;
      return Scaffold(
        backgroundColor: _paper,
        appBar: AppBar(
          backgroundColor: _paper,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: 65,
          leadingWidth: 60,
          titleSpacing: 8,
          centerTitle: false,
          leading: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Center(
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.maroon,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.square(38),
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Kembali',
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/'),
              ),
            ),
          ),
          title: Text(
            'Outfit Utama',
            style: AppText.serif(
              24,
              color: AppColors.maroon,
              weight: FontWeight.w700,
            ),
          ),
          actions: [
            if (outfit != null)
              IconButton(
                tooltip: 'Share',
                onPressed: () => _showShareSheet(outfit),
                icon: const Icon(
                  Icons.share_outlined,
                  color: AppColors.maroon,
                  size: 20,
                ),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: LayoutBuilder(
                builder: (context, c) {
                  if (store.loading && outfit == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (outfit == null) {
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
                  return _content(outfit, c.maxWidth / 390);
                },
              ),
            ),
          ),
        ),
      );
    },
  );
}
