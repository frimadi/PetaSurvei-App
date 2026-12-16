// [FITUR: Cluster titik foto]  Logika murni (tanpa Flutter) agar bisa diuji.
import 'dart:math' as math;
import 'data_peta.dart';

/// Satu kelompok titik pada tingkat zoom tertentu. Bila hanya satu anggota, digambar sebagai titik biasa.
class Klaster {
  final double lat;
  final double lon;
  final List<TitikPeta> anggota;
  const Klaster(this.lat, this.lon, this.anggota);
  bool get tunggal => anggota.length == 1;
}

/// Koordinat piksel dunia (proyeksi Web Mercator) pada zoom tertentu.
List<double> pikselDunia(double lat, double lon, double zoom) {
  final ukuran = 256.0 * math.pow(2.0, zoom);
  final s = math.sin(lat.clamp(-85.0511, 85.0511) * math.pi / 180);
  final x = (lon + 180) / 360 * ukuran;
  final y = (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * ukuran;
  return [x, y];
}

/// Mengelompokkan titik yang berdekatan di layar (kisi piksel), mirip markerCluster di website (radius 40 px).
/// Pada zoom >= [zoomTanpaKlaster] semua titik digambar sendiri-sendiri.
List<Klaster> klasterkan(
  List<TitikPeta> titik,
  double zoom, {
  double radiusPx = 40,
  double zoomTanpaKlaster = 18,
}) {
  if (titik.isEmpty) return const [];
  if (zoom >= zoomTanpaKlaster) {
    return [for (final t in titik) Klaster(t.lat, t.lon, [t])];
  }
  final sel = <int, List<TitikPeta>>{};
  for (final t in titik) {
    final p = pikselDunia(t.lat, t.lon, zoom);
    final cx = (p[0] / radiusPx).floor();
    final cy = (p[1] / radiusPx).floor();
    final kunci = cx * 10000000 + cy;
    (sel[kunci] ??= <TitikPeta>[]).add(t);
  }
  final out = <Klaster>[];
  for (final daftar in sel.values) {
    var la = 0.0, lo = 0.0;
    for (final t in daftar) {
      la += t.lat;
      lo += t.lon;
    }
    out.add(Klaster(la / daftar.length, lo / daftar.length, daftar));
  }
  return out;
}
