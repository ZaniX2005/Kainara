import 'package:flutter/foundation.dart';

class ProfileStore extends ChangeNotifier {
  ProfileStore._();
  static final instance = ProfileStore._();

  String name = '';
  String email = '';
  String gender = '';
  bool verified = false;
  Uint8List? avatarBytes;
  String? loadError;

  void update({
    String? name,
    String? email,
    String? gender,
    bool? verified,
    Uint8List? avatarBytes,
    bool clearAvatar = false,
  }) {
    if (name != null) this.name = name;
    if (email != null) this.email = email;
    if (gender != null) this.gender = gender;
    if (verified != null) this.verified = verified;
    if (avatarBytes != null) this.avatarBytes = avatarBytes;
    if (clearAvatar) this.avatarBytes = null;
    notifyListeners();
  }

  void setLoadError(String? error) {
    loadError = error;
    notifyListeners();
  }

  void reset() {
    loadError = null;
    update(name: '', email: '', gender: '', verified: false, clearAvatar: true);
  }
}
