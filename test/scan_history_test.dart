import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:kainara/models/scan_record.dart';
import 'package:kainara/screens/riwayat_page.dart';
import 'package:kainara/widgets/skin_choice_dialog.dart';
import 'package:kainara/services/scan_api.dart';

void main() {
  test('differentiate quota sources and ignore malformed responses', () {
    ScanLimit limit(String body, [String delay = '60']) =>
        ScanLimit.fromResponse(
          http.Response(body, 429, headers: {'retry-after': delay}),
        );
    expect(
      limit('{"code":"provider_quota_exceeded"}').message,
      contains('Gemini'),
    );
    final account = limit('{"code":"ai_request_quota_exceeded"}', '23');
    expect(account.message, contains('akun'));
    expect(account.message, contains('23 detik'));
    expect(limit('<html>', 'invalid').seconds, isNull);
    expect(limit('[]', '86400').message, contains('24 jam'));
  });
  test('daily Gemini limit identifies the reset window', () {
    final error = ScanLimit.fromResponse(
      http.Response(
        '{"scope":"daily","code":"provider_quota_exceeded"}',
        429,
        headers: {'retry-after': '89000'},
      ),
    );
    expect(error.message, contains('harian'));
    expect(error.seconds, 89000);
  });
  test(
    'profile write is owner scoped, verified and does not duplicate scans',
    () async {
      String? value;
      var caller = 'owner';
      var writes = 0;
      bool ignore = false;
      final client = SupabaseClient(
        'https://example.invalid',
        'test',
        httpClient: MockClient((r) async {
          expect(r.url.path, '/rest/v1/profiles');
          expect(r.url.queryParameters['id'], 'eq.owner');
          if (r.method == 'PATCH') {
            writes++;
            expect(
              r.url.queryParameters['skintone_terakhir'],
              value == null ? 'is.null' : 'eq.$value',
            );
            final data = jsonDecode(r.body) as Map;
            expect(data.keys.single, 'skintone_terakhir');
            if (!ignore) value = data.values.single as String;
            return http.Response('', 204, request: r);
          }
          final row = {'skintone_terakhir': value};
          return http.Response(
            jsonEncode(row),
            200,
            request: r,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      final service = SkinProfile.test(client, () => caller);
      await service.save('owner', 'tone-a');
      await service.save('owner', 'tone-a');
      expect(writes, 1);
      await service.save('owner', 'tone-b');
      expect(value, 'tone-b');
      ignore = true;
      await expectLater(
        service.save('owner', 'tone-c'),
        throwsA(isA<ScanFailure>()),
      );
      caller = 'different';
      await expectLater(
        service.save('owner', 'tone-d'),
        throwsA(isA<ScanFailure>()),
      );
      expect(writes, 3);
    },
  );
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
    'estimated_skin_color': 'Cokelat muda (#D9A877)',
    'lighting_quality': 'neutral',
    'uncertainty': 'low',
    'matched_skintone': {
      'id': 'tone-1',
      'nama': 'Sawo Muda',
      'hex_color': '#D9A877',
    },
    'recommended_tapis_colors': ['Emas'],
  };
  for (final kind in ScanKind.values) {
    test('scan request and validated response for ${kind.name}', () async {
      final isSkin = kind == ScanKind.skintone;
      final api = ScanApi(
        url: 'https://example.invalid',
        client: MockClient((r) async {
          if (r.method == 'GET') {
            expect(r.url.path, '/api/ai/status');
            return http.Response(
              jsonEncode({
                'data': {
                  'enabled': true,
                  'motif_vision': true,
                  'skin_tone_vision': true,
                  'provider': 'gemini',
                },
              }),
              200,
            );
          }
          expect(
            r.url.path,
            isSkin ? '/api/ai/scan-skin-tone' : '/api/ai/scan-motif',
          );
          expect(r.headers.containsKey('Authorization'), isTrue);
          expect(r.body, contains('name="consent_to_provider"'));
          expect(r.body, contains('gemini'));
          expect(r.body.contains('name="skin_area_only"'), isSkin);
          expect(r.body, contains('name="image"'));
          return http.Response(jsonEncode(isSkin ? skin : motif), 200);
        }),
      );
      addTearDown(api.close);
      final provider = await api.provider(kind);
      final result = await api.analyze(
        kind: kind,
        provider: provider,
        bytes: Uint8List.fromList([1, 2, 3]),
        accessToken: 'fixture',
      );
      expect(result.name, isSkin ? 'Sawo Muda' : 'Kapal');
    });
    test('high uncertainty blocks ${kind.name} history', () {
      expect(
        () => ScanRecord.fromAnalysis(kind, {
          ...(kind == ScanKind.motif ? motif : skin),
          'uncertainty': 'high',
        }),
        throwsA(isA<ScanFailure>()),
      );
    });
  }
  test('poor lighting and missing skin require a retake', () {
    for (final field in [
      {'lighting_quality': 'underexposed'},
      {'lighting_quality': 'overexposed'},
      {'lighting_quality': 'color_cast'},
      {'analysis_status': 'no_skin'},
    ]) {
      expect(
        () => ScanRecord.fromAnalysis(ScanKind.skintone, {...skin, ...field}),
        throwsA(isA<ScanFailure>()),
      );
    }
  });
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
  final palette = SkinChoice.palette([
    {'id': 'tone-1', 'nama': 'Sawo Muda', 'hex_color': '#D9A877'},
    {'id': 'bad', 'nama': 'Invalid', 'hex_color': '#xyz'},
  ]);
  test('AI palette ID is saved automatically without manual confirmation', () {
    expect(records.first.toRow('owner'), isNot(contains('skintone_id')));
    final row = records.last.toRow('owner');
    expect(row['skintone_id'], 'tone-1');
    expect(ScanRecord.fromRow(row).name, 'Sawo Muda');
    expect((row['hasil'] as Map).containsKey('warna_pilihan'), isFalse);
    for (final bad in [
      null,
      {'id': 'bad'},
      {},
    ]) {
      expect(
        () => ScanRecord.fromAnalysis(ScanKind.skintone, {
          ...skin,
          'matched_skintone': bad,
        }),
        throwsA(isA<ScanFailure>()),
      );
    }
  });
  testWidgets('skin choice requires explicit selection and can be skipped', (
    tester,
  ) async {
    SkinChoice? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selected = await showDialog<SkinChoice>(
                  context: context,
                  builder: (_) =>
                      SkinChoiceDialog(options: palette, estimate: 'Sedang'),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.text('Sawo Muda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan pilihan'));
    await tester.pumpAndSettle();
    expect(selected?.id, 'tone-1');
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
  });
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
  test('history uses the original color and supports older skin records', () {
    final row = records.last.toRow('owner');
    row['tone'] = {'hex_color': '#FFFFFF'};
    expect(ScanRecord.fromRow(row).skinColor, 0xffd9a877);
    row['hasil'] = {
      'nama': 'Sedang',
      'detail': '#ABCDEF',
      'warna_pilihan': 'Sawo Muda',
    };
    final old = ScanRecord.fromRow(row);
    expect(old.name, 'Sawo Muda');
    expect(old.skinColor, 0xffffffff);
    expect(old.detail, isEmpty);
    row.remove('tone');
    expect(ScanRecord.fromRow(row).skinColor, 0xffabcdef);
    row['hasil'] = {'nama': 'Sedang'};
    expect(ScanRecord.fromRow(row).skinColor, isNull);
  });
  testWidgets('history switches tabs and opens stored details', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: RiwayatPage(load: () async => records)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kapal'), findsOneWidget);
    await tester.tap(find.text('Skintone'));
    await tester.pumpAndSettle();
    expect(find.text('Kapal'), findsNothing);
    expect(
      tester
          .widget<ColoredBox>(find.byKey(const Key('history-skin-color')))
          .color,
      const Color(0xffd9a877),
    );
    expect(find.textContaining('#D9A877'), findsNothing);
    await tester.tap(find.text('Sawo Muda'));
    await tester.pumpAndSettle();
    expect(find.textContaining('#D9A877'), findsNothing);
    expect(find.text('Emas'), findsOneWidget);
  });
}
