import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:kainara/models/scan_record.dart';
import 'package:kainara/screens/riwayat_page.dart';
import 'package:kainara/services/scan_api.dart';

void main() {
  final motif = {
    'status': 'success',
    'classification_status': 'identified',
    'image_quality': 'clear',
    'motif': {'id': 'm', 'nama': 'Kapal'},
    'image': 'ignored',
  };
  final skin = {
    'status': 'success',
    'analysis_status': 'analyzed',
    'image_quality': 'acceptable',
    'category_definitions_validated': true,
    'skin_tone_category': 'medium',
    'recommended_tapis_colors': ['Emas'],
  };
  final records = [
    ScanRecord.fromAnalysis(ScanKind.motif, motif),
    ScanRecord.fromAnalysis(ScanKind.skintone, skin),
  ];
  test('uncertain scans do not become history', () {
    expect(
      () => ScanRecord.fromAnalysis(ScanKind.motif, {
        ...motif,
        'classification_status': 'ambiguous',
      }),
      throwsA(isA<ScanFailure>()),
    );
    expect(
      () => ScanRecord.fromAnalysis(ScanKind.skintone, {
        ...skin,
        'category_definitions_validated': false,
      }),
      throwsA(isA<ScanFailure>()),
    );
  });
  test(
    'save summaries only and reload both types for the signed-in owner',
    () async {
      final rows = <Map<String, dynamic>>[];
      final client = SupabaseClient(
        'https://example.invalid',
        'test',
        httpClient: MockClient((r) async {
          expect(r.url.path, '/rest/v1/scan_logs');
          if (r.method == 'POST') {
            final row = jsonDecode(r.body) as Map<String, dynamic>;
            expect(row['user_id'], 'owner');
            expect(row['hasil'], isNot(contains('image')));
            rows.add({...row, 'created_at': '2026-12-12T12:00:00Z'});
            return http.Response('', 201, request: r);
          }
          expect(r.url.queryParameters['user_id'], 'eq.owner');
          return http.Response(
            jsonEncode(rows),
            200,
            request: r,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final history = ScanHistory(client);
      for (final record in records) {
        await history.save('owner', record);
      }
      final loaded = await history.load('owner');
      expect(loaded.first.motifId, 'm');
      expect(loaded.last.matches('emas'), isTrue);
      expect(loaded.map((e) => e.id), records.map((e) => e.id));
    },
  );
  test('missing timestamp does not hide older scans', () {
    final row = records.first.toRow('owner');
    final restored = ScanRecord.fromRow(row);
    expect(restored.createdAt, isNull);
    expect(restored.name, 'Kapal');
  });

  for (final visible in [true, false]) {
    test(
      'duplicate save requires matching owner and scan id, visible=$visible',
      () async {
        final record = records.first;
        var checks = 0;
        final client = SupabaseClient(
          'https://example.invalid',
          'test',
          httpClient: MockClient((r) async {
            const headers = {'content-type': 'application/json'};
            if (r.method == 'POST') {
              expect(jsonDecode(r.body)['id'], record.id);
              return http.Response(
                '{"code":"23505","message":"duplicate"}',
                409,
                request: r,
                headers: headers,
              );
            }
            checks++;
            expect(r.url.queryParameters['user_id'], 'eq.owner');
            expect(r.url.queryParameters['id'], 'eq.${record.id}');
            return http.Response(
              jsonEncode([
                if (visible) {'id': record.id},
              ]),
              200,
              request: r,
              headers: headers,
            );
          }),
        );
        addTearDown(client.dispose);
        final attempt = ScanHistory(client).save('owner', record);
        if (visible) {
          await attempt;
        } else {
          await expectLater(attempt, throwsA(isA<PostgrestException>()));
        }
        expect(checks, 1);
      },
    );
  }
  testWidgets('history switches tabs and opens stored details', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: RiwayatPage(load: () async => records)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kapal'), findsOneWidget);
    await tester.tap(find.text('Skintone'));
    await tester.pumpAndSettle();
    expect(find.text('Kapal'), findsNothing);
    await tester.tap(find.text('Sedang'));
    await tester.pumpAndSettle();
    expect(find.text('Emas'), findsOneWidget);
  });
}
