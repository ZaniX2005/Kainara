import 'package:flutter_test/flutter_test.dart';
import 'package:kainara/data/auth_store.dart';
import 'package:kainara/data/settings_store.dart';

void main() {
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
