import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kainara/services/kainara_api.dart';
import 'package:kainara/services/supabase_config.dart';

void main() {
  test('remote URLs carrying session information require HTTPS', () {
    expect(safeApiUri(Uri.parse('https://example.test')), isTrue);
    expect(safeApiUri(Uri.parse('http://example.test')), isFalse);
    expect(safeApiUri(Uri.parse('https://example.test@other.test')), isFalse);
    expect(safeApiUri(Uri.parse('/relative')), isFalse);
  });
  test(
    'profile calls reject blank sessions and redact server errors',
    () async {
      int calls = 0;
      final api = KainaraApi(
        client: MockClient((r) async {
          calls++;
          return http.Response('{"message":"private fixture detail"}', 500);
        }),
      );
      addTearDown(api.close);
      await expectLater(
        api.getMyProfile('  '),
        throwsA(isA<KainaraApiException>()),
      );
      expect(calls, 0);
      await expectLater(
        api.getMyProfile('fixture'),
        throwsA(
          isA<KainaraApiException>().having(
            (e) => e.message,
            'message',
            isNot(contains('private fixture')),
          ),
        ),
      );
      expect(calls, 1);
    },
  );
}
