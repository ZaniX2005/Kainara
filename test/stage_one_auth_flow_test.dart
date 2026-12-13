import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kainara/data/auth_store.dart';
import 'package:kainara/data/profile_store.dart';
import 'package:kainara/services/kainara_api.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  for (final initial in <String?>[null, '  ', 'Nama dari database']) {
    test(
      'verified signup seeds only missing or blank profile names (initial: $initial)',
      () async {
        const email = 'stage-one@example.test';
        const token = 'fixture-access-token';
        const password = 'TestPassword1';
        const user = {
          'id': 'fixture-user-id',
          'email': email,
          'user_metadata': {'nama': 'Nara Putri'},
        };
        final visited = <String>[];
        final scopes = <String?>[];
        final authHttp = MockClient((request) async {
          final path = request.url.path;
          visited.add(path);
          switch (path) {
            case '/auth/v1/signup':
              final body = jsonDecode(request.body);
              expect(body['email'], email);
              expect(body['data']['nama'], 'Nara Putri');
              return _json(user);
            case '/auth/v1/verify':
              final body = jsonDecode(request.body);
              expect(body['email'], email);
              expect(body['type'], 'email');
              if (body['token'] != '123456') {
                return _json({
                  'code': 'otp_expired',
                  'msg': 'Invalid OTP',
                }, status: 403);
              }
            case '/auth/v1/token':
              expect(request.url.queryParameters['grant_type'], 'password');
              expect(jsonDecode(request.body)['password'], password);
            case '/auth/v1/logout':
              scopes.add(request.url.queryParameters['scope']);
              return http.Response('', 204);
            default:
              fail('Unexpected authentication request: $path');
          }
          return _json({
            'access_token': token,
            'refresh_token': 'fixture-refresh-token',
            'token_type': 'bearer',
            'expires_in': 3600,
            'user': {...user, 'email_confirmed_at': '2026-12-12T00:00:00Z'},
          });
        });
        final supabase = SupabaseClient(
          'https://auth.example.test',
          'fixture-public-key',
          httpClient: authHttp,
          authOptions: const AuthClientOptions(
            autoRefreshToken: false,
            authFlowType: AuthFlowType.implicit,
          ),
        );
        String? savedName = initial;
        var writes = 0;
        final api = KainaraApi(
          client: MockClient((request) async {
            expect(request.url.path, '/api/profile/me');
            expect(request.headers['authorization'], 'Bearer $token');
            if (request.method == 'GET' && savedName == null) {
              return _json({}, status: 404);
            }
            if (request.method == 'PUT') {
              writes++;
              savedName =
                  (jsonDecode(request.body) as Map<String, dynamic>)['nama']
                      as String;
            }
            return _json({
              'data': {'id': 'fixture-user-id', 'nama': savedName},
            });
          }),
        );
        final auth = AuthStore(client: supabase, api: api);
        addTearDown(() async {
          auth.dispose();
          await supabase.dispose();
          api.close();
        });
        const flow = OtpFlow(purpose: OtpPurpose.register, email: email);

        expect(await auth.register('  Nara Putri  ', email, password), isTrue);
        expect(auth.loggedIn, isFalse);
        await expectLater(
          auth.verify(flow, '000000'),
          throwsA(isA<AuthException>()),
        );
        expect(auth.loggedIn, isFalse);

        await auth.verify(flow, '123456');
        expect(auth.loggedIn, isTrue);
        expect(ProfileStore.instance.verified, isTrue);
        await auth.loadProfile();
        final missing = initial == null || initial.trim().isEmpty;
        expect(savedName, missing ? 'Nara Putri' : initial);
        expect(ProfileStore.instance.name, savedName);
        expect(writes, missing ? 1 : 0);

        await auth.updateName('Nama setelah diedit');
        expect(ProfileStore.instance.name, 'Nama setelah diedit');
        await auth.logoutOthers();
        expect(scopes, ['others']);
        expect(auth.loggedIn, isTrue);
        await auth.logout();
        expect(scopes, ['others', 'local']);
        expect(auth.loggedIn, isFalse);
        expect(ProfileStore.instance.name, isEmpty);

        await auth.login(email, password);
        await auth.loadProfile();
        expect(ProfileStore.instance.name, 'Nama setelah diedit');
        expect(writes, missing ? 2 : 1);
        expect(
          visited,
          containsAllInOrder([
            '/auth/v1/signup',
            '/auth/v1/verify',
            '/auth/v1/verify',
            '/auth/v1/logout',
            '/auth/v1/token',
          ]),
        );
      },
    );
  }
}

http.Response _json(Map<String, dynamic> value, {int status = 200}) =>
    http.Response(
      jsonEncode(value),
      status,
      headers: {'content-type': 'application/json'},
    );
