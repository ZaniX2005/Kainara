import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'supabase_config.dart';

/// Keeps recovery credentials out of the SDK's persisted sign-in session.
class PasswordRecovery {
  PasswordRecovery({
    http.Client? client,
    String url = supabaseUrl,
    String publishableKey = supabasePublishableKey,
  }) : _client = client ?? http.Client(),
       _url = url,
       _publishableKey = publishableKey;

  final http.Client _client;
  final String _url;
  final String _publishableKey;
  String? _token;

  bool get verified => _token != null;

  Future<void> request(String email) async {
    await _request('POST', '/recover', {'email': email});
  }

  Future<void> verify(String email, String code) async {
    final response = await _request('POST', '/verify', {
      'email': email,
      'token': code,
      'type': 'recovery',
    });
    final token = response['access_token'];
    if (token is! String || token.isEmpty) {
      throw const AuthException('Verifikasi belum menghasilkan sesi.');
    }
    _token = token;
  }

  Future<void> updatePassword(String password) async {
    final token = _token;
    if (token == null) throw const AuthException('Verifikasi kode dahulu.');
    await _request('PUT', '/user', {'password': password}, token: token);
    await clear();
  }

  Future<void> clear() async {
    final token = _token;
    _token = null;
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
    final base = _url.endsWith('/') ? _url.substring(0, _url.length - 1) : _url;
    final request = http.Request(method, Uri.parse('$base/auth/v1$path'))
      ..headers.addAll({
        'apikey': _publishableKey,
        'Authorization': 'Bearer ${token ?? _publishableKey}',
        'Content-Type': 'application/json',
        'X-Supabase-Api-Version': '2024-01-01',
      });
    if (body != null) request.body = jsonEncode(body);
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 15));
    Map<String, dynamic> json = const {};
    if (response.bodyBytes.isNotEmpty) {
      try {
        final value = jsonDecode(utf8.decode(response.bodyBytes));
        if (value is Map<String, dynamic>) json = value;
      } on FormatException {
        // API errors can also come from a proxy without a JSON response.
      }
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
