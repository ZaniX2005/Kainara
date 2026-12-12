# Mengelola katalog KaiNara

Buka [panel admin](https://kainara-web.vercel.app/admin) dengan akun pengelola.

1. Di menu motif, isi nama, asal daerah, deskripsi dan foto. Simpan sebagai terbit agar motif terlihat di aplikasi.
2. Di menu outfit, isi nama, kategori, warna utama, deskripsi dan foto. Pilih motif yang cocok sebelum menyimpan. Satu outfit dapat terkait dengan beberapa motif.
3. Buka Beranda di aplikasi dan tarik layar ke bawah untuk memuat ulang. Periksa tab Motif Tapis dan Rekomendasi Outfit. Ikon kisi di kolom pencarian membuka daftar lengkap.
4. Buka detail motif. Hanya outfit terbit yang dipasangkan dengan motif itu yang muncul di bagian rekomendasi. Outfit terbit tanpa pasangan tetap muncul di tab umum.
5. Untuk menyembunyikan item, ubah status publikasinya dan muat ulang daftar di HP. Hindari menghapus item hanya untuk menguji tampilan.

## Sumber data

Flutter membaca motif dari Flask melalui `/api/motifs` dan `/api/motifs/<id>`. Daftar outfit dibaca melalui klien Supabase aplikasi dari `outfits` dengan filter `is_published = true`. Relasi diambil dari `outfit_motif(motif_id)`. Kedua aplikasi harus memakai proyek Supabase yang sama. Pengelolaan dan unggahan tetap di panel web.

Ketika foto outfit belum tersedia, kartu memakai ikon pakaian. Filter kategori dan warna mengikuti data terbit. Favorit menggunakan ID sehingga perubahan foto tidak mengubah identitas item. Perubahan tampil setelah pemuatan ulang, tanpa instalasi ulang untuk setiap perubahan konten.

## Pengujian dengan akun admin

Gunakan entri uji di lingkungan yang diizinkan. Buat outfit draf, pastikan tidak muncul, lalu terbitkan dan pasangkan dengan satu motif. Periksa detail motif yang dipilih dan satu motif lain. Ubah foto atau judul, muat ulang, lalu sembunyikan lagi. Periksa bahwa daftar, favorit, dan rekomendasi mengikuti status terbaru setelah dimuat ulang.
