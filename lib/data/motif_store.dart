import 'package:flutter/foundation.dart';

import '../models/motif.dart';
import '../services/kainara_api.dart';

class MotifStore extends ChangeNotifier {
  MotifStore(this._api);

  static final instance = MotifStore(KainaraApi.instance);
  final KainaraApi _api;
  List<Motif> items = const [];
  bool loading = false;
  bool failed = false;
  bool _loaded = false;

  List<String> get regions => {
    for (final motif in items)
      if (motif.region.isNotEmpty) motif.region,
  }.toList()..sort();

  Future<void> load({bool refresh = false}) async {
    if (loading || (_loaded && !refresh)) return;
    loading = true;
    failed = false;
    notifyListeners();
    try {
      final data = await _api.getMotifs();
      items = List.unmodifiable(
        data.where((row) => row['is_published'] != false).map(Motif.fromApi),
      );
      if (kDebugMode) debugPrint('KaiNara catalog motifs=${items.length}');
      _loaded = true;
    } catch (_) {
      failed = true;
      items = const [];
      _loaded = false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
