import 'package:flutter/foundation.dart';

class SettingsStore extends ChangeNotifier {
  SettingsStore._();
  static final instance = SettingsStore._();

  bool pauseNotifications = false;
  bool motifNotifications = true;
  bool outfitNotifications = false;
  bool saveLoginInfo = true;

  bool get motifNotificationsActive =>
      !pauseNotifications && motifNotifications;
  bool get outfitNotificationsActive =>
      !pauseNotifications && outfitNotifications;

  void setPauseNotifications(bool value) {
    if (pauseNotifications == value) return;
    pauseNotifications = value;
    notifyListeners();
  }

  void setMotifNotifications(bool value) {
    if (motifNotifications == value && (!value || !pauseNotifications)) return;
    motifNotifications = value;
    if (value) pauseNotifications = false;
    notifyListeners();
  }

  void setOutfitNotifications(bool value) {
    if (outfitNotifications == value && (!value || !pauseNotifications)) return;
    outfitNotifications = value;
    if (value) pauseNotifications = false;
    notifyListeners();
  }

  Future<void> Function(bool)? _persist;
  bool _saving = false;
  void bindLoginStorage(bool enabled, Future<void> Function(bool) persist) {
    saveLoginInfo = enabled;
    _persist = persist;
  }

  Future<void> setSaveLoginInfo(bool value) async {
    if (_saving || saveLoginInfo == value) return;
    _saving = true;
    try {
      if (_persist != null) await _persist!(value);
      saveLoginInfo = value;
      notifyListeners();
    } finally {
      _saving = false;
    }
  }
}
