/// Optional lines in the existing admin description field.
/// Ordinary paragraphs remain readable in the catalog and in shared text.
class OutfitPiece {
  const OutfitPiece(this.name, this.note, this.image);

  final String name;
  final String note;
  final String image;

  bool get illustration => image.startsWith('assets/');
}

class OutfitDetails {
  const OutfitDetails(this.summary, this.top, this.bottom, this.accessories);
  final String summary;
  final OutfitPiece top;
  final OutfitPiece bottom;
  final List<OutfitPiece> accessories;

  static const defaults = [
    OutfitPiece('Selendang', '', 'assets/images/outfit/look-selendang.jpg'),
    OutfitPiece('Arloji Gold', '', 'assets/images/outfit/look-arloji.jpg'),
    OutfitPiece('Loafers', '', 'assets/images/outfit/look-loafers.jpg'),
    OutfitPiece('Clutch Bag', '', 'assets/images/outfit/look-clutch.jpg'),
  ];

  static String _photo(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return '';
    }
    return value;
  }

  factory OutfitDetails.parse({
    required String name,
    required String description,
    required String image,
    required String category,
    required String color,
  }) {
    final paragraphs = <String>[];
    final accessories = <OutfitPiece>[];
    OutfitPiece? top, bottom;
    for (final line in description.split('\n')) {
      final colon = line.indexOf(':');
      final key = colon < 0
          ? ''
          : line.substring(0, colon).trim().toLowerCase();
      if (!const {'atasan', 'bawahan', 'aksesori'}.contains(key)) {
        paragraphs.add(line);
        continue;
      }
      final parts = line
          .substring(colon + 1)
          .split('|')
          .map((s) => s.trim())
          .toList();
      if (parts.first.isEmpty || parts.length > 3) {
        paragraphs.add(line);
        continue;
      }
      final photo = parts.length == 3 ? _photo(parts.last) : '';
      final note = parts.length > 1 ? parts[1] : '';
      if (key == 'aksesori') {
        final match = defaults
            .where((p) => p.name.toLowerCase() == parts.first.toLowerCase())
            .firstOrNull;
        accessories.add(
          OutfitPiece(
            parts.first,
            note,
            photo.isNotEmpty ? photo : match?.image ?? '',
          ),
        );
      } else if (key == 'atasan') {
        top = OutfitPiece(parts.first, note, photo);
      } else {
        bottom = OutfitPiece(parts.first, note, photo);
      }
    }
    final summary = paragraphs.join('\n').trim();
    final names = name.split(' + ');
    final subtitle = [category, color].where((s) => s.isNotEmpty).join(' · ');
    return OutfitDetails(
      summary,
      OutfitPiece(
        top?.name ?? names.first,
        top?.note ?? subtitle,
        top != null && top.image.isNotEmpty
            ? top.image
            : image.isNotEmpty
            ? image
            : 'assets/images/outfit/look-atasan.jpg',
      ),
      OutfitPiece(
        bottom?.name ??
            (names.length > 1 ? names.skip(1).join(' + ') : 'Kain Tapis'),
        bottom?.note ?? (summary.isNotEmpty ? summary : subtitle),
        bottom != null && bottom.image.isNotEmpty
            ? bottom.image
            : 'assets/images/outfit/look-bawahan.jpg',
      ),
      accessories.isEmpty ? defaults : List.unmodifiable(accessories),
    );
  }
}
