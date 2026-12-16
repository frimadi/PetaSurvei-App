// [FITUR: Impor berkas (GeoJSON/GPX/KML)]  Logika murni (tanpa Flutter) agar bisa diuji.
import 'dart:convert';
import 'dart:math' as math;
import 'data_peta.dart';
import 'xml_mini.dart';

/// Batas ukuran berkas impor.
const batasImporByte = 5 * 1024 * 1024;

/// Satu objek hasil impor. Koordinat disimpan datar [lon, lat, lon, lat, ...] per bagian.
/// jenis: 'titik' (satu bagian berisi satu pasang), 'garis' (satu atau lebih bagian), 'poligon' (satu atau lebih cincin).
class FiturImpor {
  final String jenis;
  final String nama;
  final Map<String, String> atribut;
  final List<List<double>> bagian;
  const FiturImpor(this.jenis, this.nama, this.atribut, this.bagian);

  Map<String, dynamic> toJson() => {'j': jenis, 'n': nama, 'a': atribut, 'b': bagian};

  static FiturImpor? dari(Map j) {
    try {
      final b = <List<double>>[
        for (final x in (j['b'] as List)) [for (final v in (x as List)) (v as num).toDouble()],
      ];
      if (b.isEmpty) return null;
      final a = <String, String>{};
      final am = j['a'];
      if (am is Map) {
        am.forEach((k, v) => a[k.toString()] = (v ?? '').toString());
      }
      return FiturImpor((j['j'] ?? '').toString(), (j['n'] ?? '').toString(), a, b);
    } catch (_) {
      return null;
    }
  }
}

class HasilImpor {
  final String format; // geojson | gpx | kml
  final String nama; // nama lapisan (dari berkas bila ada)
  final List<FiturImpor> fitur;
  const HasilImpor(this.format, this.nama, this.fitur);

  int get jumlahTitik => fitur.where((f) => f.jenis == 'titik').length;
  int get jumlahGaris => fitur.where((f) => f.jenis == 'garis').length;
  int get jumlahPoligon => fitur.where((f) => f.jenis == 'poligon').length;
}

class GalatImpor implements Exception {
  final String pesan;
  GalatImpor(this.pesan);
  @override
  String toString() => pesan;
}

bool _wgs84(double lon, double lat) => lon.isFinite && lat.isFinite && lon >= -180 && lon <= 180 && lat >= -90 && lat <= 90;

String _tanpaEkstensi(String nama) {
  final i = nama.lastIndexOf('.');
  return i > 0 ? nama.substring(0, i) : nama;
}

/// Menentukan format dari nama berkas dan isi, lalu mengurai. Melempar [GalatImpor] dengan pesan yang bisa dibaca pengguna.
HasilImpor uraiBerkas(String namaBerkas, String isi) {
  final n = namaBerkas.toLowerCase();
  final awal = isi.trimLeft();
  try {
    if (n.endsWith('.gpx') || (awal.startsWith('<') && awal.contains('<gpx'))) {
      return uraiGpx(isi, namaBerkas);
    }
    if (n.endsWith('.kml') || (awal.startsWith('<') && awal.contains('<kml'))) {
      return uraiKml(isi, namaBerkas);
    }
    if (n.endsWith('.kmz')) {
      throw GalatImpor('KMZ belum didukung. Simpan ulang sebagai KML atau GeoJSON.');
    }
    if (n.endsWith('.shp') || n.endsWith('.zip')) {
      throw GalatImpor('Shapefile belum didukung. Ubah ke GeoJSON lewat QGIS (Export > Save Features As).');
    }
    if (n.endsWith('.json') || n.endsWith('.geojson') || awal.startsWith('{')) {
      return uraiGeoJson(isi, namaBerkas);
    }
  } on GalatImpor {
    rethrow;
  } on GalatXml catch (e) {
    throw GalatImpor('Berkas XML rusak: ${e.pesan}');
  } on FormatException {
    throw GalatImpor('Isi berkas tidak bisa dibaca (format rusak).');
  }
  throw GalatImpor('Format tidak dikenali. Pakai GeoJSON, GPX, atau KML.');
}

// ---------- GeoJSON ----------

