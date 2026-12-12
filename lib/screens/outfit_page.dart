import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../data/outfit_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/outfit_card.dart';
import '../widgets/round_icon_button.dart';

class OutfitPage extends StatefulWidget {
  const OutfitPage({super.key, this.motifId});
  final String? motifId;

  @override
  State<OutfitPage> createState() => _OutfitPageState();
}

class _OutfitPageState extends State<OutfitPage> {
  final store = OutfitStore.instance;
  Future<void> _refresh() => store.load(refresh: true);
  @override
  void initState() {
    super.initState();
    Future.microtask(_refresh);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.maroon,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: Icons.chevron_left,
                    onTap: () =>
                        context.canPop() ? context.pop() : context.go('/'),
                  ),
                  const SizedBox(width: 12),
                  Text('Rekomendasi Outfit', style: AppText.serif(18)),
                ],
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: store,
                builder: (context, _) {
                  if (store.loading) {
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    );
                  }
                  if (store.failed || store.forMotif(widget.motifId).isEmpty) {
                    return Center(
                      child: TextButton(
                        onPressed: _refresh,
                        child: Text(
                          store.failed
                              ? 'Gagal memuat outfit. Coba lagi'
                              : 'Belum ada outfit. Muat ulang',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    );
                  }
                  final outfits = store.forMotif(widget.motifId);
                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: GridView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      itemCount: outfits.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.72,
                          ),
                      itemBuilder: (_, i) => GestureDetector(
                        onTap: () => context.push(outfits[i].location),
                        child: OutfitCard(outfit: outfits[i]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
