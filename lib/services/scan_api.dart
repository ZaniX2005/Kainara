import 'package:flutter/foundation.dart' show visibleForTesting;

import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/scan_record.dart';
import 'supabase_config.dart';

class ScanLimit extends ScanFailure {
  final String reason;
  final int? seconds;
  ScanLimit(this.reason, this.seconds)
    : super(
        seconds == null
            ? '$reason Coba lagi nanti.'
            : '$reason Coba lagi setelah ${waitText(seconds)}.',
      );

  static String waitText(int seconds) {
    if (seconds < 60) return '$seconds detik';
    if (seconds < 3600) return '${(seconds / 60).ceil()} menit';
    return '${(seconds / 3600).ceil()} jam';
  }

  factory ScanLimit.fromResponse(http.Response response) {
    Object? code;
    bool daily = false;
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Map) {
        code = body['code'];
        daily = body['scope'] == 'daily';
      }
    } on FormatException {
      // Proxies may return HTML instead of a JSON error.
    }
    final reason = switch (code) {
      'provider_quota_exceeded' when daily => 'Kuota harian Gemini tercapai. Kuota diperbarui tengah malam waktu Pasifik.',
      'provider_quota_exceeded' => 'Kuota layanan Gemini tercapai. Ini berlaku untuk layanan AI, bukan jumlah foto kamu.',
      'ai_request_quota_exceeded' => 'Batas permintaan AI akun kamu tercapai. Scan motif dan skintone berbagi batas ini.',
      _ => 'Server sedang membatasi permintaan.',
    };
    final delay = int.tryParse(response.headers['retry-after'] ?? '');
    return ScanLimit(
      reason,
      delay != null && delay > 0 && delay <= 90000 ? delay : null,
    );
  }
}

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
    if (r.statusCode == 429) throw ScanLimit.fromResponse(r);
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
    if (!safeApiUri(Uri.tryParse(_base))) {
      throw const ScanFailure('Alamat layanan tidak aman.');
    }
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
    if (skin) {
      request.fields['skin_area_only'] = 'true';
      request.fields['match_skin_palette'] = 'true';
    }
    final response = await _http
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 75));
    if (response.statusCode == 429) throw ScanLimit.fromResponse(response);
    if (response.statusCode != 200) {
      throw ScanFailure(switch (response.statusCode) {
        400 => 'Periksa persetujuan dan pilih ulang foto.',
        502 => 'Respons AI tidak dapat dibaca. Silakan coba lagi.',
        503 => 'Layanan AI atau katalog belum tersedia. Coba lagi nanti.',
        504 => 'Analisis terlalu lama. Silakan coba lagi.',
        401 => 'Sesi berakhir. Silakan masuk lagi.',
        413 => 'Ukuran foto maksimal 5 MB.',
        415 => 'Gunakan foto JPEG, PNG, atau WebP.',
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
      'id,tipe,motif_id,skintone_id,hasil,created_at,motif:motifs(nama,gambar_url),tone:skintones(nama,hex_color)';

  Future<List<SkinChoice>> palette() async {
    final rows = await client
        .from('skintones')
        .select('id,nama,hex_color')
        .order('nama')
        .timeout(_timeout);
    return SkinChoice.palette(rows);
  }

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

class SkinProfile {
  SkinProfile(this.client) : _account = (() => client.auth.currentUser?.id);
  @visibleForTesting
  SkinProfile.test(this.client, this._account);
  final SupabaseClient client;
  final String? Function() _account;
  static const _timeout = Duration(seconds: 12);
  static const field = 'skintone_terakhir';

  void _check(String owner) {
    if (owner.isEmpty || _account() != owner) {
      throw const ScanFailure('Sesi berubah. Silakan masuk kembali.');
    }
  }

  Future<String?> read(String owner) async {
    _check(owner);
    final row = await client
        .from('profiles')
        .select(field)
        .eq('id', owner)
        .single()
        .timeout(_timeout);
    _check(owner);
    if (!row.containsKey(field)) {
      throw const ScanFailure('Profil belum tersedia.');
    }
    return row[field] as String?;
  }

  Future<void> save(String owner, String id) async {
    if (id.isEmpty) throw const ScanFailure('Pilih warna terlebih dahulu.');
    final previous = await read(owner);
    if (previous == id) return;
    _check(owner);
    final query = client.from('profiles').update({field: id}).eq('id', owner);
    final guarded = previous == null
        ? query.isFilter(field, null)
        : query.eq(field, previous);
    await guarded.timeout(_timeout);
    if (await read(owner) != id) {
      throw const ScanFailure('Pilihan belum terverifikasi di profil.');
    }
  }
}
