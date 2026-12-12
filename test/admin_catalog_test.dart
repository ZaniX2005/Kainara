import 'package:flutter_test/flutter_test.dart';
import 'package:kainara/data/outfit_store.dart';
import 'package:kainara/data/motif_store.dart';
import 'package:kainara/services/kainara_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'dart:convert';

void main() {
  test(
    'Published outfits follow admin edits, associations and removals',
    () async {
      final row = <String, dynamic>{
        'id': 'one',
        'nama': 'Kebaya',
        'deskripsi': 'Emas',
        'is_published': true,
        'kategori': 'formal',
        'warna_utama': 'Merah',
        'gambar_url': null,
        'outfit_motif': [
          {'motif_id': 'a'},
          {'motif_id': 'b'},
        ],
      };
      final rows = [
        row,
        {...row, 'id': 'draft', 'is_published': false},
      ];
      final store = OutfitStore(() async => rows);
      addTearDown(store.dispose);
      await store.load();
      expect(store.items.single.name, 'Kebaya');
      expect(store.forMotif('a').single.favoriteKey, 'outfit:one');
      expect(store.forMotif('b').single.image, isEmpty);
      expect(store.forMotif('c'), isEmpty);
      expect(store.colors, ['Merah']);
      row.addAll({
        'nama': 'Tapis',
        'gambar_url': 'https://example.invalid/photo.png',
        'outfit_motif': [
          {'motif_id': 'c'},
        ],
      });
      await store.load(refresh: true);
      expect(store.forMotif('a'), isEmpty);
      expect(store.forMotif('c').single.name, 'Tapis');
      expect(store.items.single.favoriteKey, 'outfit:one');
      expect(store.items.single.image, endsWith('photo.png'));
      row['is_published'] = false;
      await store.load(refresh: true);
      expect(store.items, isEmpty);
      rows.clear();
      await store.load(refresh: true);
      expect(store.failed, isFalse);
      expect(store.items, isEmpty);
    },
  );

  test(
    'Flask motif refresh removes withdrawn items and reflects edits',
    () async {
      final row = <String, dynamic>{
        'id': 'a',
        'nama': 'Awal',
        'is_published': true,
      };
      final api = KainaraApi(
        client: MockClient((request) async {
          expect(request.url.path, '/api/motifs');
          return http.Response(
            jsonEncode({
              'data': [row],
            }),
            200,
          );
        }),
      );
      final store = MotifStore(api);
      addTearDown(store.dispose);
      addTearDown(api.close);
      await store.load();
      expect(store.items.single.name, 'Awal');
      row['nama'] = 'Baru';
      await store.load(refresh: true);
      expect(store.items.single.name, 'Baru');
      row['is_published'] = false;
      await store.load(refresh: true);
      expect(store.items, isEmpty);
    },
  );
}
