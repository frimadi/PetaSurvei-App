// [FITUR: Ketuk trase SK]  Mencari ruas SK yang diketuk. Logika murni.
import 'data_peta.dart';
import 'impor.dart' show jarakKeSegmen;

/// Ruas-ruas dalam [tolM] meter dari (lat, lon), terdekat dulu (maksimal [maks]).
List<MapEntry<Garis, double>> garisDekat(List<Garis> d, double lat, double lon, double tolM, {int maks = 6}) {
  final tolDeg = tolM / 111000.0 * 1.6 + 0.00002; // untuk penyaring kasar (bujur diperlebar oleh faktor 1.6)
  final out = <MapEntry<Garis, double>>[];
  for (final g in d) {
    var terbaik = double.infinity;
    for (final b in g.bagian) {
      for (var i = 0; i + 3 < b.length; i += 2) {
        final x1 = b[i], y1 = b[i + 1], x2 = b[i + 2], y2 = b[i + 3];
        if ((y1 > lat + tolDeg && y2 > lat + tolDeg) || (y1 < lat - tolDeg && y2 < lat - tolDeg)) continue;
        if ((x1 > lon + tolDeg && x2 > lon + tolDeg) || (x1 < lon - tolDeg && x2 < lon - tolDeg)) continue;
        final s = jarakKeSegmen(lat, lon, y1, x1, y2, x2);
        if (s < terbaik) terbaik = s;
      }
    }
    if (terbaik <= tolM) out.add(MapEntry(g, terbaik));
  }
  out.sort((a, b) => a.value.compareTo(b.value));
  return out.length > maks ? out.sublist(0, maks) : out;
}

/// Panjang seluruh bagian ruas (meter) dari geometrinya.
double panjangGaris(Garis g) {
  var m = 0.0;
  for (final b in g.bagian) {
    for (var i = 0; i + 3 < b.length; i += 2) {
      m += jarakMeter(b[i + 1], b[i], b[i + 3], b[i + 2]);
    }
  }
  return m;
}
