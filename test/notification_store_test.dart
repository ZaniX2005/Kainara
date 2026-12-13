import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kainara/data/notification_store.dart';
import 'package:kainara/data/settings_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'published updates follow settings, version and account on restart',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = SettingsStore.instance;
      prefs.setOutfitNotifications(true);
      addTearDown(() {
        prefs.setPauseNotifications(false);
        prefs.setOutfitNotifications(false);
      });
      var user = 'a';
      var date = '2026-12-01T10:00:00Z';
      NotificationStore create() => NotificationStore(
        () => user,
        (type) async => [
          {
            'id': '1',
            'nama': type.name,
            'is_published': true,
            'updated_at': type == NotifType.motif
                ? date
                : '2026-12-02T10:00:00Z',
          },
          {
            'id': '2',
            'nama': 'draft',
            'is_published': false,
            'updated_at': date,
          },
        ],
      );
      final store = create();
      await store.refresh();
      expect(store.items.map((e) => e.title), ['outfit', 'motif']);
      expect(await store.markRead(store.items.map((e) => e.id)), isTrue);
      final reopened = create();
      await reopened.refresh();
      expect(reopened.unread, isFalse);
      date = '2026-12-03T10:00:00Z';
      await reopened.refresh();
      expect(reopened.items.first.unread, isTrue);
      expect(reopened.items.last.unread, isFalse);
      user = 'b';
      expect(reopened.items, isEmpty);
      await reopened.refresh();
      expect(reopened.items.every((e) => e.unread), isTrue);
      prefs.setPauseNotifications(true);
      await reopened.refresh();
      expect(reopened.items, isEmpty);
    },
  );
}
