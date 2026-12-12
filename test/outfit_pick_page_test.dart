import 'package:material_ui/material_ui.dart';
import 'package:kainara/data/outfit_store.dart';
import 'package:kainara/widgets/outfit_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kainara/screens/outfit_pick_page.dart';

void main() {
  testWidgets(
    'Long admin content fits a narrow phone and refresh replaces the outfit',
    (tester) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final rows = <Map<String, dynamic>>[
        {
          'id': 'x',
          'nama': 'Kebaya Baru + Rok Tapis',
          'deskripsi': 'Atasan: Kebaya brokat panjang | Detail renda di bagian atas\nBawahan: Rok Tapis panjang | Motif khas Lampung\nAksesori: Gelang Emas\nAksesori: Sepatu',
          'is_published': true,
        },
        {'id': 'hidden', 'nama': 'Draft', 'is_published': false},
      ];
      final store = OutfitStore(() async => rows);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: OutfitPickPage(id: 'x', store: store),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kebaya brokat panjang'), findsOneWidget);
      expect(find.text('Rok Tapis panjang'), findsOneWidget);
      await tester.ensureVisible(find.text('Gelang Emas'));
      await tester.pumpAndSettle();
      expect(find.text('Draft'), findsNothing);
      expect(find.text('Selendang'), findsNothing);
      expect(tester.takeException(), isNull);
      rows.first['is_published'] = false;
      await store.load(refresh: true);
      await tester.pumpAndSettle();
      expect(find.text('Outfit tidak tersedia. Muat ulang'), findsOneWidget);
    },
  );

  testWidgets('Detail motif hanya menampilkan pasangan terbit pilihan admin', (
    tester,
  ) async {
    final store = OutfitStore(
      () async => [
        for (final id in ['a', 'b', 'draft'])
          {
            'id': id,
            'nama': 'Outfit $id',
            'is_published': id != 'draft',
            'outfit_motif': [
              {'motif_id': id == 'b' ? 'lain' : 'pilihan'},
            ],
          },
      ],
    );
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OutfitStrip(motifId: 'pilihan', store: store),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Outfit a'), findsOneWidget);
    expect(find.text('Outfit b'), findsNothing);
    expect(find.text('Outfit draft'), findsNothing);
    expect(find.byIcon(Icons.checkroom), findsOneWidget);
  });

  testWidgets('outfit utama menampilkan rekomendasi dan favorit dapat diubah', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = OutfitStore(
      () async => [
        {'id': 'other', 'nama': 'Kebaya', 'is_published': true},
        {
          'id': 'selected',
          'nama': 'Busana adat',
          'kategori': 'adat',
          'warna_utama': 'Emas',
          'deskripsi': 'Deskripsi admin',
          'is_published': true,
        },
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: OutfitPickPage(id: 'selected', store: store),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Deskripsi admin'), findsOneWidget);
    expect(find.text('Busana adat'), findsOneWidget);
    expect(find.textContaining('Emas'), findsOneWidget);
    expect(find.text('Rekomendasi Atasan'), findsOneWidget);
    expect(find.text('Rekomendasi Bawahan'), findsOneWidget);
    expect(find.text('Mix & match'), findsOneWidget);
    expect(find.text('Koleksi Aksesori'), findsOneWidget);
    expect(find.text('Rekomendasi outfit lain'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.favorite_border).first);
    await tester.pump();

    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.tap(find.byIcon(Icons.favorite_border).first);
    await tester.pump();
    expect(find.byIcon(Icons.favorite), findsNWidgets(2));
    await tester.tap(find.byTooltip('Share'));
    await tester.pumpAndSettle();

    expect(find.text('Share ke'), findsOneWidget);
    expect(find.text('Salin teks'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
