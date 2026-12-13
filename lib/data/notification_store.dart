import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/supabase_config.dart';
import 'settings_store.dart';

enum NotifType { motif, outfit, scan }

enum NotifGroup { today, yesterday, earlier }

class NotifItem {
  const NotifItem({
    required this.id,
    required this.type,
    required this.group,
    required this.time,
    required this.title,
    required this.body,
    required this.action,
    this.unread = false,
    this.thumbAsset,
  });

  final String id;
  final NotifType type;
  final NotifGroup group;
  final String time;
  final String title;
  final String body;
  final String action;
  final bool unread;
  final String? thumbAsset;

  NotifItem copyWith({bool? unread}) => NotifItem(
    id: id,
    type: type,
    group: group,
    time: time,
    title: title,
    body: body,
    action: action,
    unread: unread ?? this.unread,
    thumbAsset: thumbAsset,
  );
}

class NotificationStore extends ChangeNotifier {
  NotificationStore(this.owner, this.fetch);
  final String? Function() owner;
  final Future<List<Map<String, dynamic>>> Function(NotifType) fetch;
  static final instance = _create();
  static NotificationStore _create() {
    final store = NotificationStore(
      () => isSupabaseConfigured
          ? Supabase.instance.client.auth.currentUser?.id
          : null,
      (type) async => Supabase.instance.client
          .from(type == NotifType.motif ? 'motifs' : 'outfits')
          .select('id,nama,deskripsi,gambar_url,updated_at,is_published')
          .eq('is_published', true)
          .order('updated_at', ascending: false)
          .order('id')
          .limit(30)
          .timeout(const Duration(seconds: 15)),
    );
    SettingsStore.instance.addListener(store.refresh);
    return store;
  }

  String? _account;
  int _generation = 0;
  bool loading = false, failed = false;
  List<NotifItem> _items = [];
  List<NotifItem> get items => _account == owner() ? _items : const [];
  bool get unread => items.any((e) => e.unread);
  String _key(String id) => 'catalog.read.v1.$id';

  Future<void> refresh() async {
    final version = ++_generation;
    final user = owner();
    if (user != _account) _items = [];
    _account = user;
    final prefs = SettingsStore.instance;
    final types = [
      if (prefs.motifNotificationsActive) NotifType.motif,
      if (prefs.outfitNotificationsActive) NotifType.outfit,
    ];
    _items = _items.where((i) => types.contains(i.type)).toList();
    loading = true;
    failed = false;
    notifyListeners();
    try {
      if (user == null || types.isEmpty) {
        _items = [];
        return;
      }
      final lists = await Future.wait(types.map(fetch));
      final storage = await SharedPreferences.getInstance();
      if (version != _generation || owner() != user) return;
      final read = storage.getStringList(_key(user))?.toSet() ?? <String>{};
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final entries = <(DateTime, NotifItem)>[];
      for (final (index, rows) in lists.indexed) {
        final type = types[index];
        final motif = type == NotifType.motif;
        for (final row in rows) {
          final date = DateTime.tryParse(row['updated_at']?.toString() ?? '')
              ?.toLocal();
          final name = row['nama']?.toString().trim() ?? '';
          final id = row['id']?.toString() ?? '';
          if (row['is_published'] != true ||
              date == null ||
              name.isEmpty ||
              id.isEmpty) {
            continue;
          }
          final key = '${type.name}:$id:${date.microsecondsSinceEpoch}';
          final group = !date.isBefore(today)
              ? NotifGroup.today
              : !date.isBefore(yesterday)
              ? NotifGroup.yesterday
              : NotifGroup.earlier;
          String pad(int n) => n.toString().padLeft(2, '0');
          final image = Uri.tryParse(row['gambar_url']?.toString() ?? '');
          final desc = row['deskripsi']?.toString().trim() ?? '';
          entries.add((
            date,
            NotifItem(
              id: key,
              type: type,
              group: group,
              time: group == NotifGroup.earlier
                  ? '${date.day}/${date.month}/${date.year}'
                  : '${pad(date.hour)}:${pad(date.minute)}',
              title: name,
              body: desc.isEmpty
                  ? (motif
                        ? 'Pembaruan katalog motif Tapis'
                        : 'Pembaruan rekomendasi outfit')
                  : desc,
              action: motif ? 'Buka detail' : 'Lihat outfit',
              unread: !read.contains(key),
              thumbAsset:
                  image != null &&
                      image.scheme == 'https' &&
                      image.host.isNotEmpty
                  ? image.toString()
                  : null,
            ),
          ));
        }
      }
      entries.sort((a, b) => b.$1.compareTo(a.$1));
      _items = [for (final e in entries) e.$2];
    } catch (_) {
      if (version == _generation) failed = true;
    } finally {
      if (version == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> markRead(Iterable<String> ids) async {
    final user = _account;
    if (user == null || user != owner()) return false;
    final selected = ids.toSet();
    try {
      final storage = await SharedPreferences.getInstance();
      final key = _key(user);
      final seen = {...?storage.getStringList(key), ...selected};
      final saved = await storage.setStringList(
        key,
        seen.skip(seen.length > 500 ? seen.length - 500 : 0).toList(),
      );
      if (!saved || user != _account || user != owner()) return false;
      _items = [
        for (final e in _items)
          selected.contains(e.id) ? e.copyWith(unread: false) : e,
      ];
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }
}
