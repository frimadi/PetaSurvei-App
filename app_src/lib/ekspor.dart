// [FITUR: Ekspor data]  Pembuat berkas GPX, KML, GeoJSON, CSV (tanpa Flutter) agar bisa diuji.
import 'dart:convert';
import 'dart:math' as math;
import 'data_peta.dart';
import 'keterangan.dart';
import 'trase.dart';

/// Data yang akan diekspor.
class PaketEkspor {
  final List<TitikPeta> titik;
  final List<Keterangan> keterangan;
  final List<Trase> trase;
  const PaketEkspor({this.titik = const [], this.keterangan = const [], this.trase = const []});
  bool get kosong => titik.isEmpty && keterangan.isEmpty && trase.isEmpty;
}

String _x(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');

String _nm(TitikPeta t) {
  final r = t.ruas.trim().isEmpty ? 'Titik survei' : t.ruas.trim();
  return t.sta.isEmpty ? r : '$r STA ${t.sta}';
}

String _ket(TitikPeta t) => [
      if (t.kondisi.isNotEmpty) 'Kondisi: ${t.kondisi}',
      if (t.idRuas.isNotEmpty) 'ID ruas: ${t.idRuas}',
      if (t.petugas.isNotEmpty) 'Petugas: ${t.petugas}',
      if (t.waktu.isNotEmpty) 'Waktu: ${t.waktu}',
      'Arah: ${t.bearing}°',
      if (t.catatan.trim().isNotEmpty) 'Catatan: ${t.catatan.trim()}',
    ].join('\n');

String _ketK(Keterangan k) => ['Jenis: ${k.jenis}', if (k.catatan.trim().isNotEmpty) 'Catatan: ${k.catatan.trim()}'].join('\n');

/// Waktu ISO lokal -> UTC ISO ("Z") untuk GPX. Bila tidak terbaca, dikembalikan apa adanya.
String waktuUtc(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return d.toUtc().toIso8601String().replaceFirst(RegExp(r'\.\d+Z$'), 'Z');
}

String _utcMs(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String().replaceFirst(RegExp(r'\.\d+Z$'), 'Z');

String eksporGpx(PaketEkspor p) {
  final b = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln('<gpx version="1.1" creator="Survei Jalan" xmlns="http://www.topografix.com/GPX/1/1">');
  for (final t in p.titik) {
    b
      ..writeln('  <wpt lat="${t.lat}" lon="${t.lon}">')
      ..writeln('    <name>${_x(_nm(t))}</name>')
      ..writeln('    <desc>${_x(_ket(t))}</desc>');
    if (t.waktu.isNotEmpty) b.writeln('    <time>${_x(waktuUtc(t.waktu))}</time>');
    b
      ..writeln('    <type>Survei</type>')
      ..writeln('  </wpt>');
  }
  for (final k in p.keterangan) {
    b
      ..writeln('  <wpt lat="${k.lat}" lon="${k.lon}">')
      ..writeln('    <name>${_x(k.nama.isEmpty ? k.jenis : k.nama)}</name>')
      ..writeln('    <desc>${_x(_ketK(k))}</desc>');
    if (k.waktu.isNotEmpty) b.writeln('    <time>${_x(waktuUtc(k.waktu))}</time>');
    b
      ..writeln('    <type>${_x(k.jenis)}</type>')
      ..writeln('  </wpt>');
  }
  for (final r in p.trase) {
    if (r.titik.isEmpty) continue;
    b
      ..writeln('  <trk>')
      ..writeln('    <name>${_x(r.nama)}</name>')
      ..writeln('    <trkseg>');
    for (final t in r.titik) {
      b.writeln('      <trkpt lat="${t.lat}" lon="${t.lon}"><time>${_utcMs(t.waktuMs)}</time></trkpt>');
    }
    b
      ..writeln('    </trkseg>')
      ..writeln('  </trk>');
  }
  b.writeln('</gpx>');
  return b.toString();
}

String eksporKml(PaketEkspor p) {
  final b = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln('<kml xmlns="http://www.opengis.net/kml/2.2">')
    ..writeln('<Document>')
    ..writeln('  <name>Survei Jalan</name>');
  if (p.titik.isNotEmpty) {
    b.writeln('  <Folder><name>Titik survei</name>');
    for (final t in p.titik) {
      b
        ..writeln('    <Placemark>')
        ..writeln('      <name>${_x(_nm(t))}</name>')
        ..writeln('      <description>${_x(_ket(t))}</description>')
        ..writeln('      <Point><coordinates>${t.lon},${t.lat},0</coordinates></Point>')
        ..writeln('    </Placemark>');
    }
    b.writeln('  </Folder>');
  }
  if (p.keterangan.isNotEmpty) {
    b.writeln('  <Folder><name>Titik keterangan</name>');
    for (final k in p.keterangan) {
      b
        ..writeln('    <Placemark>')
        ..writeln('      <name>${_x(k.nama.isEmpty ? k.jenis : k.nama)}</name>')
        ..writeln('      <description>${_x(_ketK(k))}</description>')
        ..writeln('      <Point><coordinates>${k.lon},${k.lat},0</coordinates></Point>')
        ..writeln('    </Placemark>');
    }
    b.writeln('  </Folder>');
  }
  if (p.trase.isNotEmpty) {
    b.writeln('  <Folder><name>Trase rekaman</name>');
    for (final r in p.trase) {
      if (r.titik.length < 2) continue;
      b
        ..writeln('    <Placemark>')
        ..writeln('      <name>${_x(r.nama)}</name>')
        ..writeln('      <LineString><tessellate>1</tessellate><coordinates>')
        ..writeln(r.titik.map((t) => '${t.lon},${t.lat},0').join(' '))
        ..writeln('      </coordinates></LineString>')
        ..writeln('    </Placemark>');
    }
    b.writeln('  </Folder>');
  }
  b
    ..writeln('</Document>')
    ..writeln('</kml>');
  return b.toString();
}

String eksporGeoJson(PaketEkspor p) {
  final f = <Map<String, dynamic>>[];
  for (final t in p.titik) {
    f.add({
      'type': 'Feature',
      'properties': {
        'jenis': 'survei',
        'id': t.id,
        'nama': _nm(t),
        'ruas': t.ruas,
        'id_ruas': t.idRuas,
        'sta': t.sta,
        'kondisi': t.kondisi,
        'petugas': t.petugas,
        'waktu': t.waktu,
        'arah': t.bearing,
        'catatan': t.catatan,
      },
      'geometry': {'type': 'Point', 'coordinates': [t.lon, t.lat]},
    });
  }
  for (final k in p.keterangan) {
    f.add({
      'type': 'Feature',
      'properties': {'jenis': 'keterangan', 'id': k.id, 'nama': k.nama, 'tipe': k.jenis, 'catatan': k.catatan, 'waktu': k.waktu},
      'geometry': {'type': 'Point', 'coordinates': [k.lon, k.lat]},
    });
  }
  for (final r in p.trase) {
    if (r.titik.length < 2) continue;
    f.add({
      'type': 'Feature',
      'properties': {
        'jenis': 'trase',
        'id': r.id,
        'nama': r.nama,
        'mulai': r.mulai,
        'selesai': r.selesai,
        'panjang_m': double.parse(r.jarakM.toStringAsFixed(1)),
      },
      'geometry': {
        'type': 'LineString',
        'coordinates': [for (final t in r.titik) [t.lon, t.lat]],
      },
    });
  }
  return const JsonEncoder.withIndent('  ').convert({'type': 'FeatureCollection', 'features': f});
}

// ---------- UTM (WGS84) ----------

class Utm {
  final int zona;
  final bool selatan;
  final double timur;
  final double utara;
  const Utm(this.zona, this.selatan, this.timur, this.utara);
  String get namaZona => '$zona${selatan ? 'S' : 'N'}';
}

double _pg(double v, int e) => math.pow(v, e).toDouble();

/// Lintang/bujur ke UTM WGS84 (deret Krüger). Zona dipilih otomatis dari bujur.
Utm keUtm(double lat, double lon, {int? zona}) {
  final z = zona ?? ((lon + 180) / 6).floor() + 1;
  const a = 6378137.0;
  const f = 1 / 298.257223563;
  const k0 = 0.9996;
  final e2 = f * (2 - f);
  final lon0 = ((z - 1) * 6 - 180 + 3) * math.pi / 180;
  final phi = lat * math.pi / 180;
  final lam = lon * math.pi / 180 - lon0;
  final sinPhi = math.sin(phi);
  final nu = a / math.sqrt(1 - e2 * sinPhi * sinPhi);
  final t = math.tan(phi);
  final c = e2 / (1 - e2) * math.cos(phi) * math.cos(phi);
  final aa = lam * math.cos(phi);
  final m = a *
      ((1 - e2 / 4 - 3 * e2 * e2 / 64 - 5 * e2 * e2 * e2 / 256) * phi -
          (3 * e2 / 8 + 3 * e2 * e2 / 32 + 45 * e2 * e2 * e2 / 1024) * math.sin(2 * phi) +
          (15 * e2 * e2 / 256 + 45 * e2 * e2 * e2 / 1024) * math.sin(4 * phi) -
          (35 * e2 * e2 * e2 / 3072) * math.sin(6 * phi));
  final double x = k0 *
          nu *
          (aa +
              (1 - t * t + c) * _pg(aa, 3) / 6 +
              (5 - 18 * t * t + t * t * t * t + 72 * c - 58 * e2 / (1 - e2)) * _pg(aa, 5) / 120) +
      500000.0;
  double y = k0 *
      (m +
          nu *
              t *
              (aa * aa / 2 +
                  (5 - t * t + 9 * c + 4 * c * c) * _pg(aa, 4) / 24 +
                  (61 - 58 * t * t + t * t * t * t + 600 * c - 330 * e2 / (1 - e2)) * _pg(aa, 6) / 720));
  final selatan = lat < 0;
  if (selatan) y += 10000000.0;
  return Utm(z, selatan, x, y);
}

// ---------- CSV ----------

String _c(Object? v) {
  final s = (v ?? '').toString();
  if (s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String _utmKolom(double lat, double lon, bool utm, {int? zona}) {
  if (!utm) return '';
  final u = keUtm(lat, lon, zona: zona);
  return ',${u.namaZona},${u.timur.toStringAsFixed(1)},${u.utara.toStringAsFixed(1)}';
}

/// CSV titik survei dan titik keterangan (satu tabel). Dengan [utm], ditambah kolom zona, timur, utara.
String eksporCsvTitik(PaketEkspor p, {bool utm = false}) {
  final b = StringBuffer('\uFEFF');
  b.writeln('jenis,id,nama,ruas,id_ruas,sta,kondisi,petugas,waktu,lat,lon,akurasi_m,arah,catatan${utm ? ',zona_utm,timur,utara' : ''}');
  for (final t in p.titik) {
    b.writeln([
          'survei',
          _c(t.id),
          _c(_nm(t)),
          _c(t.ruas),
          _c(t.idRuas),
          _c(t.sta),
          _c(t.kondisi),
          _c(t.petugas),
          _c(t.waktu),
          t.lat,
          t.lon,
          t.akurasi?.round() ?? '',
          t.bearing,
          _c(t.catatan),
        ].join(',') +
        _utmKolom(t.lat, t.lon, utm));
  }
  for (final k in p.keterangan) {
    b.writeln([
          'keterangan',
          _c(k.id),
          _c(k.nama),
          '',
          '',
          '',
          _c(k.jenis),
          '',
          _c(k.waktu),
          k.lat,
          k.lon,
          '',
          '',
          _c(k.catatan),
        ].join(',') +
        _utmKolom(k.lat, k.lon, utm));
  }
  return b.toString();
}

/// CSV titik-titik rekaman trase.
String eksporCsvTrase(List<Trase> daftar, {bool utm = false}) {
  final b = StringBuffer('\uFEFF');
  b.writeln('id_trase,nama,urut,waktu_utc,lat,lon,akurasi_m${utm ? ',zona_utm,timur,utara' : ''}');
  for (final r in daftar) {
    var i = 0;
    for (final t in r.titik) {
      i++;
      b.writeln('${_c(r.id)},${_c(r.nama)},$i,${_utcMs(t.waktuMs)},${t.lat},${t.lon},${t.akurasi.round()}${_utmKolom(t.lat, t.lon, utm)}');
    }
  }
  return b.toString();
}

/// Cadangan mentah (JSON) untuk titik keterangan dan trase.
String cadanganJson(List<Keterangan> k, List<Trase> r) => const JsonEncoder.withIndent('  ').convert({
      'aplikasi': 'Survei Jalan',
      'keterangan': [for (final e in k) e.toJson()],
      'trase': [for (final e in r) e.toJson()],
    });

/// Nama berkas aman dari teks bebas.
String namaBerkasAman(String s) {
  final t = s.trim().replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_').replaceAll(RegExp(r'_+'), '_');
  return t.isEmpty ? 'data' : (t.length > 40 ? t.substring(0, 40) : t);
}
