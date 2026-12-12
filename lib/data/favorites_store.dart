import 'package:flutter/foundation.dart';

import '../services/favorites_api.dart';

class FavoritesStore extends ChangeNotifier {
  FavoritesStore([this._api]);
  static FavoritesStore instance = FavoritesStore();

  final FavoritesApi? _api;
  final _keys = <String>{};
  final _pending = <String>{};
  int _session = 0;
  String? _userId;
  bool loading = false;
  bool failed = false;

  bool isFav(String key) => _keys.contains(key);
  bool pending(String key) => _pending.contains(key);
  bool get saving => _pending.isNotEmpty;

  Future<void> setUser(String? userId) async {
    _session++;
    _userId = userId;
    _keys.clear();
    _pending.clear();
    loading = false;
    failed = false;
    if (userId == null || _api == null) {
      notifyListeners();
      return;
    }
    await refresh();
  }

  Future<void> refresh() async {
    final user = _userId;
    if (user == null || _api == null || loading || saving) return;
    final session = _session;
    loading = true;
    failed = false;
    notifyListeners();
    try {
      final saved = await _api.load(user);
      if (_session != session) return;
      _keys
        ..clear()
        ..addAll(saved);
    } catch (_) {
      if (_session == session) failed = true;
    } finally {
      if (_session == session) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> toggle(String key) => _change({key}, add: !isFav(key));

  Future<bool> removeAll(Set<String> keys) =>
      _change(keys.intersection(_keys), add: false);

  Future<bool> _change(Set<String> keys, {required bool add}) async {
    if (keys.isEmpty) return true;
    if (loading || keys.any(pending)) return false;
    final user = _userId;
    final session = _session;
    if (_api != null && (user == null || failed)) return false;
    _pending.addAll(keys);
    try {
      if (_api != null) {
        notifyListeners();
        if (add) {
          await _api.add(user!, keys.single);
        } else {
          await _api.remove(user!, keys);
        }
      }
      if (_session != session) return false;
      if (add) {
        _keys.addAll(keys);
      } else {
        _keys.removeAll(keys);
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (_session == session) {
        _pending.removeAll(keys);
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _session++;
    super.dispose();
  }
}
