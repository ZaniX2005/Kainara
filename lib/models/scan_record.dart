import 'package:uuid/uuid.dart';

enum ScanKind { motif, skintone }

class ScanFailure implements Exception {
  const ScanFailure(this.message);
  final String message;
}

class SkinChoice {
  final String id, name;
  final int color;
  const SkinChoice(this.id, this.name, this.color);

  static List<SkinChoice> palette(List<Map<String, dynamic>> rows) {
    final options = <SkinChoice>[];
    for (final row in rows) {
      final id = row['id'], name = row['nama'], hex = row['hex_color'];
      if (id is String &&
          id.isNotEmpty &&
          name is String &&
          name.trim().isNotEmpty &&
          hex is String &&
          RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(hex)) {
        options.add(
          SkinChoice(
            id,
            name.trim(),
            0xff000000 | int.parse(hex.substring(1), radix: 16),
          ),
        );
      }
    }
    return options;
  }
}

class ScanRecord {
  const ScanRecord({
    required this.id,
    required this.kind,
    required this.name,
    required this.detail,
    required this.note,
    required this.colors,
    this.motifId,
    this.skinId,
    this.skinLabel = '',
    this.image = '',
    this.createdAt,
    this.recommendations = const {},
  });
  final String id, name, detail, note, image;
  final String? motifId, skinId;
  final String skinLabel;

  final DateTime? createdAt;
  final ScanKind kind;
  final List<String> colors;
  final Map<String, String> recommendations;

  static String _text(dynamic v) => v is String ? v.trim() : '';
  static List<String> _strings(dynamic v) => v is List
      ? v.whereType<String>().where((e) => e.trim().isNotEmpty).take(8).toList()
      : [];
  static Map<String, String> _motifs(dynamic v) => {
    if (v is List)
      for (final item in v.whereType<Map>())
        if (_text(item['id']).isNotEmpty && _text(item['nama']).isNotEmpty)
          _text(item['id']): _text(item['nama']),
  };

  factory ScanRecord.fromAnalysis(ScanKind kind, Map<String, dynamic> data) {
    if (data['status'] != 'success') {
      throw const ScanFailure('Analisis gagal. Silakan coba lagi.');
    }
    final id = const Uuid().v4();
    if (kind == ScanKind.motif) {
      final reason = switch (data['classification_status']) {
        'non_tapis' || 'irrelevant' =>
          'Kain Tapis belum terdeteksi. Ambil foto permukaan kain saja.',
        'ambiguous' || 'unknown' => 'Motif belum bisa dibedakan. Foto satu pola lengkap beserta tepi sulamannya.',
        'needs_retake' => 'Foto kurang jelas. Ratakan kain dan fokuskan kamera tanpa pantulan cahaya.',
        _ => null,
      };
      if (reason != null) throw ScanFailure(reason);
      if (data['uncertainty'] == 'high') {
        throw const ScanFailure(
          'Hasil motif masih meragukan. Coba foto pola dari jarak berbeda.',
        );
      }
      final motif = data['motif'];
      if (data['classification_status'] != 'identified' ||
          data['image_quality'] != 'clear' ||
          motif is! Map ||
          _text(motif['id']).isEmpty ||
          _text(motif['nama']).isEmpty) {
        throw const ScanFailure(
          'Motif belum dikenali. Foto ulang kain Tapis dengan pola yang terlihat jelas.',
        );
      }
      return ScanRecord(
        id: id,
        kind: kind,
        motifId: _text(motif['id']),
        name: _text(motif['nama']),
        detail: _text(motif['daerah_asal']),
        note: _strings(data['visual_characteristics']).join(' · '),
        colors: _strings(data['dominant_colors']),
      );
    }
    if (data['analysis_status'] == 'no_skin') {
      throw const ScanFailure(
        'Area kulit belum terdeteksi. Foto bagian dalam lengan tanpa wajah.',
      );
    }
    final advice = switch (data['lighting_quality']) {
      'underexposed' =>
        'Foto terlalu gelap. Dekati jendela dan hindari bayangan.',
      'overexposed' =>
        'Foto terlalu terang. Hindari sinar langsung dan matikan lampu kilat.',
      'color_cast' =>
        'Warna cahaya memengaruhi foto. Gunakan cahaya alami tanpa filter.',
      _ => null,
    };
    if (advice != null) throw ScanFailure(advice);
    if (data['uncertainty'] == 'high') {
      throw const ScanFailure(
        'Perkiraan belum meyakinkan. Foto ulang lengan dengan cahaya alami yang merata.',
      );
    }
    final name = switch (data['skin_tone_category']) {
      'light' => 'Cerah',
      'medium' => 'Sedang',
      'deep' => 'Gelap',
      _ => '',
    };
    if (data['analysis_status'] != 'analyzed' ||
        data['image_quality'] != 'acceptable' ||
        data['category_definitions_validated'] != true ||
        name.isEmpty) {
      throw const ScanFailure(
        'Warna kulit belum dapat diperkirakan. Gunakan foto area kulit tanpa wajah dengan pencahayaan alami.',
      );
    }
    final match = data['matched_skintone'];
    final options = SkinChoice.palette([
      if (match is Map<String, dynamic>) match,
    ]);
    if (options.length != 1 ||
        data['lighting_quality'] != 'neutral' ||
        !const ['low', 'medium'].contains(data['uncertainty'])) {
      throw const ScanFailure(
        'Warna belum dapat dicocokkan. Foto ulang lengan dalam cahaya alami. Profil tidak berubah.',
      );
    }
    final tone = options.single;
    return ScanRecord(
      id: id,
      kind: kind,
      name: tone.name,
      skinId: tone.id,
      detail: _text(data['estimated_skin_color']),
      note: _text(data['recommendation_explanation']),
      colors: _strings(data['recommended_tapis_colors']),
      recommendations: _motifs(data['recommended_tapis_motifs']),
    );
  }

