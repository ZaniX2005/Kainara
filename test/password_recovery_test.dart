import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kainara/services/password_recovery.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

void main() {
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
            return http.Response('{}', 200);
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
