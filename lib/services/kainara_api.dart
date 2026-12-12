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
    final http.Response response;
    if (method == 'GET') {
      response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
    } else if (method == 'PUT') {
      response = await _client
          .put(uri, headers: headers, body: jsonEncode(payload))
          .timeout(const Duration(seconds: 15));
    } else {
      throw ArgumentError.value(method, 'method', 'Unsupported HTTP method');
    }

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
      String? message;
      try {
        final value = _decode(utf8.decode(response.bodyBytes))['message'];
        if (value is String) message = value;
      } on FormatException {
        // Reverse proxies can respond with HTML during an outage.
      }
      throw KainaraApiException(
        response.statusCode,
        message ?? 'Permintaan ke server gagal',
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
