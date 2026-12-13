import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Retain the SDK key so existing logins survive an app upgrade.
class SessionStorage extends SharedPreferencesLocalStorage {
  SessionStorage(String url)
    : super(
        persistSessionKey:
            'sb-${Uri.parse(url).host.split(".").first}-auth-token',
      );
  late SharedPreferences _prefs;
  String get _setting => '$persistSessionKey.remember';
  bool get enabled => _prefs.getBool(_setting) ?? true;

  @override
  Future<void> initialize() async {
    await super.initialize();
    _prefs = await SharedPreferences.getInstance();
    if (!enabled) await removePersistedSession();
  }

  @override
  Future<bool> hasAccessToken() async =>
      enabled && await super.hasAccessToken();
  @override
  Future<String?> accessToken() async =>
      enabled ? await super.accessToken() : null;
  @override
  Future<void> persistSession(String persistSessionString) async {
    if (enabled) await super.persistSession(persistSessionString);
    if (!enabled) await removePersistedSession();
  }

  Future<void> setEnabled(bool value, String? Function() session) async {
    if (!await _prefs.setBool(_setting, value)) {
      throw StateError('Preferensi gagal disimpan.');
    }
    final current = session();
    if (!value || current == null) {
      await removePersistedSession();
    } else {
      await persistSession(current);
    }
  }
}
