import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'supabase_config.dart';

/// Keeps recovery credentials out of the SDK's persisted sign-in session.
class PasswordRecovery {
  PasswordRecovery({
    http.Client? client,
    this.url = supabaseUrl,
    this.publishableKey = supabasePublishableKey,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String url;
  final String publishableKey;
  String? _token;
  int _generation = 0;
  bool _updating = false;

  int _invalidate() {
    _token = null;
    return ++_generation;
  }

  bool get verified => _token != null;

  Future<void> request(String email) async {
    _invalidate();
    await _request('POST', '/recover', {'email': email});
  }

  Future<void> verify(String email, String code) async {
    final generation = _invalidate();
    final response = await _request('POST', '/verify', {
      'email': email,
      'token': code,
      'type': 'recovery',
    });
    final token = response['access_token'];
    if (token is! String || token.trim().isEmpty) {
      throw const AuthException('Verifikasi belum menghasilkan sesi.');
    }
    if (generation != _generation) {
      throw const AuthException('Verifikasi telah dibatalkan.');
    }
    _token = token;
  }

  Future<void> updatePassword(String password) async {
    final token = _token;
    if (token == null) throw const AuthException('Verifikasi kode dahulu.');
    if (_updating) throw const AuthException('Pembaruan sedang berlangsung.');
    _updating = true;
    final generation = _generation;
    try {
      final result = await _request('PUT', '/user', {
        'password': password,
      }, token: token);
      if (generation != _generation) {
        throw const AuthException('Sesi sudah berubah.');
      }
      final id = result['id'];
      if (id is! String || id.trim().isEmpty) {
        throw const AuthException('Respons pembaruan tidak valid.');
      }
      await clear();
    } on AuthException catch (error) {
      if (generation == _generation &&
          (error.statusCode == '401' || error.statusCode == '403')) {
        _invalidate();
      }
      rethrow;
    } finally {
      _updating = false;
    }
  }

  Future<void> clear() async {
    final token = _token;
    _invalidate();
    if (token == null) return;
    try {
      await _request('POST', '/logout?scope=local', null, token: token);
    } catch (_) {
      // The recovery token has already been removed from memory.
    }
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path,
    Map<String, String>? body, {
    String? token,
  }) async {
    final base = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
    final uri = Uri.parse('$base/auth/v1$path');
    if (!safeApiUri(uri)) {
      throw const AuthException('Alamat layanan tidak aman.');
    }
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll({
        'apikey': publishableKey,
        'Authorization': 'Bearer ${token ?? publishableKey}',
        'Content-Type': 'application/json',
        'X-Supabase-Api-Version': '2024-01-01',
      });
    if (body != null) request.body = jsonEncode(body);
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 15));
    Map<String, dynamic> json = const {};
    bool validBody = response.bodyBytes.isEmpty;
    if (response.bodyBytes.isNotEmpty) {
      try {
        final value = jsonDecode(utf8.decode(response.bodyBytes));
        if (value is Map<String, dynamic>) {
          json = value;
          validBody = true;
        }
      } on FormatException {
        // API errors can also come from a proxy without a JSON response.
      }
    }
    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        path == '/recover' &&
        !validBody) {
      throw const AuthException('Respons layanan pemulihan tidak valid.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final code = json['code'] ?? json['error_code'];
      throw AuthException(
        'Permintaan pemulihan akun gagal.',
        statusCode: response.statusCode.toString(),
        code: code is String ? code : null,
      );
    }
    return json;
  }
}
