import 'package:flutter_test/flutter_test.dart';
import 'package:kainara/models/motif.dart';

void main() {
  test('Admin supplies separate clothes, photos and accessories without leaking markup into cards', () {
    final outfit = Outfit.fromApi({
      'id': 'x',
      'nama': 'Koleksi Baru',
      'gambar_url': 'https://example.test/main.jpg',
      'deskripsi': 'Untuk acara sore.\nAtasan: Blus | Katun | https://example.test/a.jpg\nBawahan: Rok | Tapis | https://example.test/b.jpg\nAksesori: Tas | Kulit | https://example.test/c.jpg\nAksesori: Gelang',
    });
    expect(outfit.description, 'Untuk acara sore.');
    expect(outfit.details.top.name, 'Blus');
    expect(outfit.details.top.image, endsWith('/a.jpg'));
    expect(outfit.details.bottom.image, endsWith('/b.jpg'));
    expect(outfit.details.accessories.map((p) => p.name), ['Tas', 'Gelang']);
    expect(outfit.details.accessories.first.note, 'Kulit');
    expect(outfit.details.accessories.first.image, endsWith('/c.jpg'));
    expect(outfit.favoriteKey, isNot(outfit.bottomFavoriteKey));
  });
  test('Existing outfits retain the admin image and text', () {
    final outfit = Outfit.fromApi({
      'id': 'y',
      'nama': 'Kebaya + Rok',
      'deskripsi': 'Bahan: katun',
      'gambar_url': 'https://example.test/set.jpg',
    });
    expect(outfit.details.top.image, outfit.image);
    expect(outfit.details.top.name, 'Kebaya');
    expect(outfit.details.bottom.name, 'Rok');
    expect(outfit.details.bottom.note, 'Bahan: katun');
    expect(outfit.details.accessories.length, 4);
  });
}
