# Survei Jalan v0.10 — catatan pasang dan uji

## Cara menimpa repo (PENTING: folder .github tersembunyi)
1. Ekstrak zip. Salin SEMUA isi folder `peta-survei-app` ke akar repo, termasuk `app_src/`, `app_icon/`, `tool/`, `tests/`.
2. Folder `.github` diawali titik sehingga sering tidak ikut tersalin. Cara pasti: di GitHub buka
   `.github/workflows/build-apk.yml` > ikon pensil > hapus isi > tempel isi `_salin-ke-.github-workflows/build-apk.yml` > Commit.
3. Tunggu build. Periksa langkah **[12]** menampilkan SHA-256 `5B:EB:FE:64:D8:...:02:96`.
4. Bila ada langkah merah: buka langkah **[13] Ringkasan per fitur**, atau tab Summary pada run itu. Kirim tabelnya ke Claude.

## Penanda galat di build
- [7] Uji logika murni: 47 uji (cluster, nama jalan, impor, ekspor, UTM, trase). Bila gagal, build tetap lanjut tetapi ditandai.
- [8] pub get: bila gagal berarti masalah versi paket (`pubspec.yaml`).
- [9] flutter analyze: galat kode ditampilkan per berkas dan baris, dipetakan ke fitur.
- [10] Bangun APK: galat Dart atau Gradle, dipetakan ke fitur atau ke manifest.
- [13] Tabel ringkasan fitur bermasalah (juga di tab Summary).

## Daftar uji lapangan (wajib dicoba di HP)
Tracking: mulai rekam, matikan layar 5 menit sambil berjalan, buka lagi. Pindah tab. Tutup paksa aplikasi lalu buka (pilih Lanjutkan).
Impor: GeoJSON, GPX, KML kecil. Ketuk garis/titik. Matikan lapisan.
Ekspor: GPX ke aplikasi lain, CSV dengan UTM, cadangan.
Foto offline: unduh satu ruas saat ada sinyal, mode pesawat, buka detail titik.
Peta: cluster saat zoom jauh, nama jalan saat zoom dekat, ganti warna, matikan nama.

## Batasan yang disengaja
- "Buka dengan Survei Jalan" untuk berkas dari WhatsApp belum ada; impor lewat tombol Impor berkas.
- KMZ dan Shapefile belum didukung (ubah ke KML/GeoJSON).
- Notifikasi perekaman butuh izin notifikasi Android 13+. Bila ditolak, perekaman tetap jalan tetapi notifikasi tersembunyi.
