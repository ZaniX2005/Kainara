import 'outfit_details.dart';

class Motif {
  final String id;
  final String name;
  final String subtitle;
  final String region;
  final String origin;
  final String summary; // teks pendek di kartu
  final String description;
  final String image;
  final String headerImage;
  final bool isPopular;
  final String usage;
  final List<String> care;

  factory Motif.fromApi(Map<String, dynamic> data) {
    String text(String key) {
      final value = data[key];
      return value is String ? value.trim() : '';
    }

    final id = text('id');
    final name = text('nama');
    if (id.isEmpty || name.isEmpty) {
      throw const FormatException('Data motif harus memiliki ID dan nama.');
    }
    final description = text('deskripsi');
    final region = text('daerah_asal');
    final image = text('gambar_url');
    final care = data['perawatan'];
    return Motif(
      id: id,
      name: name,
      subtitle: region,
      region: region,
      origin: region,
      summary: description,
      description: [
        description,
        if (text('sejarah').isNotEmpty) text('sejarah'),
        if (text('makna_filosofi').isNotEmpty) text('makna_filosofi'),
      ].where((text) => text.isNotEmpty).join('\n\n'),
      image: image,
      headerImage: image,
      isPopular: data['is_popular'] == true,
      usage: text('penggunaan'),
      care: switch (care) {
        List<dynamic> items => items.whereType<String>().toList(
          growable: false,
        ),
        String text when text.trim().isNotEmpty => [text.trim()],
        _ => const [],
      },
    );
  }

  const Motif({
    required this.id,
    required this.name,
    this.subtitle = '',
    required this.region,
    required this.origin,
    this.summary = '',
    required this.description,
    required this.image,
    required this.headerImage,
    this.isPopular = false,
    this.usage = '',
    this.care = const [],
  });
}

class Outfit {
  final String id;
  final String name;
  final String image;
  final String category;
  final String _rawDescription;
  String get description => details.summary;
  late final OutfitDetails details = OutfitDetails.parse(
    name: name,
    description: _rawDescription,
    image: image,
    category: category,
    color: color,
  );
  final String color;
  final Set<String> motifIds;

  String get favoriteKey => 'outfit:$id';
  String get bottomFavoriteKey => 'outfit-bottom:$id';
  String get location =>
      Uri(path: '/outfit-pick', queryParameters: {'id': id}).toString();

  Outfit({
    required this.id,
    required this.name,
    this.image = '',
    this.category = '',
    String description = '',
    this.color = '',
    this.motifIds = const {},
  }) : _rawDescription = description;

  factory Outfit.fromApi(Map<String, dynamic> row) {
    String text(String key) => (row[key] as String?)?.trim() ?? '';
    final id = text('id');
    final name = text('nama');
    if (id.isEmpty || name.isEmpty) {
      throw const FormatException('Outfit perlu ID dan nama.');
    }
    final category = text('kategori');
    final url = Uri.tryParse(text('gambar_url'));
    return Outfit(
      id: id,
      name: name,
      description: text('deskripsi'),
      color: text('warna_utama'),
      motifIds: {
        for (final link in row['outfit_motif'] as List? ?? const [])
          if (link['motif_id'] is String) link['motif_id'] as String,
      },
      category: category.isEmpty
          ? ''
          : category[0].toUpperCase() + category.substring(1),
      image: url != null && url.scheme == 'https' && url.host.isNotEmpty
          ? url.toString()
          : '',
    );
  }
}
