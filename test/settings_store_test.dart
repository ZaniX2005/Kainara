import 'package:shared_preferences/shared_preferences.dart';
import 'package:kainara/services/session_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kainara/data/auth_store.dart';
import 'package:kainara/data/settings_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('disabling login storage removes existing session and blocks refresh writes across restart', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SessionStorage('https://fixture.invalid');
    await store.initialize();
    await store.persistSession('first');
    expect(await store.hasAccessToken(), isTrue);
    await store.setEnabled(false, () => 'first');
    await store.persistSession('refreshed');
    expect(await store.accessToken(), isNull);
    final restarted = SessionStorage('https://fixture.invalid');
    await restarted.initialize();
    expect(restarted.enabled, isFalse);
    expect(await restarted.hasAccessToken(), isFalse);
    await restarted.setEnabled(true, () => 'second');
    expect(await restarted.accessToken(), 'second');
    await restarted.removePersistedSession();
    expect(await restarted.hasAccessToken(), isFalse);
  });

  test('notification pause preserves the selected notification channels', () {
    final settings = SettingsStore.instance;
    settings.setPauseNotifications(false);
    settings.setMotifNotifications(true);
    settings.setOutfitNotifications(true);

    settings.setPauseNotifications(true);
    expect(settings.motifNotificationsActive, isFalse);
    expect(settings.outfitNotificationsActive, isFalse);

    settings.setPauseNotifications(false);
    expect(settings.motifNotificationsActive, isTrue);
    expect(settings.outfitNotificationsActive, isTrue);
  });

  test('new passwords require six characters and a digit', () {
    expect(AuthStore.validPassword('abcde1'), isTrue);
    expect(AuthStore.validPassword('abcd1'), isFalse);
    expect(AuthStore.validPassword('abcdef'), isFalse);
  });
}
