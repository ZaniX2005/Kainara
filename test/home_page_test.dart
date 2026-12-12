import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kainara/data/motif_store.dart';
import 'package:kainara/screens/home_page.dart';
import 'package:kainara/services/kainara_api.dart';
import 'package:kainara/widgets/slanted_tabs.dart';

void main() {
  testWidgets('beranda menampilkan motif dari API', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = KainaraApi(client: MockClient((request) async {
      expect(request.url.path, '/api/motifs');
      return http.Response(
        '{"data":[{"id":"api-motif","nama":"Jung Sarat","daerah_asal":"Lampung",'
        '"gambar_url":"assets/images/motif/motif_1.png"}]}',
        200,
      );
    }));
    final store = MotifStore(api);
    addTearDown(api.close);
    addTearDown(store.dispose);

    await tester.pumpWidget(MaterialApp(home: HomePage(motifStore: store)));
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

    await tester.tap(find.text('Rekomendasi Outfit'));
    await tester.pumpAndSettle();
    expect(find.text('Dress'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
