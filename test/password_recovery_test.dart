import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kainara/services/password_recovery.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

void main() {
  PasswordRecovery fixture(MockClient client) => PasswordRecovery(
    client: client,
    url: 'https://auth.example.test',
    publishableKey: 'fixture',
  );
  test('HTML from proxy is not a successful recovery request', () async {
    final recovery = fixture(
      MockClient((_) async => http.Response('<html>', 200)),
    );
    await expectLater(
      recovery.request('a@example.test'),
      throwsA(isA<AuthException>()),
    );
  });
  test('cancel invalidates an unfinished OTP verification', () async {
    final reply = Completer<http.Response>();
    final recovery = fixture(MockClient((_) => reply.future));
    final pending = recovery.verify('test@example.test', '000000');
    await recovery.clear();
    reply.complete(http.Response('{"access_token":"fixture"}', 200));
    await expectLater(pending, throwsA(isA<AuthException>()));
    expect(recovery.verified, isFalse);
  });
  test('failed new OTP cannot reuse the old account session', () async {
    var calls = 0;
    final recovery = fixture(
      MockClient(
        (_) async => ++calls == 1
            ? http.Response('{"access_token":"fixture"}', 200)
            : http.Response('{}', 403),
      ),
    );
    await recovery.verify('a@example.test', '000000');
    await expectLater(
      recovery.verify('b@example.test', '111111'),
      throwsA(isA<AuthException>()),
    );
    await expectLater(
      recovery.updatePassword('Fixture123'),
      throwsA(isA<AuthException>()),
    );
    expect(calls, 2);
  });
  test(
    'malformed success and expired credentials never report an update',
    () async {
      var attempts = 0;
      final recovery = fixture(
        MockClient((r) async {
          if (r.method == 'POST') {
            return http.Response('{"access_token":"fixture"}', 200);
          }
          return ++attempts == 1
              ? http.Response('<html>', 200)
              : http.Response('{}', 401);
        }),
      );
      await recovery.verify('a@example.test', '000000');
      for (var i = 0; i < 2; i++) {
        await expectLater(
          recovery.updatePassword('Fixture123'),
          throwsA(isA<AuthException>()),
        );
      }
      expect(recovery.verified, isFalse);
    },
  );
  test('remote HTTP recovery is blocked before sending', () async {
    final recovery = PasswordRecovery(
      url: 'http://example.test',
      client: MockClient((_) async => fail('unexpected network request')),
    );
    await expectLater(
      recovery.request('a@example.test'),
      throwsA(isA<AuthException>()),
    );
  });

  test(
    'recovery requires a verified code before changing a password',
    () async {
      final paths = <String>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        paths.add(path);
        expect(request.headers['apikey'], 'test-publishable-key');
        switch (path) {
          case '/auth/v1/recover':
            expect(jsonDecode(request.body)['email'], 'test@example.com');
            return http.Response('{}', 200);
          case '/auth/v1/verify':
            final body = jsonDecode(request.body);
            expect(body['type'], 'recovery');
            if (body['token'] == '123456') {
              return http.Response(
                '{"access_token":"fake-recovery-token"}',
                200,
              );
            }
            return http.Response('{"code":"otp_expired"}', 403);
          case '/auth/v1/user':
            expect(request.method, 'PUT');
            expect(
              request.headers['authorization'],
              'Bearer fake-recovery-token',
            );
            expect(jsonDecode(request.body)['password'], 'NewPassword1');
            return http.Response('{"id":"fixture"}', 200);
          case '/auth/v1/logout':
            expect(request.url.queryParameters['scope'], 'local');
            return http.Response('', 204);
          default:
            fail('Unexpected request path: $path');
        }
      });
      addTearDown(client.close);
      final recovery = PasswordRecovery(
        client: client,
        url: 'https://auth.example.test',
        publishableKey: 'test-publishable-key',
      );

      await recovery.request('test@example.com');
      await expectLater(
        recovery.verify('test@example.com', '000000'),
        throwsA(isA<AuthException>()),
      );
      expect(recovery.verified, isFalse);
      await expectLater(
        recovery.updatePassword('NewPassword1'),
        throwsA(isA<AuthException>()),
      );
      await recovery.verify('test@example.com', '123456');
      expect(recovery.verified, isTrue);
      await recovery.updatePassword('NewPassword1');
      expect(recovery.verified, isFalse);
      expect(paths, [
        '/auth/v1/recover',
        '/auth/v1/verify',
        '/auth/v1/verify',
        '/auth/v1/user',
        '/auth/v1/logout',
      ]);
    },
  );
}
