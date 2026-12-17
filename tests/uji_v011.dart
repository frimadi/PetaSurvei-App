// Uji logika murni v0.11 (tanpa Flutter). Dijalankan workflow: dart run tests/uji_v011.dart
// Cakupan: filter foto, penempatan wilayah, atribut SK, ketuk trase SK, label lapisan.
import 'dart:io';
import '../app_src/lib/atribut.dart';
import '../app_src/lib/data_peta.dart';
import '../app_src/lib/filter_titik.dart';
import '../app_src/lib/gaya_peta.dart';
import '../app_src/lib/impor.dart';
import '../app_src/lib/ketuk_garis.dart';
import '../app_src/lib/label_lapisan.dart';
import '../app_src/lib/penempat_wilayah.dart';

int gagal = 0;
int lulus = 0;

void uji(String fitur, String nama, bool Function() f) {
  try {
    if (f()) {
      lulus++;
      stdout.writeln('OK    [$fitur] $nama');
    } else {
      gagal++;
      stdout.writeln('GAGAL [$fitur] $nama');
    }
  } catch (e, st) {
    gagal++;
    stdout.writeln('GAGAL [$fitur] $nama -> $e');
    stdout.writeln(st.toString().split('\n').take(3).join('\n'));
  }
}

TitikPeta tp(String id, String waktu, {String kondisi = 'Baik', String petugas = 'Andi', double lat = -2.5, double lon = 112.9, bool lokal = false, bool terkirim = true}) =>
    TitikPeta(id: id, lat: lat, lon: lon, waktu: waktu, kondisi: kondisi, petugas: petugas, lokal: lokal, terkirim: terkirim);

String baca(String p) => File(p).readAsStringSync();

