import 'package:material_ui/material_ui.dart';

import '../data/favorites_store.dart';
import '../theme/app_colors.dart';

class HeartButton extends StatelessWidget {
  final String favKey;
  final double size;
  const HeartButton({super.key, required this.favKey, this.size = 30});

  static Future<void> toggle(BuildContext context, String key) async {
    final store = FavoritesStore.instance;
    if (store.loading || store.pending(key)) return;
    final messenger = ScaffoldMessenger.of(context);
    if (store.failed) {
      await store.refresh();
      if (!context.mounted) return;
      if (!store.failed) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Favorit dimuat ulang. Ketuk hati untuk mengubahnya.',
            ),
          ),
        );
        return;
      }
    }
    final ok = await store.toggle(key);
    if (!ok && context.mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Favorit gagal disimpan. Coba lagi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FavoritesStore.instance,
      builder: (_, _) {
        final store = FavoritesStore.instance;
        final liked = store.isFav(favKey);
        final busy = store.loading || store.pending(favKey);
        return GestureDetector(
          onTap: busy ? null : () => toggle(context, favKey),
          child: Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              color: Color(0xE6F2F2F2),
              shape: BoxShape.circle,
            ),
            child: busy
                ? SizedBox.square(
                    dimension: size * .46,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.maroon,
                    ),
                  )
                : Icon(
                    liked ? Icons.favorite : Icons.favorite_border,
                    size: size * 0.52,
                    color: liked ? AppColors.maroon : const Color(0xFF4A4A4A),
                  ),
          ),
        );
      },
    );
  }
}
