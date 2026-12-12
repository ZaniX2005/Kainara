# Mengelola katalog KaiNara

Buka [panel admin](https://kainara-web.vercel.app/admin) dengan akun pengelola.

1. Di menu motif, isi nama, asal daerah, deskripsi dan foto. Simpan sebagai terbit agar motif terlihat di aplikasi.
2. Di menu outfit, isi nama, kategori, warna utama, deskripsi dan foto. Pilih motif yang cocok sebelum menyimpan. Satu outfit dapat terkait dengan beberapa motif.
3. Buka Beranda di aplikasi dan tarik layar ke bawah untuk memuat ulang. Periksa tab Motif Tapis dan Rekomendasi Outfit. Ikon kisi di kolom pencarian membuka daftar lengkap.
4. Buka detail motif. Hanya outfit terbit yang dipasangkan dengan motif itu yang muncul di bagian rekomendasi. Outfit terbit tanpa pasangan tetap muncul di tab umum.
5. Untuk menyembunyikan item, ubah status publikasinya dan muat ulang daftar di HP. Hindari menghapus item hanya untuk menguji tampilan.

## Sumber data

Flutter membaca motif dari Flask melalui `/api/motifs` dan `/api/motifs/<id>`. Daftar outfit dibaca melalui klien Supabase aplikasi dari `outfits` dengan filter `is_published = true`. Relasi diambil dari `outfit_motif(motif_id)`. Kedua aplikasi harus memakai proyek Supabase yang sama. Pengelolaan dan unggahan tetap di panel web.

Ketika foto outfit belum tersedia, kartu beranda memakai foto atasan atau ikon pakaian. Filter kategori dan warna mengikuti data terbit. Favorit menggunakan ID sehingga perubahan foto tidak mengubah identitas item. Perubahan tampil setelah pemuatan ulang, tanpa instalasi ulang untuk setiap perubahan konten.

## Pengujian dengan akun admin

Gunakan entri uji di lingkungan yang diizinkan. Buat outfit draf, pastikan tidak muncul, lalu terbitkan dan pasangkan dengan satu motif. Periksa detail motif yang dipilih dan satu motif lain. Ubah foto atau judul, muat ulang, lalu sembunyikan lagi. Periksa bahwa daftar, favorit, dan rekomendasi mengikuti status terbaru setelah dimuat ulang.

## Mengatur halaman Outfit Utama

Buka **Outfit** di panel admin, lalu tambahkan atau edit satu outfit. Isi nama, kategori, warna dan foto seperti biasa. Di kolom **Deskripsi dan Saran Padu Padan**, masukkan satu item per baris. Contoh yang dapat disalin:

```text
Padu padan untuk acara keluarga.
Atasan: Baju Tapis Wanita | Berbahan katun tenun
Bawahan: Celana Kulot Wanita | Slim Straight Cream
Aksesori: Selendang
Aksesori: Arloji Gold
Aksesori: Loafers
Aksesori: Clutch Bag
```

- Setiap baris mengikuti pola `Atasan: Nama | Keterangan | URL foto`. Gunakan pola yang sama untuk Bawahan dan Aksesori. Sediakan satu atasan, satu bawahan dan sebanyak mungkin aksesori yang diperlukan. Jika ada dua baris atasan atau bawahan, baris terakhir dipakai.
- Untuk foto khusus gunakan tautan gambar HTTPS publik, misalnya `Bawahan: Rok Tapis | Motif Siger | https://example.org/rok.jpg`. Ganti alamat contoh dengan alamat foto asli. Jika tak ada keterangan, gunakan dua pemisah seperti pada `Aksesori: Tas || https://example.org/tas.jpg`. Jangan masukkan tautan dengan token privat.
- Foto atasan khusus didahulukan di kartu atasan. Jika tidak diisi, kartu itu menggunakan foto utama outfit. Foto di kisi rekomendasi mengutamakan foto utama. Foto yang belum tersedia dapat memakai ilustrasi dari desain. Ketuk foto komponen untuk melihat keterangan. Aksesori tanpa foto atau ilustrasi yang cocok memakai ikon.
- Tanpa baris khusus, nama seperti `Kebaya + Rok Tapis` dipisahkan menjadi dua bagian. Nama tunggal menjadi atasan dengan contoh bawahan Kain Tapis. Tanpa baris aksesori, aplikasi memakai empat contoh dari desain. Satu baris aksesori saja sudah mengganti seluruh daftar contoh.
- Paragraf biasa tetap digunakan sebagai deskripsi. Baris khusus tersimpan sebagai teks di kolom yang sama dan dapat terlihat apa adanya pada klien lain.
- Simpan dan terbitkan, lalu tarik halaman detail ke bawah untuk memuat ulang. Bagian rekomendasi lain mengambil outfit terbit selain outfit yang sedang dibuka.

[Pratinjau Flutter dengan data contoh](docs/outfit-preview.png)
