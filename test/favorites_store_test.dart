import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kainara/widgets/heart_button.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kainara/data/favorites_store.dart';
import 'package:kainara/services/favorites_api.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MemoryApi implements FavoritesApi {
  final rows = <String, Set<String>>{};
  bool fail = false;
  Completer<void>? delay;
  @override
  Future<Set<String>> load(String userId) async {
    if (fail) throw StateError('offline');
    final result = {...?rows[userId]};
    await delay?.future;
    return result;
  }

  @override
  Future<void> add(String userId, String key) async {
    if (fail) throw StateError('offline');
    await delay?.future;
    (rows[userId] ??= {}).add(key);
  }

  @override
  Future<void> remove(String userId, Set<String> keys) async {
    if (fail) throw StateError('offline');
    rows[userId]?.removeAll(keys);
  }
}

void main() {
  const motif = 'motif:m1';
  const top = 'outfit:id-1';
  const bottom = 'outfit-bottom:id-1';
  testWidgets('Hearts reflect confirmed saves and restore after reopening', (
    tester,
  ) async {
    final original = FavoritesStore.instance;
    final api = MemoryApi();
    final store = FavoritesStore(api);
    FavoritesStore.instance = store;
    addTearDown(() => FavoritesStore.instance = original);
    await store.setUser('a');
    const page = MaterialApp(
      home: Scaffold(body: HeartButton(favKey: motif)),
    );
    await tester.pumpWidget(page);
    final delayed = Completer<void>();
    api.delay = delayed;
    await tester.tap(find.byType(HeartButton));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    delayed.complete();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
    final reopened = FavoritesStore(api);
    FavoritesStore.instance = reopened;
    await reopened.setUser('a');
    await tester.pumpWidget(page);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    api.fail = true;
    await tester.tap(find.byType(HeartButton));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.text('Favorit gagal disimpan. Coba lagi.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    reopened.dispose();
  });

  test('Restore favorites after restart, isolate users, delete only selected items', () async {
    final api = MemoryApi();
    final first = FavoritesStore(api);
    await first.setUser('a');
    for (final key in [motif, top, bottom]) {
      expect(await first.toggle(key), isTrue);
    }
    first.dispose();
    final second = FavoritesStore(api);
    await second.setUser('a');
    expect([motif, top, bottom].every(second.isFav), isTrue);
    await second.setUser(null);
    expect(second.isFav(top), isFalse);
    expect(await second.toggle(top), isFalse);
    await second.setUser('b');
    expect(second.isFav(top), isFalse);
    await second.toggle(top);
    await second.setUser('a');
    expect(await second.removeAll({motif, top, 'unknown'}), isTrue);
    await second.refresh();
    expect(second.isFav(bottom), isTrue);
    expect(second.isFav(motif), isFalse);
    expect(second.isFav(top), isFalse);
    expect(api.rows['b'], {top});
    await second.toggle(bottom);
    await second.refresh();
    expect(second.isFav(bottom), isFalse);
  });

  test('Failed operations never claim a change was saved', () async {
    final api = MemoryApi();
    final store = FavoritesStore(api);
    await store.setUser('a');
    await store.toggle(top);
    api.fail = true;
    expect(await store.toggle(bottom), isFalse);
    expect(await store.toggle(top), isFalse);
    expect(store.isFav(bottom), isFalse);
    expect(store.isFav(top), isTrue);
    await store.refresh();
    expect(store.failed, isTrue);
    api.fail = false;
    await store.refresh();
    expect(store.failed, isFalse);
    expect(store.isFav(top), isTrue);
  });

  test(
    'Late responses and repeated taps cannot contaminate another session',
    () async {
      final api = MemoryApi();
      final store = FavoritesStore(api);
      await store.setUser('a');
      final delay = Completer<void>();
      api.delay = delay;
      final pending = store.toggle(motif);
      expect(store.pending(motif), isTrue);
      expect(await store.toggle(motif), isFalse);
      api.delay = null;
      await store.setUser('b');
      delay.complete();
      await pending;
      expect(store.isFav(motif), isFalse);
      final read = Completer<void>();
      api.delay = read;
      final late = store.setUser('a');
      api.delay = null;
      await store.setUser('b');
      read.complete();
      await late;
      expect(store.isFav(motif), isFalse);
    },
  );

  test('Supabase requests use owner filters and idempotent writes', () async {
    final calls = <http.Request>[];
    final client = SupabaseClient(
      'https://example.invalid',
      'test',
      httpClient: MockClient((r) async {
        calls.add(r);
        return http.Response(
          r.method == 'GET'
              ? jsonEncode([
                  {'item_key': top},
                ])
              : '',
          r.method == 'GET' ? 200 : 204,
          request: r,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(client.dispose);
    final api = SupabaseFavoritesApi(client);
    expect(await api.load('a'), {top});
    await api.add('a', top);
    await api.remove('a', {top, bottom});
    expect(calls.map((r) => r.method), ['GET', 'POST', 'DELETE']);
    expect(calls.every((r) => r.url.path == '/rest/v1/favorites'), isTrue);
    expect(calls.first.url.queryParameters['user_id'], 'eq.a');
    expect(jsonDecode(calls[1].body), {'user_id': 'a', 'item_key': top});
    expect(
      calls[1].headers['Prefer'],
      contains('resolution=ignore-duplicates'),
    );
    expect(calls.last.url.queryParameters['user_id'], 'eq.a');
    expect(calls.last.url.queryParameters['item_key'], contains(bottom));
  });
}
