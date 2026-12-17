// [FITUR: Filter foto di peta]  Logika murni (tanpa Flutter) agar bisa diuji.
// Meniru filter di website: Tahun > Bulan > Tanggal, Kecamatan > Desa, Kondisi, Petugas.
import 'data_peta.dart';

const namaBulanPendek = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
const namaBulanPanjang = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
];

const _urutKondisi = ['Baik', 'Sedang', 'Rusak ringan', 'Rusak berat', 'Dalam pekerjaan'];

String _dua(int n) => n.toString().padLeft(2, '0');

/// Tahun, bulan, dan tanggal dari waktu ISO ("2026-11-25T09:30:12+07:00"), dibaca apa adanya (tanpa konversi zona).
String tahunDari(String w) => (w.length >= 4 && int.tryParse(w.substring(0, 4)) != null) ? w.substring(0, 4) : '';
String bulanDari(String w) => (w.length >= 7 && w[4] == '-' && int.tryParse(w.substring(5, 7)) != null) ? w.substring(5, 7) : '';
String tanggalDari(String w) => (w.length >= 10 && w[7] == '-' && int.tryParse(w.substring(8, 10)) != null) ? w.substring(8, 10) : '';

/// Letak sebuah titik: kecamatan (dari poligon) dan desa (titik desa terdekat dalam kecamatan; perkiraan).
class TempatTitik {
  final String kec;
  final String desa;
  const TempatTitik(this.kec, this.desa);
}

/// Pemegang filter yang hidup selama aplikasi terbuka (tab Peta dibangun ulang tiap berpindah tab).
class StatusFilter {
  FilterTitik nilai;
  StatusFilter(this.nilai);
}

class FilterTitik {
  final String tahun; // "2026" atau kosong
  final String bulan; // "01".."12" atau kosong
  final String tanggal; // "01".."31" atau kosong
  final String kec;
  final String desa;
  final Set<String> kondisi;
  final Set<String> petugas;

  const FilterTitik({
    this.tahun = '',
    this.bulan = '',
    this.tanggal = '',
    this.kec = '',
    this.desa = '',
    this.kondisi = const {},
    this.petugas = const {},
  });

  /// Filter awal saat aplikasi dibuka: bulan dan tahun menurut tanggal HP.
  factory FilterTitik.bulanIni(DateTime sekarang) => FilterTitik(tahun: '${sekarang.year}', bulan: _dua(sekarang.month));

  /// Hanya tahun dan bulan sama dengan [sekarang], tanpa filter lain.
  bool adalahBulanIni(DateTime sekarang) =>
      tahun == '${sekarang.year}' &&
      bulan == _dua(sekarang.month) &&
      tanggal.isEmpty &&
      kec.isEmpty &&
      desa.isEmpty &&
      kondisi.isEmpty &&
      petugas.isEmpty;

  /// Jumlah kelompok filter yang aktif (tanggal, wilayah, kondisi, petugas masing-masing satu).
  int get jumlahAktif =>
      (tahun.isNotEmpty ? 1 : 0) + (kec.isNotEmpty ? 1 : 0) + (kondisi.isNotEmpty ? 1 : 0) + (petugas.isNotEmpty ? 1 : 0);

  bool get kosong => jumlahAktif == 0;

  FilterTitik _salin({String? tahun, String? bulan, String? tanggal, String? kec, String? desa, Set<String>? kondisi, Set<String>? petugas}) =>
      FilterTitik(
        tahun: tahun ?? this.tahun,
        bulan: bulan ?? this.bulan,
        tanggal: tanggal ?? this.tanggal,
        kec: kec ?? this.kec,
        desa: desa ?? this.desa,
        kondisi: kondisi ?? this.kondisi,
        petugas: petugas ?? this.petugas,
      );

  /// Mengganti tahun menghapus bulan dan tanggal; mengganti bulan menghapus tanggal; mengganti kecamatan menghapus desa.
  FilterTitik denganTahun(String v) => _salin(tahun: v, bulan: '', tanggal: '');
  FilterTitik denganBulan(String v) => _salin(bulan: v, tanggal: '');
  FilterTitik denganTanggal(String v) => _salin(tanggal: v);
  FilterTitik denganKec(String v) => _salin(kec: v, desa: '');
  FilterTitik denganDesa(String v) => _salin(desa: v);
  FilterTitik denganKondisi(Set<String> v) => _salin(kondisi: Set<String>.of(v));
  FilterTitik denganPetugas(Set<String> v) => _salin(petugas: Set<String>.of(v));

