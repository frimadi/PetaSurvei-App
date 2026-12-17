// [FITUR: Label per lapisan]  Menyusun label untuk lapisan impor (satu atribut per lapisan). Logika murni.
import 'data_peta.dart';
import 'gaya_peta.dart';
import 'impor.dart';

const kunciPanjang = '#panjang';
const kunciNomor = '#nomor';

class OpsiLabel {
  final String kunci; // '' = nama otomatis; '#panjang', '#nomor' = nilai buatan; selain itu nama kolom atribut
  final String teks;
  const OpsiLabel(this.kunci, this.teks);
}

/// Pilihan sumber label: nama otomatis, tiap kolom atribut, panjang (untuk garis/poligon), dan nomor urut.
List<OpsiLabel> opsiLabel(List<FiturImpor> fitur, {int maksKolom = 60}) {
  final kolom = <String>[];
  var adaPanjang = false;
  for (final f in fitur.take(500)) {
    if (f.jenis != 'titik') adaPanjang = true;
    for (final k in f.atribut.keys) {
      if (kolom.length >= maksKolom) break;
      if (!kolom.contains(k)) kolom.add(k);
    }
  }
  return [
    const OpsiLabel('', 'Nama (otomatis)'),
    for (final k in kolom) OpsiLabel(k, k),
    if (adaPanjang) const OpsiLabel(kunciPanjang, 'Panjang (dihitung)'),
    const OpsiLabel(kunciNomor, 'Nomor urut'),
  ];
}

/// Kunci yang masih sah untuk lapisan ini; bila tidak (kolom hilang), kembali ke nama otomatis.
String kunciLabelSah(String kunci, List<FiturImpor> fitur) {
  if (kunci.isEmpty) return '';
  for (final o in opsiLabel(fitur)) {
    if (o.kunci == kunci) return kunci;
  }
  return '';
}

double _panjangDatar(List<double> b, {bool tutup = false}) {
  var m = 0.0;
  for (var i = 0; i + 3 < b.length; i += 2) {
    m += jarakMeter(b[i + 1], b[i], b[i + 3], b[i + 2]);
  }
  if (tutup && b.length >= 6) m += jarakMeter(b[b.length - 1], b[b.length - 2], b[1], b[0]);
  return m;
}

double panjangFitur(FiturImpor f) {
  if (f.jenis == 'titik') return 0;
  var m = 0.0;
  for (final b in f.bagian) {
    m += _panjangDatar(b, tutup: f.jenis == 'poligon');
  }
  return m;
}

/// Teks label sebuah fitur. [nomor] dimulai dari 1. Kosong berarti tidak diberi label.
String teksLabel(FiturImpor f, String kunci, int nomor) {
  if (kunci == kunciNomor) return '$nomor';
  if (kunci == kunciPanjang) {
    final m = panjangFitur(f);
    return m <= 0 ? '' : teksJarak(m);
  }
  if (kunci.isEmpty) return f.nama.trim();
  return (f.atribut[kunci] ?? '').trim();
}

/// Label semua fitur sebuah lapisan. Titik diberi label di dekat ikonnya, garis di tengah bagian terpanjang,
/// poligon di pusat kotak batasnya.
List<LabelGaris> labelLapisan(List<FiturImpor> fitur, String kunci, {int? warna}) {
  final out = <LabelGaris>[];
  for (var n = 0; n < fitur.length; n++) {
    final f = fitur[n];
    if (f.bagian.isEmpty) continue;
    final teks = teksLabel(f, kunci, n + 1);
    if (teks.isEmpty) continue;
    if (f.jenis == 'titik') {
      final b = f.bagian.first;
      if (b.length < 2) continue;
      out.add(LabelGaris(teks, b[1], b[0], 1e7, titik: true, warna: warna));
    } else if (f.jenis == 'poligon') {
      final b = f.bagian.first;
      if (b.length < 6) continue;
      var x1 = double.infinity, y1 = double.infinity, x2 = -double.infinity, y2 = -double.infinity;
      for (var i = 0; i + 1 < b.length; i += 2) {
        if (b[i] < x1) x1 = b[i];
        if (b[i] > x2) x2 = b[i];
        if (b[i + 1] < y1) y1 = b[i + 1];
        if (b[i + 1] > y2) y2 = b[i + 1];
      }
      final lebar = jarakMeter((y1 + y2) / 2, x1, (y1 + y2) / 2, x2);
      final tinggi = jarakMeter(y1, (x1 + x2) / 2, y2, (x1 + x2) / 2);
      out.add(LabelGaris(teks, (y1 + y2) / 2, (x1 + x2) / 2, lebar > tinggi ? lebar : tinggi, warna: warna));
    } else {
      List<double>? terbaik;
      var maks = -1.0, jumlah = 0.0;
      for (final b in f.bagian) {
        final p = _panjangDatar(b);
        jumlah += p;
        if (p > maks) {
          maks = p;
          terbaik = b;
        }
      }
      if (terbaik == null || terbaik.length < 4) continue;
      final t = titikTengah(terbaik);
      out.add(LabelGaris(teks, t[0], t[1], jumlah, warna: warna));
    }
  }
  return out;
}