HasilImpor uraiGeoJson(String teks, [String namaBerkas = 'GeoJSON']) {
  final j = jsonDecode(teks);
  if (j is! Map) throw GalatImpor('GeoJSON harus berupa objek.');
  final out = <FiturImpor>[];
  var diluar = 0;

  List<double>? pasang(dynamic p) {
    if (p is! List || p.length < 2 || p[0] is! num || p[1] is! num) return null;
    final lon = (p[0] as num).toDouble(), lat = (p[1] as num).toDouble();
    if (!_wgs84(lon, lat)) {
      diluar++;
      return null;
    }
    return [lon, lat];
  }

  List<double> rangkaian(dynamic l) {
    final d = <double>[];
    if (l is List) {
      for (final p in l) {
        final x = pasang(p);
        if (x != null) d.addAll(x);
      }
    }
    return d;
  }

  void geometri(dynamic g, String nama, Map<String, String> atr) {
    if (g is! Map) return;
    final tipe = g['type'];
    final k = g['coordinates'];
    switch (tipe) {
      case 'Point':
        final x = pasang(k);
        if (x != null) out.add(FiturImpor('titik', nama, atr, [x]));
        break;
      case 'MultiPoint':
        if (k is List) {
          for (final p in k) {
            final x = pasang(p);
            if (x != null) out.add(FiturImpor('titik', nama, atr, [x]));
          }
        }
        break;
      case 'LineString':
        final d = rangkaian(k);
        if (d.length >= 4) out.add(FiturImpor('garis', nama, atr, [d]));
        break;
      case 'MultiLineString':
        if (k is List) {
          final b = <List<double>>[];
          for (final l in k) {
            final d = rangkaian(l);
            if (d.length >= 4) b.add(d);
          }
          if (b.isNotEmpty) out.add(FiturImpor('garis', nama, atr, b));
        }
        break;
      case 'Polygon':
        if (k is List) {
          final b = <List<double>>[];
          for (final c in k) {
            final d = rangkaian(c);
            if (d.length >= 6) b.add(d);
          }
          if (b.isNotEmpty) out.add(FiturImpor('poligon', nama, atr, b));
        }
        break;
      case 'MultiPolygon':
        if (k is List) {
          for (final pol in k) {
            if (pol is! List) continue;
            final b = <List<double>>[];
            for (final c in pol) {
              final d = rangkaian(c);
              if (d.length >= 6) b.add(d);
            }
            if (b.isNotEmpty) out.add(FiturImpor('poligon', nama, atr, b));
          }
        }
        break;
      case 'GeometryCollection':
        final gs = g['geometries'];
        if (gs is List) {
          for (final x in gs) {
            geometri(x, nama, atr);
          }
        }
        break;
    }
  }

  void fitur(dynamic f) {
    if (f is! Map) return;
    final tipe = f['type'];
    if (tipe == 'Feature') {
      final p = f['properties'];
      final atr = <String, String>{};
      var nama = '';
      if (p is Map) {
        p.forEach((k, v) {
          if (v == null || v is Map || v is List) return;
          atr[k.toString()] = v.toString();
        });
        for (final kunci in const ['name', 'Name', 'NAME', 'nama', 'Nama', 'NAMA', 'n', 'title']) {
          final v = atr[kunci];
          if (v != null && v.trim().isNotEmpty) {
            nama = v.trim();
            break;
          }
        }
      }
      geometri(f['geometry'], nama, atr);
    } else if (tipe == 'FeatureCollection') {
      final fs = f['features'];
      if (fs is List) {
        for (final x in fs) {
          fitur(x);
        }
      }
    } else {
      geometri(f, '', {});
    }
  }

  fitur(j);
  if (out.isEmpty) {
    if (diluar > 0) {
      throw GalatImpor('Koordinat bukan lintang/bujur (WGS84). Ubah ke EPSG:4326 di QGIS lalu impor ulang.');
    }
    throw GalatImpor('Tidak ada titik, garis, atau poligon di berkas ini.');
  }
  return HasilImpor('geojson', _tanpaEkstensi(namaBerkas), out);
}

// ---------- GPX ----------