  /// Ringkasan singkat untuk label di layar, contoh "Des 2026 · Teluk Sampit · 2 kondisi".
  String ringkas() {
    final bagian = <String>[];
    if (tahun.isNotEmpty) {
      final b = int.tryParse(bulan);
      final nb = (b != null && b >= 1 && b <= 12) ? namaBulanPendek[b - 1] : '';
      if (nb.isEmpty) {
        bagian.add(tahun);
      } else if (tanggal.isEmpty) {
        bagian.add('$nb $tahun');
      } else {
        bagian.add('${int.tryParse(tanggal) ?? tanggal} $nb $tahun');
      }
    }
    if (desa.isNotEmpty) {
      bagian.add(desa);
    } else if (kec.isNotEmpty) {
      bagian.add(kec);
    }
    if (kondisi.length == 1) bagian.add(kondisi.first.isEmpty ? '(tanpa kondisi)' : kondisi.first);
    if (kondisi.length > 1) bagian.add('${kondisi.length} kondisi');
    if (petugas.length == 1) bagian.add(petugas.first.isEmpty ? '(tanpa petugas)' : petugas.first);
    if (petugas.length > 1) bagian.add('${petugas.length} petugas');
    return bagian.isEmpty ? 'Semua foto' : bagian.join(' · ');
  }

  /// Titik yang belum terkirim ke server selalu lolos (supaya foto offline tidak tersembunyi).
  bool lolos(TitikPeta t, TempatTitik? tempat) {
    if (t.lokal && !t.terkirim) return true;
    if (tahun.isNotEmpty && tahunDari(t.waktu) != tahun) return false;
    if (bulan.isNotEmpty && bulanDari(t.waktu) != bulan) return false;
    if (tanggal.isNotEmpty && tanggalDari(t.waktu) != tanggal) return false;
    if (kec.isNotEmpty && (tempat?.kec ?? '') != kec) return false;
    if (desa.isNotEmpty && (tempat?.desa ?? '') != desa) return false;
    if (kondisi.isNotEmpty && !kondisi.contains(t.kondisi)) return false;
    if (petugas.isNotEmpty && !petugas.contains(t.petugas.trim())) return false;
    return true;
  }
}

/// Menyaring daftar titik. Bila filter kosong, daftar asli dikembalikan.
List<TitikPeta> terapkanFilter(List<TitikPeta> d, FilterTitik f, Map<String, TempatTitik> tempat) {
  if (f.kosong) return d;
  return [
    for (final t in d)
      if (f.lolos(t, tempat[t.id])) t,
  ];
}

/// Pilihan yang tersedia di filter beserta jumlah titiknya. Urutan kunci sudah diatur untuk ditampilkan.
class OpsiFilter {
  final Map<String, int> tahun;
  final Map<String, int> bulan;
  final Map<String, int> tanggal;
  final Map<String, int> kec;
  final Map<String, int> desa;
  final Map<String, int> kondisi;
  final Map<String, int> petugas;
  const OpsiFilter(this.tahun, this.bulan, this.tanggal, this.kec, this.desa, this.kondisi, this.petugas);
}

Map<String, int> _urut(Map<String, int> m, {bool turun = false, List<String> dahulu = const []}) {
  final k = m.keys.toList();
  k.sort((a, b) {
    final ia = dahulu.indexOf(a), ib = dahulu.indexOf(b);
    if (ia >= 0 || ib >= 0) {
      if (ia < 0) return 1;
      if (ib < 0) return -1;
      return ia.compareTo(ib);
    }
    return turun ? b.compareTo(a) : a.toLowerCase().compareTo(b.toLowerCase());
  });
  return {for (final x in k) x: m[x]!};
}

OpsiFilter bangunOpsi(List<TitikPeta> d, FilterTitik f, Map<String, TempatTitik> tempat) {
  final th = <String, int>{}, bl = <String, int>{}, tg = <String, int>{};
  final kc = <String, int>{}, ds = <String, int>{}, kd = <String, int>{}, pt = <String, int>{};
  void tambah(Map<String, int> m, String k) => m[k] = (m[k] ?? 0) + 1;
  for (final t in d) {
    final y = tahunDari(t.waktu), m = bulanDari(t.waktu), h = tanggalDari(t.waktu);
    if (y.isNotEmpty) tambah(th, y);
    if (f.tahun.isNotEmpty && y == f.tahun && m.isNotEmpty) tambah(bl, m);
    if (f.tahun.isNotEmpty && f.bulan.isNotEmpty && y == f.tahun && m == f.bulan && h.isNotEmpty) tambah(tg, h);
    final p = tempat[t.id];
    if (p != null && p.kec.isNotEmpty) {
      tambah(kc, p.kec);
      if (f.kec.isNotEmpty && p.kec == f.kec && p.desa.isNotEmpty) tambah(ds, p.desa);
    }
    tambah(kd, t.kondisi);
    tambah(pt, t.petugas.trim());
  }
  return OpsiFilter(
    _urut(th, turun: true),
    _urut(bl),
    _urut(tg),
    _urut(kc),
    _urut(ds),
    _urut(kd, dahulu: _urutKondisi),
    _urut(pt),
  );
}
