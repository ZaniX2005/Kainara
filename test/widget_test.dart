import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:kainara/main.dart';
import 'package:kainara/screens/home_page.dart';
import 'package:kainara/screens/login_page.dart';

void main() {
  testWidgets('KaiNara opens login when there is no Supabase session', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const KainaraApp());
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
  });
}
