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
  final String name;
  final String motifName;
  final String image;
  final String category; // Outer, Blazer, dll
  final String description;
  final String gender;
  final String style;

  const Outfit({
    this.name = 'Nama Outfit',
    this.motifName = '',
    required this.image,
    this.category = '',
    this.description = '',
    this.gender = 'Unisex',
    this.style = 'Kasual',
  });
}
