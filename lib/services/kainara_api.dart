import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:http/http.dart' as http;

import 'supabase_config.dart';

/// Client for the public KAINARA Flask API.
///
/// Profile requests require the current Supabase access token so the backend
/// can validate the user and apply database row-level security.
class KainaraApi {
  KainaraApi({http.Client? client}) : _client = client ?? http.Client();

  static final instance = KainaraApi();
  final http.Client _client;

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = backendBaseUrl.endsWith('/')
        ? backendBaseUrl.substring(0, backendBaseUrl.length - 1)
        : backendBaseUrl;
    return Uri.parse('$base$path').replace(queryParameters: query);
  }

  Future<List<Map<String, dynamic>>> getMotifs() async {
    final body = await _get('/api/motifs');
    return _asMapList(body['data']);
  }

  Future<Map<String, dynamic>> getMotif(String id) async {
    final body = await _get('/api/motifs/${Uri.encodeComponent(id)}');
    return _asMap(body['data']);
  }

  Future<List<Map<String, dynamic>>> searchMotifs(String name) async {
    final body = await _get('/api/motifs/search', query: {'name': name});
    return _asMapList(body['data']);
  }

  Future<Map<String, dynamic>> getMyProfile(String accessToken) async {
    final body = await _get('/api/profile/me', accessToken: accessToken);
    return _asMap(body['data']);
  }

  Future<Map<String, dynamic>> updateMyProfile({
    required String accessToken,
    required String name,
  }) async {
    final body = await _request(
      'PUT',
      '/api/profile/me',
      accessToken: accessToken,
      payload: {'nama': name},
    );
    return _asMap(body['data']);
  }

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, String>? query,
    String? accessToken,
  }) => _request('GET', path, query: query, accessToken: accessToken);

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? query,
    String? accessToken,
    Map<String, dynamic>? payload,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (payload != null) headers['Content-Type'] = 'application/json';
    if (accessToken != null && accessToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $accessToken';
    }

    final uri = _uri(path, query);
    if (!safeApiUri(uri)) {
      throw const KainaraApiException(0, 'Alamat layanan tidak aman.');
    }
    if (accessToken != null && accessToken.trim().isEmpty) {
      throw const KainaraApiException(401, 'Silakan masuk kembali.');
    }
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll(headers);
    if (payload != null) request.bodyBytes = utf8.encode(jsonEncode(payload));
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 15));

    if (kDebugMode) {
      // Never log URLs, identifiers, headers or response bodies.
      final route = switch (path) {
        '/api/profile/me' => 'profile',
        '/api/motifs' => 'catalog',
        '/api/motifs/search' => 'search',
        _ => 'detail',
      };
      debugPrint('KaiNara HTTP $method $route ${response.statusCode}');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw KainaraApiException(
        response.statusCode,
        switch (response.statusCode) {
          401 => 'Sesi berakhir. Silakan masuk kembali.',
          403 => 'Akses ditolak.',
          404 => 'Data tidak ditemukan.',
          429 => 'Terlalu banyak permintaan. Coba lagi nanti.',
          _ => 'Permintaan ke server gagal.',
        },
      );
    }
    return _decode(utf8.decode(response.bodyBytes));
  }

  Map<String, dynamic> _decode(String source) {
    if (source.isEmpty) return const {};
    final value = jsonDecode(source);
    if (value is Map<String, dynamic>) return value;
    throw const FormatException('Respons server bukan objek JSON');
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    throw const FormatException('Data server tidak sesuai format objek');
  }

  List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is List) {
      return value.map(_asMap).toList(growable: false);
    }
    throw const FormatException('Data server tidak sesuai format daftar');
  }

  void close() => _client.close();
}

class KainaraApiException implements Exception {
  const KainaraApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'KainaraApiException($statusCode): $message';
}
