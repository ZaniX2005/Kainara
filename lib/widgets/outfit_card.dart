import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../data/outfit_store.dart';
import '../models/motif.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'asset_img.dart';
import 'heart_button.dart';

class OutfitCard extends StatelessWidget {
  final Outfit outfit;
  final bool showText;

  /// Bila diisi, tinggi foto dibuat tetap (dipakai pada grid masonry).
  final double? imageHeight;

  const OutfitCard({
    super.key,
    required this.outfit,
    this.showText = true,
    this.imageHeight,
  });

  Widget _image({double? radius}) {
    return ClipRRect(
      borderRadius: BorderRadius.vertical(top: Radius.circular(radius ?? 0)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          OutfitImage(outfit),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0x55000000),
                ],
                stops: [0, 0.7, 1],
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: HeartButton(favKey: outfit.favoriteKey, size: 30),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!showText) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            OutfitImage(outfit),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0xBB000000),
                  ],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: HeartButton(favKey: outfit.favoriteKey, size: 26),
            ),
          ],
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      elevation: 3,
      shadowColor: const Color(0x26000000),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: imageHeight == null ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (imageHeight != null)
            SizedBox(
              height: imageHeight,
              width: double.infinity,
              child: _image(),
            )
          else
            Expanded(child: _image()),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  outfit.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.sans(
                    16,
                    color: AppColors.maroon,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  outfit.category,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.sans(11, color: const Color(0xFF7A5C57)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class OutfitImage extends StatelessWidget {
  const OutfitImage(this.outfit, {super.key});
  final Outfit outfit;

  @override
  Widget build(BuildContext context) {
    if (outfit.image.isNotEmpty) return AssetImg(outfit.image);
    if (!outfit.details.top.illustration) {
      return AssetImg(outfit.details.top.image);
    }
    return const ColoredBox(
      color: Color(0xFFF5E6D5),
      child: Center(
        child: Icon(Icons.checkroom, color: AppColors.maroon, size: 38),
      ),
    );
  }
}

class OutfitStrip extends StatefulWidget {
  const OutfitStrip({super.key, this.excludeId, this.motifId, this.store});
  final String? excludeId, motifId;
  final OutfitStore? store;

  @override
  State<OutfitStrip> createState() => _OutfitStripState();
}

class _OutfitStripState extends State<OutfitStrip> {
  OutfitStore get store => widget.store ?? OutfitStore.instance;
  @override
  void initState() {
    super.initState();
    final source = store;
    final refresh = widget.motifId != null;
    Future.microtask(() => source.load(refresh: refresh));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      if (store.loading) return const LinearProgressIndicator();
      if (store.failed) {
        return TextButton(
          onPressed: () => store.load(refresh: true),
          child: const Text('Gagal memuat outfit. Coba lagi'),
        );
      }
      final outfits = store
          .forMotif(widget.motifId)
          .where((o) => o.id != widget.excludeId)
          .toList();
      if (outfits.isEmpty) {
        return const Center(child: Text('Belum ada rekomendasi outfit.'));
      }
      return SizedBox(
        height: 165,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: outfits.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final o = outfits[i];
            return GestureDetector(
              onTap: () => context.push(o.location),
              child: SizedBox(
                width: 128,
                child: Column(
                  children: [
                    Expanded(child: OutfitCard(outfit: o, showText: false)),
                    const SizedBox(height: 4),
                    Text(
                      o.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.sans(12, color: AppColors.dark),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}
