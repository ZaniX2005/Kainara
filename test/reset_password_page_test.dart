import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kainara/data/auth_store.dart';
import 'package:kainara/main.dart';
import 'package:kainara/router.dart';
import 'package:kainara/screens/login_page.dart';
import 'package:kainara/services/password_recovery.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

void main() {
  testWidgets(
    'Recovery OTP opens a matching password form and returns to login',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const url = 'https://example.invalid';
      var saves = 0;
      final httpClient = MockClient((request) async {
        switch (request.url.path) {
          case '/auth/v1/verify':
            expect(jsonDecode(request.body)['type'], 'recovery');
            return http.Response(
              jsonEncode({'access_token': 'test-only'}),
              200,
            );
          case '/auth/v1/user':
            saves++;
            expect(jsonDecode(request.body)['password'], 'example123');
            if (saves == 1) return http.Response('{}', 422);
            return http.Response('{"id":"fixture"}', 200);
          case '/auth/v1/logout':
            return http.Response('{}', 200);
          default:
            throw StateError('Unexpected request');
        }
      });
      final sdk = (await tester.runAsync(
        () async => SupabaseClient(url, 'test', httpClient: httpClient),
      ))!;
      final previous = AuthStore.instance;
      final auth = AuthStore(
        client: sdk,
        recovery: PasswordRecovery(
          client: httpClient,
          url: url,
          publishableKey: 'test',
        ),
      );
      AuthStore.instance = auth;
      try {
        await tester.pumpWidget(const KainaraApp());
        await tester.pumpAndSettle();
        router.push(
          '/otp',
          extra: const OtpFlow(
            purpose: OtpPurpose.reset,
            email: 'test@example.invalid',
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '123456');
        await tester.tap(find.text('Verifikasi kode'));
        await tester.pumpAndSettle();
        expect(auth.loggedIn, isFalse);
        expect(find.text('Password baru'), findsOneWidget);
        expect(find.text('Ulangi password baru'), findsOneWidget);
        final fields = find.byType(TextFormField);
        Future<void> submit() async {
          final save = find.text('Simpan password');
          await tester.ensureVisible(save);
          await tester.pumpAndSettle();
          await tester.tap(save);
          await tester.pumpAndSettle();
        }

        await tester.enterText(fields.first, 'example123');
        await tester.enterText(fields.last, 'different123');
        await submit();
        expect(find.text('Kedua password belum sama.'), findsOneWidget);
        expect(saves, 0);
        await tester.enterText(fields.last, 'example123');
        await submit();
        expect(saves, 1);
        expect(auth.canResetPassword, isTrue);
        expect(fields, findsNWidgets(2));
        await submit();
        expect(saves, 2);
        expect(auth.canResetPassword, isFalse);
        expect(auth.loggedIn, isFalse);
        expect(find.byType(LoginPage), findsOneWidget);
      } finally {
        await tester.pumpWidget(const SizedBox());
        AuthStore.instance = previous;
        auth.dispose();
        await tester.runAsync(() async {
          await sdk.dispose();
        });
      }
    },
  );
}
