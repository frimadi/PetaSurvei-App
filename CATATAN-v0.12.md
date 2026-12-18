# InfraSPECT v0.12 — catatan pasang dan uji

## Isi v0.12
1. **Nama baru: InfraSPECT** (sebelumnya Survei Jalan). Label di bawah ikon, halaman Tentang, notifikasi, ekspor, album galeri ("InfraSPECT"), dan nama APK (`InfraSPECT-v0.12.apk`). ID paket tidak berubah, jadi APK ini tetap menimpa aplikasi lama dan datanya aman. Album galeri baru bernama InfraSPECT; foto lama tetap di album "Survei Jalan".
2. **Ikon baru** berwarna lambang PU yang dimudakan agar terlihat di latar gelap: biru #5D50CC (turunan biru PU #29166F) dan kuning PU #F8C301, tanpa sudut transparan. Ikon adaptif (Android 8 ke atas) dipasang oleh langkah [4] workflow, jadi tidak ada bingkai putih di peluncur. Tema aplikasi ikut biru ikon.
3. **Pengukur lebar bisa dipakai lanskap.** Layar Survei ikut berputar (lanskap kiri/kanan); tab lain tetap potret. Saat lanskap, bilah navigasi bawah disembunyikan dan panel isian pindah ke sisi kanan. Foto tersimpan sesuai posisi HP (potret atau lanskap).
4. **FOV kini diukur sepanjang sisi panjang gambar**, jadi kalibrasi yang sudah dibuat saat potret tetap berlaku saat lanskap (tidak perlu kalibrasi ulang).
5. **Penggaris bisa digeser**: seret jari naik-turun di pratinjau; ketuk dua kali untuk mengembalikan ke posisi awal. Posisi potret dan lanskap disimpan terpisah.
6. **Chip "Di foto: ON/OFF"** (muncul saat Lebar ON): bila ON, penggaris perkiraan ditempel ke foto asli di HP (ada keterangan tinggi kamera dan FOV di bagian atas foto). Bila OFF, foto tidak diubah. Foto yang sudah ditempel tidak bisa dikembalikan tanpa penggaris.

## Cara menimpa repo
Sama seperti v0.11: salin semua isi folder ke akar repo, lalu tempel `_salin-ke-.github-workflows/build-apk.yml` ke `.github/workflows/build-apk.yml`. Periksa langkah [12]: sidik jari SHA-256 harus sama dengan build sebelumnya.

## Yang belum terbukti (kode belum pernah dikompilasi di sini)
- Pratinjau kamera di lanskap kiri dan kanan: pastikan gambar tegak (tidak terbalik atau miring) di kedua arah.
- Foto lanskap tersimpan lanskap, foto potret tersimpan potret.
- Garis horizon/penggaris ikut miring dengan benar saat HP dimiringkan di lanskap (rumus sudah diuji, sensor belum).
- Kecepatan menempel penggaris ke foto resolusi penuh (perkiraan 1-4 detik; tombol menampilkan "Menyimpan…").
- Pengaturan rotasi otomatis Android: bila "Putar otomatis" dimatikan di HP, layar mungkin tidak ikut berputar. Nyalakan putar otomatis.

## Daftar uji lapangan
1. Ikon dan nama di laci aplikasi: InfraSPECT, ikon biru-kuning.
2. Potret: nyalakan Lebar, kalibrasi dengan meteran (tinggi kamera dulu, FOV belakangan), geser penggaris naik-turun.
3. Putar ke lanskap kiri lalu kanan: angka penggaris pada meteran yang sama harus sama dengan saat potret (selisih kecil wajar).
4. Nyalakan Di foto, jepret potret dan lanskap, buka di Antrean/Galeri: penggaris tampak, orientasi benar.
5. Bandingkan lebar jalan yang diketahui di tiga tempat berbeda.

## Penanda galat di build
Sama seperti v0.10/v0.11. [7] menjalankan tiga berkas uji; `uji_v012.dart` kini 16 uji (lanskap, roll, geometri penggaris). Berkas baru: `tempel_penggaris.dart` (penempelan ke foto, memakai paket `image`). Bila [9] atau [10] merah, kirim tabel [13] ke Claude.