HasilImpor uraiGpx(String teks, [String namaBerkas = 'GPX']) {
  final akar = uraiXml(teks);
  if (akar.nama != 'gpx') throw GalatImpor('Bukan berkas GPX.');
  final out = <FiturImpor>[];

  Map<String, String> atr(SimpulXml e) {
    final a = <String, String>{};
    for (final k in const ['desc', 'cmt', 'ele', 'time', 'sym', 'type']) {
      final v = e.teksAnak(k);
      if (v.isNotEmpty) a[k] = v;
    }
    return a;
  }

  List<double>? titik(SimpulXml e) {
    final lat = double.tryParse(e.atribut['lat'] ?? ''), lon = double.tryParse(e.atribut['lon'] ?? '');
    if (lat == null || lon == null || !_wgs84(lon, lat)) return null;
    return [lon, lat];
  }

  for (final w in akar.anakDengan('wpt')) {
    final p = titik(w);
    if (p != null) out.add(FiturImpor('titik', w.teksAnak('name'), atr(w), [p]));
  }
  for (final r in akar.anakDengan('rte')) {
    final d = <double>[];
    for (final p in r.anakDengan('rtept')) {
      final x = titik(p);
      if (x != null) d.addAll(x);
    }
    if (d.length >= 4) out.add(FiturImpor('garis', r.teksAnak('name'), atr(r), [d]));
  }
  for (final t in akar.anakDengan('trk')) {
    final b = <List<double>>[];
    for (final seg in t.anakDengan('trkseg')) {
      final d = <double>[];
      for (final p in seg.anakDengan('trkpt')) {
        final x = titik(p);
        if (x != null) d.addAll(x);
      }
      if (d.length >= 4) b.add(d);
    }
    if (b.isNotEmpty) out.add(FiturImpor('garis', t.teksAnak('name'), atr(t), b));
  }
  if (out.isEmpty) throw GalatImpor('Tidak ada waypoint, rute, atau trek di berkas GPX ini.');
  final nama = akar.anakPertama('metadata')?.teksAnak('name') ?? '';
  return HasilImpor('gpx', nama.isNotEmpty ? nama : _tanpaEkstensi(namaBerkas), out);
}

// ---------- KML ----------

List<double> _koordinatKml(String s) {
  final d = <double>[];
  for (final t in s.trim().split(RegExp(r'\s+'))) {
    if (t.isEmpty) continue;
    final p = t.split(',');
    if (p.length < 2) continue;
    final lon = double.tryParse(p[0]), lat = double.tryParse(p[1]);
    if (lon == null || lat == null || !_wgs84(lon, lat)) continue;
    d
      ..add(lon)
      ..add(lat);
  }
  return d;
}

HasilImpor uraiKml(String teks, [String namaBerkas = 'KML']) {
  final akar = uraiXml(teks);
  if (akar.nama != 'kml') throw GalatImpor('Bukan berkas KML.');
  final out = <FiturImpor>[];

  void geometri(SimpulXml g, String nama, Map<String, String> a) {
    switch (g.nama) {
      case 'point':
        final c = _koordinatKml(g.turunan('coordinates').map((e) => e.teks).join(' '));
        if (c.length >= 2) out.add(FiturImpor('titik', nama, a, [c.sublist(0, 2)]));
        break;
      case 'linestring':
        final c = _koordinatKml(g.turunan('coordinates').map((e) => e.teks).join(' '));
        if (c.length >= 4) out.add(FiturImpor('garis', nama, a, [c]));
        break;
      case 'polygon':
        final b = <List<double>>[];
        for (final c in g.turunan('coordinates')) {
          final d = _koordinatKml(c.teks);
          if (d.length >= 6) b.add(d);
        }
        if (b.isNotEmpty) out.add(FiturImpor('poligon', nama, a, b));
        break;
      case 'multigeometry':
        for (final x in g.anak) {
          geometri(x, nama, a);
        }
        break;
    }
  }

  for (final pm in akar.turunan('placemark')) {
    final a = <String, String>{};
    final desk = pm.teksAnak('description');
    if (desk.isNotEmpty) a['description'] = desk;
    for (final d in pm.turunan('data')) {
      final k = d.atribut['name'] ?? '';
      final v = d.teksAnak('value');
      if (k.isNotEmpty && v.isNotEmpty) a[k] = v;
    }
    for (final d in pm.turunan('simpledata')) {
      final k = d.atribut['name'] ?? '';
      if (k.isNotEmpty && d.teks.isNotEmpty) a[k] = d.teks;
    }
    final nama = pm.teksAnak('name');
    for (final g in pm.anak) {
      if (const {'point', 'linestring', 'polygon', 'multigeometry'}.contains(g.nama)) geometri(g, nama, a);
    }
  }
  if (out.isEmpty) throw GalatImpor('Tidak ada titik, garis, atau poligon di berkas KML ini.');
  var nama = '';
  for (final e in [akar.anakPertama('document'), akar]) {
    final v = e?.teksAnak('name') ?? '';
    if (v.isNotEmpty) {
      nama = v;
      break;
    }
  }
  return HasilImpor('kml', nama.isNotEmpty ? nama : _tanpaEkstensi(namaBerkas), out);
}

