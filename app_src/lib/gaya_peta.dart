// [FITUR: Gaya peta (warna garis dan nama jalan)]  Logika murni (tanpa Flutter).
import 'dart:math' as math;
import 'data_peta.dart';
import 'klaster.dart';

/// Pengaturan tampilan garis jalan. Warna disimpan sebagai angka ARGB.
class GayaPeta {
  int warnaKab;
  int warnaDesa;
  double lebarKab;
  double lebarDesa;
  bool namaJalan;

  GayaPeta({
    this.warnaKab = 0xFF1F5FBF,
    this.warnaDesa = 0xFFD9822B,
    this.lebarKab = 2.0,
    this.lebarDesa = 1.6,
    this.namaJalan = true,
  });

  /// Dari pasangan kunci-nilai teks (SharedPreferences lewat Gudang.baca).
  factory GayaPeta.dariTeks(String Function(String kunci) baca) {
    final d = GayaPeta();
    int warna(String k, int bawaan) => int.tryParse(baca(k)) ?? bawaan;
    double lebar(String k, double bawaan) {
      final v = double.tryParse(baca(k));
      if (v == null || !v.isFinite) return bawaan;
      return v.clamp(0.5, 6.0).toDouble();
    }

    return GayaPeta(
      warnaKab: warna('gaya_warna_kab', d.warnaKab),
      warnaDesa: warna('gaya_warna_desa', d.warnaDesa),
      lebarKab: lebar('gaya_lebar_kab', d.lebarKab),
      lebarDesa: lebar('gaya_lebar_desa', d.lebarDesa),
      namaJalan: baca('gaya_nama') != '0',
    );
  }
}

/// Teks warna heksadesimal 6 digit (tanpa alfa), contoh "1F5FBF".
String hexDariArgb(int argb) => (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

/// "#1F5FBF" / "1f5fbf" menjadi ARGB opak. Null bila tidak sah.
int? argbDariHex(String s) {
  var t = s.trim();
  if (t.startsWith('#')) t = t.substring(1);
  if (t.length == 3) t = t.split('').map((c) => '$c$c').join();
  if (t.length != 6) return null;
  final v = int.tryParse(t, radix: 16);
  if (v == null) return null;
  return 0xFF000000 | v;
}

/// Titik pusat nama sebuah ruas (di tengah bagian terpanjang) dan panjangnya dalam meter.
class LabelGaris {
  final String nama;
  final double lat;
  final double lon;
  final double panjangM;
  final bool titik; // label sebuah titik (digeser sedikit ke bawah agar tidak menutup ikonnya)
  final int? warna; // warna teks (ARGB); null = hitam
  const LabelGaris(this.nama, this.lat, this.lon, this.panjangM, {this.titik = false, this.warna});
}

double _panjangBagian(List<double> b) {
  var m = 0.0;
  for (var i = 0; i + 3 < b.length; i += 2) {
    m += jarakMeter(b[i + 1], b[i], b[i + 3], b[i + 2]);
  }
  return m;
}

/// Titik di tengah panjang sebuah bagian garis (datar [lon, lat, ...]).
List<double> titikTengah(List<double> b) {
  final total = _panjangBagian(b);
  if (b.length < 4 || total <= 0) return b.length >= 2 ? [b[1], b[0]] : [0, 0];
  var sisa = total / 2;
  for (var i = 0; i + 3 < b.length; i += 2) {
    final s = jarakMeter(b[i + 1], b[i], b[i + 3], b[i + 2]);
    if (s >= sisa && s > 0) {
      final f = sisa / s;
      return [b[i + 1] + (b[i + 3] - b[i + 1]) * f, b[i] + (b[i + 2] - b[i]) * f];
    }
    sisa -= s;
  }
  return [b[b.length - 1], b[b.length - 2]];
}

/// Menyiapkan label sekali saja setelah data dimuat. Ruas tanpa nama dilewati.
List<LabelGaris> labelDariGaris(List<Garis> d) {
  final out = <LabelGaris>[];
  for (final g in d) {
    final nama = g.nama.trim();
    if (nama.isEmpty || g.bagian.isEmpty) continue;
    List<double>? terbaik;
    var maks = -1.0;
    var jumlah = 0.0;
    for (final b in g.bagian) {
      final p = _panjangBagian(b);
      jumlah += p;
      if (p > maks) {
        maks = p;
        terbaik = b;
      }
    }
    if (terbaik == null) continue;
    final t = titikTengah(terbaik);
    out.add(LabelGaris(nama, t[0], t[1], jumlah));
  }
  return out;
}

/// Meter per piksel pada lintang dan zoom tertentu.
double meterPerPiksel(double lat, double zoom) =>
    156543.03392 * math.cos(lat * math.pi / 180) / math.pow(2.0, zoom);

/// Memilih label yang layak ditampilkan: terlihat di layar, garisnya cukup panjang di layar,
/// dan tidak menumpuk (satu label per sel kisi). Yang terpanjang didahulukan.
List<LabelGaris> pilihLabel(
  List<LabelGaris> semua,
  double zoom, {
  required double selatan,
  required double utara,
  required double barat,
  required double timur,
  int maks = 120,
  double minPanjangPx = 70,
  double lebarSelPx = 120,
  double tinggiSelPx = 16,
}) {
  final kandidat = <LabelGaris>[];
  final margin = 0.0005;
  for (final l in semua) {
    if (l.lat < selatan - margin || l.lat > utara + margin || l.lon < barat - margin || l.lon > timur + margin) continue;
    if (l.panjangM / meterPerPiksel(l.lat, zoom) < minPanjangPx) continue;
    kandidat.add(l);
  }
  kandidat.sort((a, b) => b.panjangM.compareTo(a.panjangM));
  final dipakai = <int>{};
  final out = <LabelGaris>[];
  for (final l in kandidat) {
    final p = pikselDunia(l.lat, l.lon, zoom);
    final cx = (p[0] / lebarSelPx).floor();
    final cy = (p[1] / tinggiSelPx).floor();
    final kunci = cx * 10000000 + cy;
    if (dipakai.contains(kunci)) continue;
    dipakai.add(kunci);
    out.add(l);
    if (out.length >= maks) break;
  }
  return out;
}