  Map<String, dynamic> toRow(String userId) => {
    'id': id,
    'user_id': userId,
    'tipe': kind.name,
    if (motifId != null) 'motif_id': motifId,
    if (kind == ScanKind.skintone && skinId != null) 'skintone_id': skinId,
    'hasil': {
      if (kind == ScanKind.skintone && skinLabel.isNotEmpty)
        'warna_pilihan': skinLabel,
      'nama': name,
      'detail': detail,
      'catatan': note,
      'warna': colors,
      if (recommendations.isNotEmpty)
        'rekomendasi': [
          for (final e in recommendations.entries)
            {'id': e.key, 'nama': e.value},
        ],
    },
  };

  factory ScanRecord.fromRow(Map<String, dynamic> row) {
    final kind = ScanKind.values.byName(row['tipe'] as String);
    final raw = row['hasil'];
    final result = raw is Map ? raw : const {};
    final m = row['motif'];
    final motif = m is Map ? m : const {};
    final name = _text(result['nama']);
    final url = Uri.tryParse(_text(motif['gambar_url']));
    return ScanRecord(
      id: row['id'] as String,
      kind: kind,
      createdAt: DateTime.tryParse(_text(row['created_at']))?.toLocal(),
      motifId: row['motif_id'] as String?,
      skinId: row['skintone_id'] as String?,
      skinLabel: _text(result['warna_pilihan']),
      name: name.isNotEmpty
          ? name
          : _text(motif['nama']).isNotEmpty
          ? _text(motif['nama'])
          : kind == ScanKind.motif
          ? 'Motif Tapis'
          : 'Warna kulit',
      detail: _text(result['detail']),
      note: _text(result['catatan']),
      image: url != null && url.scheme == 'https' && url.host.isNotEmpty
          ? url.toString()
          : '',
      colors: _strings(result['warna']),
      recommendations: _motifs(result['rekomendasi']),
    );
  }

  bool matches(String query) => [
    name,
    detail,
    note,
    skinLabel,
    ...colors,
    ...recommendations.values,
  ].join(' ').toLowerCase().contains(query.trim().toLowerCase());
}
