import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kainara/data/motif_store.dart';
import 'package:kainara/data/outfit_store.dart';
import 'package:kainara/screens/home_page.dart';
import 'package:kainara/services/kainara_api.dart';
import 'package:kainara/widgets/slanted_tabs.dart';

void main() {
  testWidgets('beranda menampilkan motif dari API', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = KainaraApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/motifs');
        return http.Response(
          '{"data":[{"id":"api-motif","nama":"Jung Sarat","daerah_asal":"Lampung",'
          '"gambar_url":"assets/images/motif/motif_1.png"},'
          '{"id":"second-motif","nama":"Raja Tunggal","daerah_asal":"Lampung"}]}',
          200,
        );
      }),
    );
    final store = MotifStore(api);
    final outfits = OutfitStore(
      () async => [
        {
          'id': 'admin',
          'nama': 'Busana Tapis',
          'kategori': 'formal',
          'is_published': true,
        },
        {'id': 'draft', 'nama': 'Belum terbit', 'is_published': false},
      ],
    );
    addTearDown(outfits.dispose);
    addTearDown(api.close);
    addTearDown(store.dispose);

    await tester.runAsync(
      () => GoogleFonts.pendingFonts([
        GoogleFonts.poppins(),
        GoogleFonts.poppins(fontWeight: FontWeight.w700),
      ]),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(motifStore: store, outfitStore: outfits),
      ),
    );
    await tester.pumpAndSettle();

    final appBar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
    expect(appBar.expandedHeight, 464);
    final bannerRect = tester.getRect(find.byType(PageView));
    final tabsRect = tester.getRect(find.byType(SlantedTabs));
    expect(tabsRect.top - bannerRect.bottom, 10);

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/images/home_tabs_overlay.png',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/images/motif/motif_1.png',
      ),
      findsOneWidget,
    );
    expect(find.text('Jung Sarat'), findsOneWidget);
    expect(find.text('Raja Tunggal'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'jung');
    await tester.pump();
    expect(find.text('Jung Sarat'), findsOneWidget);
    expect(find.text('Raja Tunggal'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();

    await tester.tap(find.text('Rekomendasi Outfit'));
    await tester.pumpAndSettle();
    expect(find.text('Busana Tapis'), findsOneWidget);
    expect(find.text('Formal'), findsOneWidget);
    expect(find.text('Belum terbit'), findsNothing);

    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
