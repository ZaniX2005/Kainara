import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class FavoritesApi {
  Future<Set<String>> load(String userId);
  Future<void> add(String userId, String key);
  Future<void> remove(String userId, Set<String> keys);
}

/// All queries use the signed-in user's session and are also scoped by RLS.
class SupabaseFavoritesApi implements FavoritesApi {
  SupabaseFavoritesApi(this.client);
  final SupabaseClient client;

  static const _timeout = Duration(seconds: 15);

  @override
  Future<Set<String>> load(String userId) async {
    final keys = <String>{};
    const pageSize = 200;
    String? after;
    while (true) {
      var query = client
          .from('favorites')
          .select('item_key')
          .eq('user_id', userId);
      if (after != null) query = query.gt('item_key', after);
      final rows = await query
          .order('item_key')
          .limit(pageSize)
          .timeout(_timeout);
      keys.addAll(rows.map((row) => row['item_key'] as String));
      if (rows.length < pageSize) return keys;
      after = rows.last['item_key'] as String;
    }
  }

  @override
  Future<void> add(String userId, String key) async {
    await client
        .from('favorites')
        .upsert(
          {'user_id': userId, 'item_key': key},
          onConflict: 'user_id,item_key',
          ignoreDuplicates: true,
        )
        .timeout(_timeout);
  }

  @override
  Future<void> remove(String userId, Set<String> keys) async {
    if (keys.isEmpty) return;
    await client
        .from('favorites')
        .delete()
        .eq('user_id', userId)
        .inFilter('item_key', keys.toList())
        .timeout(_timeout);
  }
}
