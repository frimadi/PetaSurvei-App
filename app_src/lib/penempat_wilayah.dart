// [FITUR: Filter foto di peta]  Menentukan kecamatan dan desa sebuah titik. Logika murni.
import 'data_peta.dart';
import 'filter_titik.dart';

class _Cincin {
  final String nama;
  final List<double> c; // datar [lon, lat, ...]
  final double x1, y1, x2, y2;
  const _Cincin(this.nama, this.c, this.x1, this.y1, this.x2, this.y2);
  double get luas => (x2 - x1) * (y2 - y1);
}

bool titikDiCincin(double lat, double lon, List<double> c) {
  var di = false;
  for (var i = 0, j = c.length - 2; i + 1 < c.length; j = i, i += 2) {
    final xi = c[i], yi = c[i + 1], xj = c[j], yj = c[j + 1];
    if (((yi > lat) != (yj > lat)) && (lon < (xj - xi) * (lat - yi) / (yj - yi) + xi)) di = !di;
  }
  return di;
}

/// Kecamatan dari poligon (akurat); desa dari titik desa terdekat dalam kecamatan itu (perkiraan, seperti website).
class PenempatWilayah {
  final List<TitikDesa> desa;
  final List<_Cincin> _cincin = [];
  final Map<String, TempatTitik> _cache = {};

  PenempatWilayah(List<Kecamatan> kec, this.desa) {
    for (final k in kec) {
      final c = k.cincin;
      if (c.length < 6) continue;
      var x1 = double.infinity, y1 = double.infinity, x2 = -double.infinity, y2 = -double.infinity;
      for (var i = 0; i + 1 < c.length; i += 2) {
        if (c[i] < x1) x1 = c[i];
        if (c[i] > x2) x2 = c[i];
        if (c[i + 1] < y1) y1 = c[i + 1];
        if (c[i + 1] > y2) y2 = c[i + 1];
      }
      _cincin.add(_Cincin(k.nama, c, x1, y1, x2, y2));
    }
  }

  TempatTitik hitung(double lat, double lon) {
    // Bila beberapa cincin memuat titik (pulau/lubang), pilih yang kotak batasnya terkecil.
    _Cincin? terbaik;
    for (final r in _cincin) {
      if (lon < r.x1 || lon > r.x2 || lat < r.y1 || lat > r.y2) continue;
      if (!titikDiCincin(lat, lon, r.c)) continue;
      if (terbaik == null || r.luas < terbaik.luas) terbaik = r;
    }
    var kec = terbaik?.nama ?? '';
    TitikDesa? dekat;
    var jarak = double.infinity;
    for (final d in desa) {
      if (kec.isNotEmpty && d.kec.toLowerCase() != kec.toLowerCase()) continue;
      final j = jarakMeter(lat, lon, d.lat, d.lon);
      if (j < jarak) {
        jarak = j;
        dekat = d;
      }
    }
    if (kec.isEmpty) {
      // Di luar semua poligon: pakai desa terdekat bila cukup dekat (3 km).
      if (dekat != null && jarak <= 3000) {
        kec = dekat.kec;
      } else {
        return const TempatTitik('', '');
      }
    }
    return TempatTitik(kec, dekat?.nama ?? '');
  }

  TempatTitik tempat(TitikPeta t) => _cache.putIfAbsent(t.id, () => hitung(t.lat, t.lon));

  Map<String, TempatTitik> petaUntuk(List<TitikPeta> d) => {for (final t in d) t.id: tempat(t)};
}