/// Untuk compute(): [namaBerkas, isi] -> JSON teks hasil, atau melempar GalatImpor.
String uraiBerkasKeJson(List<String> a) {
  final h = uraiBerkas(a[0], a[1]);
  return jsonEncode({
    'format': h.format,
    'nama': h.nama,
    'fitur': [for (final f in h.fitur) f.toJson()],
  });
}

HasilImpor hasilDariJson(String teks) {
  final j = jsonDecode(teks) as Map;
  final fitur = <FiturImpor>[];
  for (final e in (j['fitur'] as List)) {
    if (e is Map) {
      final f = FiturImpor.dari(e);
      if (f != null) fitur.add(f);
    }
  }
  return HasilImpor((j['format'] ?? '').toString(), (j['nama'] ?? '').toString(), fitur);
}

// ---------- Ketuk: cari objek terdekat ----------

/// Jarak titik ke ruas garis (meter), aproksimasi bidang datar lokal. Cukup akurat untuk puluhan meter.
double jarakKeSegmen(double lat, double lon, double lat1, double lon1, double lat2, double lon2) {
  final k = math.cos(lat * math.pi / 180);
  const m = 111320.0;
  final px = lon * k * m, py = lat * m;
  final ax = lon1 * k * m, ay = lat1 * m;
  final bx = lon2 * k * m, by = lat2 * m;
  final dx = bx - ax, dy = by - ay;
  final l2 = dx * dx + dy * dy;
  var t = l2 == 0 ? 0.0 : ((px - ax) * dx + (py - ay) * dy) / l2;
  t = t.clamp(0.0, 1.0).toDouble();
  final cx = ax + t * dx, cy = ay + t * dy;
  return math.sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
}

bool _didalamCincin(double lat, double lon, List<double> c) {
  var di = false;
  for (var i = 0, j = c.length - 2; i + 1 < c.length; j = i, i += 2) {
    final xi = c[i], yi = c[i + 1], xj = c[j], yj = c[j + 1];
    if (((yi > lat) != (yj > lat)) && (lon < (xj - xi) * (lat - yi) / (yj - yi) + xi)) di = !di;
  }
  return di;
}

/// Objek terdekat dari (lat, lon) dalam [toleransiM]. Titik dan garis dinilai dari jaraknya, poligon dari
/// jarak ke tepinya atau bila ketukan jatuh di dalamnya. Null bila tidak ada.
FiturImpor? fiturTerdekat(List<FiturImpor> daftar, double lat, double lon, double toleransiM) {
  FiturImpor? terbaik;
  var jarakTerbaik = double.infinity;
  for (final f in daftar) {
    var jarak = double.infinity;
    if (f.jenis == 'titik') {
      final b = f.bagian.first;
      if (b.length >= 2) jarak = jarakMeter(lat, lon, b[1], b[0]);
    } else {
      for (final b in f.bagian) {
        for (var i = 0; i + 3 < b.length; i += 2) {
          final s = jarakKeSegmen(lat, lon, b[i + 1], b[i], b[i + 3], b[i + 2]);
          if (s < jarak) jarak = s;
        }
      }
      if (f.jenis == 'poligon' && f.bagian.isNotEmpty && _didalamCincin(lat, lon, f.bagian.first)) {
        jarak = math.min(jarak, toleransiM * 0.9);
      }
    }
    if (jarak <= toleransiM && jarak < jarakTerbaik) {
      jarakTerbaik = jarak;
      terbaik = f;
    }
  }
  return terbaik;
}

/// Batas [lonMin, latMin, lonMax, latMax] seluruh objek, atau null bila kosong.
List<double>? batasFitur(List<FiturImpor> daftar) {
  var x1 = double.infinity, y1 = double.infinity, x2 = -double.infinity, y2 = -double.infinity;
  for (final f in daftar) {
    for (final b in f.bagian) {
      for (var i = 0; i + 1 < b.length; i += 2) {
        x1 = math.min(x1, b[i]);
        x2 = math.max(x2, b[i]);
        y1 = math.min(y1, b[i + 1]);
        y2 = math.max(y2, b[i + 1]);
      }
    }
  }
  if (!x1.isFinite || !y1.isFinite || !x2.isFinite || !y2.isFinite) return null;
  return [x1, y1, x2, y2];
}
