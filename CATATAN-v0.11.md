# Survei Jalan v0.11 — catatan pasang dan uji

## Isi v0.11
1. **Ketuk trase SK Jalan** di peta: lembar rincian dengan atribut lengkap, tombol zoom, foto di ruas itu, dan Atur kolom.
2. **Pilihan kolom atribut** per lapisan (lapisan impor dan SK Kabupaten/Desa) di lembar rincian.
3. **Tebal garis per lapisan impor** (slider 1–10; untuk titik menjadi ukuran ikon).
4. **Label per lapisan impor**: saklar, satu atribut sumber (nama otomatis, kolom mana saja, panjang, atau nomor urut). Tampil mulai zoom 13 dan bersaing dengan nama jalan SK di satu kisi agar tidak bertumpuk.
5. **Filter foto di peta** (Tahun > Bulan > Tanggal, Kecamatan > Desa, Kondisi, Petugas). Awal dibuka: bulan ini. Angka cluster ikut filter.
6. **Overlay lebar jalan di kamera survei** (chip Lebar ON/OFF, tahan chip atau ketuk "Tinggi kamera" untuk mengatur; menggantikan overlay jarak). Dari draf USULAN-PERUBAHAN.md; argumen `samplingPeriod` dihapus agar sama dengan kompas.dart.

## Aturan filter
- Filter awal = bulan dan tahun menurut tanggal HP, disimpan selama aplikasi terbuka (tidak diingat setelah aplikasi ditutup).
- Titik yang belum terkirim ke Drive selalu tampil.
- Titik terdekat dan ekspor mengikuti filter. Di lembar ekspor ada saklar "Semua titik". Cadangan selalu memuat semua titik.
- Tautan foto atau hasil pencarian di luar filter melonggarkan filter lalu membuka titiknya.
- Kecamatan dari poligon (akurat), desa dari titik desa terdekat dalam kecamatan (perkiraan).

## Data baru
- `app_src/assets/data/atr_kab.json` dan `atr_desa.json`: atribut SK per ID_GIS, dibuat oleh `tool/atribut_sk.py` dari GeoJSON asli (sumber tidak diubah). Dimuat hanya saat ruas diketuk.
- Perintah membuat ulang:
  `python3 tool/atribut_sk.py SK_Jalan_Kotim_2026.geojson app_src/assets/data/atr_kab.json K`
  `python3 tool/atribut_sk.py SK-Jalan-Desa-2026.geojson app_src/assets/data/atr_desa.json D`
- Nilai kosong, "0", "0.0", dan "-" dibuang; kolom teknis dibuang. Teks sumber (mis. "Rusak Ringa") ditampilkan apa adanya.

## Perbaikan build (17 Des 2026)
Bila build gagal di `:file_picker:checkReleaseAarMetadata`: langkah baru [5b] di build-apk.yml memaksa compileSdk 36 untuk semua plugin. Tempel ulang build-apk.yml saja; kode aplikasi tidak berubah.

## Cara menimpa repo
Sama seperti v0.10 (lihat CATATAN-v0.10.md): salin semua isi folder ke akar repo, lalu tempel `_salin-ke-.github-workflows/build-apk.yml` ke `.github/workflows/build-apk.yml`. APK bernama `SurveiJalan-v0.11.apk` dan memakai kunci tanda tangan yang sama.

## Penanda galat di build
- [7] sekarang menjalankan dua berkas uji: `uji_v010.dart` (47 uji) dan `uji_v011.dart` (36 uji: filter, wilayah, atribut SK, ketuk SK, label).
- Kode Flutter v0.11 belum pernah dikompilasi di sini (tidak ada Flutter). Logika murni sudah diuji dengan Dart 3.14. Bila langkah [9] atau [10] merah, kirim tabel [13] ke Claude.

## Daftar uji lapangan v0.11
- Peta dibuka: chip kiri atas bertuliskan bulan ini dan "N dari M titik". Ketuk, ubah ke Semua, lalu ke kecamatan tertentu. Angka cluster ikut berubah.
- Bulan kosong: muncul "Tidak ada foto pada filter ini" dan tombol Tampilkan semua.
- Ketuk satu ruas SK Kabupaten dan satu SK Desa. Di persimpangan, pilih dari daftar. Coba Atur kolom lalu buka ruas lain.
- Impor satu GeoJSON: geser tebal, nyalakan label, ganti sumber label, matikan beberapa kolom di rincian.
- Kamera survei: nyalakan Jarak, kalibrasi dengan titik 6 m dari meteran (tinggi kamera dulu, lalu FOV), cek di 4 m dan 8 m. Perkiraan galat wajar ±0,5–1 m pada 6–8 m.

## Batasan yang disengaja
- Foto hasil jepretan tidak memuat garis jarak (hanya pratinjau).
- Kisi samping untuk lebar jalan belum ada; menunggu hasil kalibrasi jarak di lapangan.
- Filter tidak diingat setelah aplikasi ditutup.

## Overlay lebar jalan (menggantikan overlay jarak di chip)
- Chip `Lebar: ON/OFF` menampilkan penggaris melintang bersumbu "As Jalan". Baca lebar = angka tepi kiri jalan + angka tepi kanan jalan pada penggaris. Pakai HP posisi potret.
- Tinggi kamera: ketuk chip `Tinggi kamera ... m` di kanan bawah pratinjau (rentang 0,5-2,5 m, tombol +/- 0,05 m). Tersimpan otomatis.
- Kalibrasi: bentangkan meteran di jalan, atur tinggi kamera sampai angka penggaris cocok; FOV belakangan.
- Rumus ada di `hitung_lebar.dart`, diuji `tests/uji_v012.dart`. `overlay_jarak.dart` tetap ada hanya untuk `SudutKamera` (sensor).
- Perkiraan galat setelah kalibrasi: sekitar 0,2-0,3 m untuk jalan 3-4 m. Penggaris di atas 25 m dari kamera diberi peringatan. Foto hasil jepretan tidak memuat penggaris.