void main() {
  final sekarang = DateTime(2026, 12, 16);
  final data = [
    tp('a', '2026-12-03T09:00:00+07:00'),
    tp('b', '2026-12-16T10:00:00+07:00', kondisi: 'Rusak berat', petugas: 'Budi'),
    tp('c', '2026-11-25T08:00:00+07:00', kondisi: 'Sedang'),
    tp('d', '2025-12-20T08:00:00+07:00', petugas: 'Budi'),
    tp('e', '2026-10-01T08:00:00+07:00', lokal: true, terkirim: false), // belum terkirim: selalu tampil
    tp('f', 'rusak'), // waktu tidak terbaca
  ];

  // ---- Filter foto ----
  uji('Filter foto', 'bulanIni mengisi tahun dan bulan menurut tanggal HP', () {
    final f = FilterTitik.bulanIni(sekarang);
    return f.tahun == '2026' && f.bulan == '12' && f.tanggal.isEmpty && f.adalahBulanIni(sekarang) && f.jumlahAktif == 1;
  });
  uji('Filter foto', 'bulan ini hanya Desember 2026 (+ titik belum terkirim)', () {
    final h = terapkanFilter(data, FilterTitik.bulanIni(sekarang), {});
    final id = h.map((t) => t.id).toSet();
    return id.length == 3 && id.containsAll(['a', 'b', 'e']);
  });
  uji('Filter foto', 'filter kosong mengembalikan daftar yang sama', () => identical(terapkanFilter(data, const FilterTitik(), {}), data));
  uji('Filter foto', 'mengganti tahun menghapus bulan dan tanggal', () {
    final f = const FilterTitik(tahun: '2026', bulan: '12', tanggal: '16').denganTahun('2025');
    return f.tahun == '2025' && f.bulan.isEmpty && f.tanggal.isEmpty;
  });
  uji('Filter foto', 'mengganti bulan menghapus tanggal; mengganti kecamatan menghapus desa', () {
    final a = const FilterTitik(tahun: '2026', bulan: '12', tanggal: '16').denganBulan('11');
    final b = const FilterTitik(kec: 'X', desa: 'Y').denganKec('Z');
    return a.tanggal.isEmpty && a.bulan == '11' && b.desa.isEmpty && b.kec == 'Z';
  });
  uji('Filter foto', 'filter tanggal tunggal', () {
    final h = terapkanFilter(data, const FilterTitik(tahun: '2026', bulan: '12', tanggal: '16'), {});
    return h.map((t) => t.id).toSet().containsAll(['b', 'e']) && h.length == 2;
  });
  uji('Filter foto', 'filter kondisi dan petugas', () {
    final h = terapkanFilter(data, const FilterTitik(kondisi: {'Rusak berat'}, petugas: {'Budi'}), {});
    return h.map((t) => t.id).toSet().containsAll(['b', 'e']) && !h.any((t) => t.id == 'd');
  });
  uji('Filter foto', 'filter kecamatan dan desa memakai tempat titik', () {
    final tempat = {
      'a': const TempatTitik('Mentaya Hilir Utara', 'Desa A'),
      'b': const TempatTitik('Mentaya Hilir Utara', 'Desa B'),
      'c': const TempatTitik('Baamang', 'Desa C'),
    };
    final k = terapkanFilter(data, const FilterTitik(kec: 'Mentaya Hilir Utara'), tempat).map((t) => t.id).toSet();
    final d = terapkanFilter(data, const FilterTitik(kec: 'Mentaya Hilir Utara', desa: 'Desa B'), tempat).map((t) => t.id).toSet();
    return k.containsAll(['a', 'b', 'e']) && !k.contains('c') && d.containsAll(['b', 'e']) && !d.contains('a');
  });
  uji('Filter foto', 'waktu tidak terbaca tidak lolos filter tanggal', () {
    final h = terapkanFilter(data, const FilterTitik(tahun: '2026'), {});
    return !h.any((t) => t.id == 'f');
  });
  uji('Filter foto', 'opsi: tahun, bulan, tanggal, kondisi, petugas dengan jumlah', () {
    final o = bangunOpsi(data, FilterTitik.bulanIni(sekarang), {});
    return o.tahun.keys.first == '2026' &&
        o.tahun['2026'] == 4 &&
        o.tahun['2025'] == 1 &&
        o.bulan['12'] == 2 &&
        o.bulan['11'] == 1 &&
        o.tanggal.isEmpty == false &&
        o.kondisi['Baik'] == 4 &&
        o.kondisi.keys.first == 'Baik' &&
        o.petugas['Budi'] == 2;
  });
  uji('Filter foto', 'opsi bulan kosong sebelum tahun dipilih', () => bangunOpsi(data, const FilterTitik(), {}).bulan.isEmpty);
  uji('Filter foto', 'ringkasan teks', () {
    return FilterTitik.bulanIni(sekarang).ringkas() == 'Des 2026' &&
        const FilterTitik().ringkas() == 'Semua foto' &&
        const FilterTitik(tahun: '2026').ringkas() == '2026' &&
        const FilterTitik(tahun: '2026', bulan: '12', tanggal: '05', kec: 'Baamang', kondisi: {'A', 'B'}).ringkas() == '5 Des 2026 · Baamang · 2 kondisi';
  });
  uji('Filter foto', 'bulan ini diganti saat HP berpindah bulan', () {
    return FilterTitik.bulanIni(DateTime(2027, 1, 2)).ringkas() == 'Jan 2027';
  });

  // ---- Penempatan wilayah ----
  uji('Wilayah titik', 'kecamatan dari poligon dan desa terdekat dalam kecamatan', () {
    // Dua kotak bersebelahan: Barat (112.0-112.1) dan Timur (112.1-112.2).
    final kec = [
      const Kecamatan('Barat', [112.0, -2.6, 112.1, -2.6, 112.1, -2.4, 112.0, -2.4, 112.0, -2.6]),
      const Kecamatan('Timur', [112.1, -2.6, 112.2, -2.6, 112.2, -2.4, 112.1, -2.4, 112.1, -2.6]),
    ];
    final desa = [
      const TitikDesa('Desa B1', 'Barat', 'Desa', 112.02, -2.5),
      const TitikDesa('Desa B2', 'Barat', 'Desa', 112.08, -2.5),
      const TitikDesa('Desa T1', 'Timur', 'Desa', 112.11, -2.5),
    ];
    final p = PenempatWilayah(kec, desa);
    final a = p.hitung(-2.5, 112.07);
    final b = p.hitung(-2.5, 112.12);
    // Titik di Barat paling dekat ke Desa T1 secara jarak, tetapi desa harus dari kecamatan yang sama.
    final c = p.hitung(-2.5, 112.099);
    return a.kec == 'Barat' && a.desa == 'Desa B2' && b.kec == 'Timur' && b.desa == 'Desa T1' && c.kec == 'Barat' && c.desa == 'Desa B2';
  });
  uji('Wilayah titik', 'di luar semua poligon dan jauh dari desa: kosong', () {
    final p = PenempatWilayah(
        [const Kecamatan('Barat', [112.0, -2.6, 112.1, -2.6, 112.1, -2.4, 112.0, -2.4, 112.0, -2.6])], [const TitikDesa('Desa B1', 'Barat', 'Desa', 112.02, -2.5)]);
    final t = p.hitung(-1.0, 110.0);
    return t.kec.isEmpty && t.desa.isEmpty;
  });
  uji('Wilayah titik', 'data wilayah nyata: tiap kecamatan terpetakan', () {
    final w = uraiWilayahTeks(baca('app_src/assets/data/sk_kab.json'), baca('app_src/assets/data/sk_desa.json'), baca('app_src/assets/data/wilayah.json'));
    final p = PenempatWilayah(w.kec, w.titikDesa);
    var ok = 0;
    for (final d in w.titikDesa) {
      final t = p.hitung(d.lat, d.lon);
      if (t.kec.isNotEmpty && t.desa.isNotEmpty) ok++;
    }
    return w.titikDesa.isNotEmpty && ok / w.titikDesa.length > 0.9;
  });

  // ---- Atribut SK ----
  final kab = uraiAtributSk(baca('app_src/assets/data/atr_kab.json'));
  final desa = uraiAtributSk(baca('app_src/assets/data/atr_desa.json'));
  final w = uraiWilayahTeks(baca('app_src/assets/data/sk_kab.json'), baca('app_src/assets/data/sk_desa.json'), baca('app_src/assets/data/wilayah.json'));

  uji('Atribut SK', 'jumlah ruas atribut sama dengan jumlah ruas di peta', () => kab.jumlah == w.kab.length && desa.jumlah == w.desa.length);
  uji('Atribut SK', 'semua ID ruas di peta punya atribut', () {
    return w.kab.every((g) => kab.untuk(g.id).isNotEmpty) && w.desa.every((g) => desa.untuk(g.id).isNotEmpty);
  });
  uji('Atribut SK', 'kolom penting ada, kolom teknis dibuang', () {
    return kab.kolom.contains('NAMA_JL') &&
        kab.kolom.contains('Status') &&
        !kab.kolom.contains('OBJECTID') &&
        desa.kolom.contains('KONDISI_JL') &&
        !desa.kolom.contains('test') &&
        kab.kolom.first == 'ID_GIS';
  });
  uji('Atribut SK', 'nilai nol dan kosong tidak ikut ditampilkan', () {
    for (final g in w.kab.take(300)) {
      for (final v in kab.untuk(g.id).values) {
        if (v.isEmpty || v == '0' || v == '0.0' || v == '-') return false;
      }
    }
    return true;
  });
  uji('Atribut SK', 'nama di atribut sama dengan nama di peta', () {
    final g = w.kab.firstWhere((x) => x.nama.isNotEmpty);
    return kab.untuk(g.id)['NAMA_JL'] == g.nama;
  });
  uji('Atribut SK', 'saringAtribut memakai bawaan dan menyembunyikan kosong', () {
    final g = w.desa.first;
    final semua = desa.untuk(g.id);
    final s = saringAtribut(semua, atributBawaan('D'));
    final map = {'A': '1', 'B': '', 'C': ' '};
    return s.every((e) => atributBawaan('D').contains(e.key)) &&
        saringAtribut(map, null).length == 1 &&
        saringAtribut(map, null, sembunyiKosong: false).length == 3 &&
        saringAtribut(map, {'B'}).isEmpty;
  });
  uji('Atribut SK', 'pilihan kolom disimpan dan dibaca sebagai teks', () {
    final t = tampilKeTeks({'a', 'b'});
    return tampilDariTeks(t)!.length == 2 && tampilDariTeks('') == null && tampilDariTeks('rusak') == null && tampilKeTeks(null).isEmpty;
  });
  uji('Atribut SK', 'profil kolom: contoh dan jumlah terisi', () {
    final p = profilKolom([
      {'nama': 'A', 'x': ''},
      {'nama': 'B', 'x': '5'},
    ]);
    return p.length == 2 && p[0].nama == 'nama' && p[0].terisi == 2 && p[1].contoh == '5' && p[1].terisi == 1 && p[1].total == 2;
  });

  // ---- Ketuk trase SK ----
  uji('Ketuk SK', 'titik tepat di garis ditemukan paling dulu', () {
    final g = w.kab.firstWhere((x) => x.bagian.isNotEmpty && x.bagian.first.length >= 4);
    final b = g.bagian.first;
    final lat = (b[1] + b[3]) / 2, lon = (b[0] + b[2]) / 2;
    final h = garisDekat(w.kab, lat, lon, 15);
    return h.isNotEmpty && h.first.value < 1.0 && h.any((e) => e.key.id == g.id);
  });
  uji('Ketuk SK', 'titik 10 m dari garis masih kena pada toleransi 18 m, 60 m tidak', () {
    // Garis lurus barat-timur sepanjang 200 m di lintang -2.5.
    final g = Garis('T', 'Uji', '', '', 'K', [
      [112.9, -2.5, 112.9 + 200 / 111320, -2.5]
    ]);
    final lon = 112.9 + 100 / 111320;
    final dekat = garisDekat([g], -2.5 + 10 / 111320, lon, 18);
    final jauh = garisDekat([g], -2.5 + 60 / 111320, lon, 18);
    return dekat.length == 1 && (dekat.first.value - 10).abs() < 0.5 && jauh.isEmpty;
  });
  uji('Ketuk SK', 'di tengah laut tidak ada ruas', () => garisDekat(w.kab, 0.0, 0.0, 30).isEmpty);
  uji('Ketuk SK', 'hasil terurut dari yang terdekat dan dibatasi jumlahnya', () {
    final g = w.kab.firstWhere((x) => x.bagian.isNotEmpty && x.bagian.first.length >= 4);
    final b = g.bagian.first;
    final h = garisDekat(w.kab, b[1], b[0], 500, maks: 4);
    for (var i = 1; i < h.length; i++) {
      if (h[i].value < h[i - 1].value) return false;
    }
    return h.length <= 4 && h.isNotEmpty;
  });
  uji('Ketuk SK', 'panjang ruas dari geometri mendekati Panjang_M di atribut', () {
    var ok = 0, n = 0;
    for (final g in w.kab.take(200)) {
      final pm = double.tryParse(kab.untuk(g.id)['Panjang_M'] ?? '');
      if (pm == null || pm <= 0) continue;
      n++;
      final h = panjangGaris(g);
      if ((h - pm).abs() / pm < 0.35) ok++;
    }
    return n > 20 && ok / n > 0.8;
  });

  // ---- Label lapisan impor ----
  final fitur = [
    const FiturImpor('titik', 'Gorong A', {'name': 'Gorong A', 'tipe': 'Gorong-gorong', 'kosong': ''}, [
      [112.9, -2.5]
    ]),
    const FiturImpor('garis', '', {'name': '', 'tipe': 'Trase'}, [
      [112.9, -2.5, 112.91, -2.5]
    ]),
    const FiturImpor('poligon', 'Kolam', {'name': 'Kolam', 'tipe': 'Kolam'}, [
      [112.9, -2.5, 112.92, -2.5, 112.92, -2.52, 112.9, -2.52, 112.9, -2.5]
    ]),
  ];
  uji('Label lapisan', 'opsi: nama otomatis, kolom, panjang, nomor', () {
    final o = opsiLabel(fitur);
    final k = o.map((e) => e.kunci).toList();
    return k.first == '' && k.contains('name') && k.contains('tipe') && k.contains(kunciPanjang) && k.contains(kunciNomor);
  });
  uji('Label lapisan', 'opsi panjang tidak ada untuk lapisan titik saja', () {
    final o = opsiLabel([fitur.first]);
    return !o.any((e) => e.kunci == kunciPanjang);
  });
  uji('Label lapisan', 'teks label: nama, kolom, nomor, panjang', () {
    return teksLabel(fitur[0], '', 1) == 'Gorong A' &&
        teksLabel(fitur[0], 'tipe', 1) == 'Gorong-gorong' &&
        teksLabel(fitur[1], kunciNomor, 2) == '2' &&
        teksLabel(fitur[1], '', 2).isEmpty &&
        teksLabel(fitur[1], kunciPanjang, 2) == '1.1 km' &&
        teksLabel(fitur[0], kunciPanjang, 1).isEmpty;
  });
  uji('Label lapisan', 'label dibuat per jenis fitur dan fitur tanpa teks dilewati', () {
    final l = labelLapisan(fitur, 'tipe', warna: 0xFF112233);
    return l.length == 3 && l[0].titik && !l[1].titik && l[2].panjangM > 1000 && l.every((x) => x.warna == 0xFF112233);
  });
  uji('Label lapisan', 'nama otomatis melewati fitur tanpa nama', () => labelLapisan(fitur, '').length == 2);
  uji('Label lapisan', 'kunci yang hilang kembali ke nama otomatis', () => kunciLabelSah('kolom_hilang', fitur) == '' && kunciLabelSah('tipe', fitur) == 'tipe');
  uji('Label lapisan', 'label lapisan ikut seleksi tanpa tumpang tindih', () {
    final banyak = [
      for (var i = 0; i < 50; i++) LabelGaris('P$i', -2.5 + i * 0.00001, 112.9, 1e7, titik: true),
    ];
    final h = pilihLabel(banyak, 16, selatan: -2.6, utara: -2.4, barat: 112.8, timur: 113.0);
    return h.isNotEmpty && h.length < banyak.length;
  });

  stdout.writeln('\nRINGKAS lulus=$lulus gagal=$gagal');
  if (gagal > 0) exit(1);
}
