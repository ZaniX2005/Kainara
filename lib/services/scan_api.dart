import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/scan_record.dart';
import 'supabase_config.dart';

class ScanApi {
  ScanApi({http.Client? client, String url = backendBaseUrl})
    : _http = client ?? http.Client(),
      _base = url.replaceFirst(RegExp(r'/$'), '');
  final http.Client _http;
  final String _base;
  void close() => _http.close();

  Future<String> provider(ScanKind kind) async {
    final r = await _http
        .get(Uri.parse('$_base/api/ai/status'))
        .timeout(const Duration(seconds: 12));
    final data = r.statusCode == 200 ? jsonDecode(r.body)['data'] : null;
    final flag = kind == ScanKind.motif ? 'motif_vision' : 'skin_tone_vision';
    if (data is! Map ||
        data['enabled'] != true ||
        data[flag] != true ||
        !const ['gemini', 'openai'].contains(data['provider'])) {
      throw const ScanFailure('Layanan scan belum tersedia. Coba lagi nanti.');
    }
    return data['provider'] as String;
  }

  Future<ScanRecord> analyze({
    required ScanKind kind,
    required String provider,
    required Uint8List bytes,
    required String accessToken,
  }) async {
    if (accessToken.trim().isEmpty) {
      throw const ScanFailure('Silakan masuk kembali.');
    }
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw const ScanFailure('Pilih foto berukuran maksimal 5 MB.');
    }
    final skin = kind == ScanKind.skintone;
    final path = skin ? 'scan-skin-tone' : 'scan-motif';
    final request =
        http.MultipartRequest('POST', Uri.parse('$_base/api/ai/$path'))
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $accessToken'
          ..fields['consent_to_provider'] = provider
          ..files.add(
            http.MultipartFile.fromBytes('image', bytes, filename: 'scan.jpg'),
          );
    if (skin) request.fields['skin_area_only'] = 'true';
    final response = await _http
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 75));
    if (response.statusCode != 200) {
      throw ScanFailure(switch (response.statusCode) {
        400 => 'Periksa persetujuan dan pilih ulang foto.',
        502 => 'Respons AI tidak dapat dibaca. Silakan coba lagi.',
        503 => 'Layanan AI atau katalog belum tersedia. Coba lagi nanti.',
        504 => 'Analisis terlalu lama. Silakan coba lagi.',
        401 => 'Sesi berakhir. Silakan masuk lagi.',
        413 => 'Ukuran foto maksimal 5 MB.',
        415 => 'Gunakan foto JPEG, PNG, atau WebP.',
        429 => 'Batas pemindaian tercapai. Coba lagi nanti.',
        _ => 'Analisis belum berhasil. Coba lagi nanti.',
      });
    }
    return ScanRecord.fromAnalysis(
      kind,
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }
}

class ScanHistory {
  ScanHistory(this.client);
  final SupabaseClient client;
  static const _timeout = Duration(seconds: 15);
  static const _columns =
      'id,tipe,motif_id,hasil,created_at,motif:motifs(nama,gambar_url)';

  Future<void> save(String owner, ScanRecord record) async {
    try {
      await client
          .from('scan_logs')
          .insert(record.toRow(owner))
          .timeout(_timeout);
    } on PostgrestException catch (e) {
      // A previous insert may have succeeded just before the client timed out.
      if (e.code != '23505') rethrow;
      final exists = await client
          .from('scan_logs')
          .select('id')
          .eq('user_id', owner)
          .eq('id', record.id)
          .maybeSingle()
          .timeout(_timeout);
      if (exists == null) rethrow;
    }
  }

  Future<List<ScanRecord>> load(String owner) async {
    const size = 100;
    final records = <String, ScanRecord>{};
    for (int offset = 0; ; offset += size) {
      final page = await client
          .from('scan_logs')
          .select(_columns)
          .eq('user_id', owner)
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(offset, offset + size - 1)
          .timeout(_timeout);
      for (final row in page) {
        final record = ScanRecord.fromRow(row);
        records[record.id] = record;
      }
      if (page.length < size) return records.values.toList();
    }
  }
}
