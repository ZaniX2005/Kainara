import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/kainara_api.dart';
import '../services/password_recovery.dart';
import '../services/supabase_config.dart';
import 'favorites_store.dart';
import 'profile_store.dart';

class AuthStore extends ChangeNotifier {
  AuthStore({
    required SupabaseClient client,
    PasswordRecovery? recovery,
    KainaraApi? api,
  }) : _client = client,
       _recovery = recovery ?? PasswordRecovery(),
       _api = api ?? KainaraApi.instance {
    _subscription = client.auth.onAuthStateChange.listen(
      (_) => _syncSession(),
      onError: (Object _) {},
    );
    _syncSession();
  }

  AuthStore._unconfigured() : _client = null, _recovery = null, _api = null;

  static AuthStore instance = AuthStore._unconfigured();

  final SupabaseClient? _client;
  final PasswordRecovery? _recovery;
  final KainaraApi? _api;
  StreamSubscription<AuthState>? _subscription;
  String? _userId;
  int _profileRequest = 0;
  bool _savingName = false;

  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static bool validEmail(String email) => _emailPattern.hasMatch(email.trim());
  static bool validPassword(String password) =>
      password.length >= 6 && RegExp(r'[0-9]').hasMatch(password);

  GoTrueClient get _auth =>
      _client?.auth ??
      (throw const AuthException('Konfigurasi Supabase belum tersedia.'));
  PasswordRecovery get _passwordRecovery =>
      _recovery ??
      (throw const AuthException('Konfigurasi Supabase belum tersedia.'));

  bool get loggedIn => _client?.auth.currentSession != null;
  bool get canResetPassword => _recovery?.verified ?? false;

  void _syncSession() {
    final user = _client?.auth.currentSession?.user;
    final changed = _userId != user?.id;
    _userId = user?.id;
    final profile = ProfileStore.instance;
    if (changed) {
      _savingName = false;
      unawaited(_recovery?.clear());
      _profileRequest++;
      profile.reset();
      unawaited(FavoritesStore.instance.setUser(user?.id));
    }
    if (user != null) {
      final name = user.userMetadata?['nama'];
      final gender = user.userMetadata?['gender'];
      profile.update(
        name: changed && name is String ? name.trim() : null,
        email: user.email ?? '',
        gender: gender is String ? gender : '',
        verified: user.emailConfirmedAt != null,
      );
      if (changed) unawaited(loadProfile());
    }
    if (changed) notifyListeners();
  }

  Future<void> login(String email, String password) async {
    await _auth.signInWithPassword(email: email.trim(), password: password);
    _syncSession();
  }

  Future<bool> register(String name, String email, String password) async {
    final response = await _auth.signUp(
      email: email.trim(),
      password: password,
      data: {'nama': name.trim()},
    );
    _syncSession();
    return response.session == null;
  }

  Future<void> requestPasswordReset(String email) =>
      _passwordRecovery.request(email.trim());

  Future<void> resend(OtpFlow flow) async {
    if (flow.purpose == OtpPurpose.reset) {
      await requestPasswordReset(flow.email);
    } else {
      await _auth.resend(type: OtpType.signup, email: flow.email);
    }
  }

  Future<void> verify(OtpFlow flow, String code) async {
    if (flow.purpose == OtpPurpose.reset) {
      await _passwordRecovery.verify(flow.email, code);
      return;
    }
    final response = await _auth.verifyOTP(
      type: OtpType.email,
      email: flow.email,
      token: code,
    );
    if (response.session == null) {
      throw const AuthException(
        'Verifikasi belum menghasilkan sesi. Coba lagi.',
      );
    }
    _syncSession();
  }

  Future<void> resetPassword(String password) {
    if (!validPassword(password)) {
      throw const AuthException(
        'Password minimal 6 karakter dan mengandung angka.',
      );
    }
    return _passwordRecovery.updatePassword(password);
  }

  Future<void> cancelPasswordReset() async {
    await _recovery?.clear();
  }

  Future<void> updatePassword(String password) async {
    if (!validPassword(password)) {
      throw const AuthException(
        'Password minimal 6 karakter dan mengandung angka.',
      );
    }
    await _auth.updateUser(UserAttributes(password: password));
  }

  Future<void> updateEmail(String email) async {
    if (!validEmail(email)) {
      throw const AuthException('Masukkan alamat email yang valid.');
    }
    await _auth.updateUser(UserAttributes(email: email.trim()));
  }

  Future<void> updateGender(String gender) async {
    await _auth.updateUser(UserAttributes(data: {'gender': gender}));
    _syncSession();
  }

  Future<void> loadProfile() async {
    final session = _client?.auth.currentSession;
    if (session == null || _savingName) return;
    final profile = ProfileStore.instance;
    final request = ++_profileRequest;
    profile.setLoadError(null);
    try {
      String? savedName;
      try {
        final data = await _api!.getMyProfile(session.accessToken);
        savedName = (data['nama'] as String?)?.trim();
      } on KainaraApiException catch (error) {
        if (error.statusCode != 404) rethrow;
      }
      if (request != _profileRequest || _savingName) return;
      if (savedName != null && savedName.isNotEmpty) {
        profile.update(name: savedName);
        return;
      }

      // Seed an empty profile only after authentication. An edited name wins.
      final signupName = session.user.userMetadata?['nama'];
      if (signupName is! String || signupName.trim().isEmpty) return;
      await _saveName(session, signupName.trim(), request);
    } catch (_) {
      if (request == _profileRequest) {
        profile.setLoadError('Profil gagal disinkronkan.');
      }
    }
  }

  Future<void> updateName(String name) async {
    if (_savingName) {
      throw const AuthException('Penyimpanan profil sedang berlangsung.');
    }
    final session = _auth.currentSession;
    if (session == null) throw const AuthException('Silakan masuk kembali.');
    await _saveName(session, name, ++_profileRequest);
  }

  Future<void> _saveName(Session session, String name, int request) async {
    _savingName = true;
    try {
      final data = await _api!.updateMyProfile(
        accessToken: session.accessToken,
        name: name,
      );
      if (request == _profileRequest && _userId == session.user.id) {
        ProfileStore.instance.update(name: data['nama'] as String);
        ProfileStore.instance.setLoadError(null);
      }
    } finally {
      if (request == _profileRequest) _savingName = false;
    }
  }

  Future<void> logoutOthers() async {
    if (!loggedIn) throw const AuthException('Silakan masuk kembali.');
    await _auth.signOut(scope: SignOutScope.others);
  }

  Future<void> logout() async {
    await _auth.signOut(scope: SignOutScope.local);
    _syncSession();
  }

  static String errorMessage(Object error) {
    if (error is KainaraApiException) return error.message;
    if (error is! AuthException) return 'Koneksi gagal. Silakan coba lagi.';
    return switch (error.code) {
      'invalid_credentials' => 'Email atau password salah.',
      'email_not_confirmed' => 'Konfirmasi email terlebih dahulu.',
      'otp_expired' => 'Kode salah atau sudah kedaluwarsa.',
      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'Terlalu banyak permintaan. Tunggu sebelum mencoba lagi.',
      'user_already_exists' || 'email_exists' => 'Email sudah digunakan.',
      'weak_password' => 'Password belum memenuhi ketentuan.',
      null when !isSupabaseConfigured => 'Konfigurasi Supabase belum tersedia.',
      _ => 'Permintaan akun gagal. Silakan coba lagi.',
    };
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}

enum OtpPurpose { register, reset }

class OtpFlow {
  const OtpFlow({required this.purpose, required this.email});
  final OtpPurpose purpose;
  final String email;
}
