import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/motif.dart';
import '../services/supabase_config.dart';

class OutfitStore extends ChangeNotifier {
  OutfitStore(this._fetch);

  static final instance = OutfitStore(() async {
    if (!isSupabaseConfigured) throw StateError('Supabase belum tersedia');
    return Supabase.instance.client
        .from('outfits')
        .select(
          'id,nama,deskripsi,gambar_url,kategori,warna_utama,is_published,outfit_motif(motif_id)',
        )
        .eq('is_published', true)
        .order('updated_at', ascending: false)
        .order('id')
        .timeout(const Duration(seconds: 15));
  });

  final Future<List<Map<String, dynamic>>> Function() _fetch;
  List<Outfit> items = const [];
  bool loading = false;
  bool failed = false;
  bool _loaded = false;

  List<Outfit> forMotif(String? id) =>
      id == null ? items : items.where((o) => o.motifIds.contains(id)).toList();

  List<String> get categories => {
    for (final item in items)
      if (item.category.isNotEmpty) item.category,
  }.toList()..sort();

  List<String> get colors => {
    for (final item in items)
      if (item.color.isNotEmpty) item.color,
  }.toList()..sort();

  Future<void> load({bool refresh = false}) async {
    if (loading || (_loaded && !refresh)) return;
    loading = true;
    failed = false;
    notifyListeners();
    try {
      final rows = await _fetch();
      items = List.unmodifiable(
        rows.where((r) => r['is_published'] == true).map(Outfit.fromApi),
      );
      if (kDebugMode) {
        final links = items.fold<int>(
          0,
          (count, o) => count + o.motifIds.length,
        );
        debugPrint('KaiNara catalog outfits=${items.length} links=$links');
      }
      _loaded = true;
    } catch (_) {
      failed = true;
      _loaded = false;
      items = const [];
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
