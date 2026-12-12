import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kainara/widgets/region_filter_dialog.dart';

void main() {
  testWidgets('filter motif dan outfit menampilkan pilihan dan menerapkannya', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Set<String>? selectedRegions;
    OutfitFilter? selectedOutfits;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextButton(
                onPressed: () async {
                  selectedRegions = await showRegionFilterDialog(
                    tester.element(find.byType(Scaffold)),
                    selected: const {},
                  );
                },
                child: const Text('Open region filter'),
              ),
              TextButton(
                onPressed: () async {
                  selectedOutfits = await showOutfitFilterDialog(
                    tester.element(find.byType(Scaffold)),
                    initial: const OutfitFilter(),
                    categories: const ['Adat', 'Formal'],
                    colors: const ['Emas'],
                  );
                },
                child: const Text('Open outfit filter'),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open region filter'));
    await tester.pumpAndSettle();
    expect(find.text('Filter Daerah Motif Tapis'), findsOneWidget);
    await tester.tap(find.text('Lampung Barat'));
    await tester.tap(find.text('Terapkan'));
    await tester.pumpAndSettle();
    expect(selectedRegions, contains('Lampung Barat'));
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Open outfit filter'));
    await tester.pumpAndSettle();
    expect(find.text('Filter Rekomendasi Outfit'), findsOneWidget);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Warna utama'), findsOneWidget);
    await tester.tap(find.text('Adat'));
    await tester.tap(find.text('Emas'));
    await tester.tap(find.text('Terapkan'));
    await tester.pumpAndSettle();
    expect(selectedOutfits?.types, contains('Adat'));
    expect(selectedOutfits?.colors, contains('Emas'));
    expect(tester.takeException(), isNull);
  });
}
