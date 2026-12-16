import 'dart:convert';
import 'dart:math' as math;

/// Model dan fungsi murni untuk tab Peta offline (tanpa paket Flutter, jadi mudah diuji).

/// Satu titik foto survei di peta (dari server Drive atau dari HP sendiri).
class TitikPeta {
  final String id;
  final String foto;
  final String fotoId; // ID berkas foto di Drive; kosong bila belum ada
  final String fotoUrl; // tautan foto langsung (opsional, bila server menyediakan)
  final double lat;
  final double lon;
  final int bearing;
  final double? akurasi;
  final String ruas;
  final String idRuas;
  final String sta;
  final String kondisi;
  final String petugas;
  final String waktu; // ISO dengan zona
  final String catatan;
  final bool lokal; // berasal dari daftar foto di HP ini
  final bool terkirim; // sudah ada di Drive

  const TitikPeta({
    required this.id,
    this.foto = '',
    this.fotoId = '',
    this.fotoUrl = '',
    required this.lat,
    required this.lon,
    this.bearing = 0,
    this.akurasi,
    this.ruas = '',
    this.idRuas = '',
    this.sta = '',
    this.kondisi = '',
    this.petugas = '',
    this.waktu = '',
    this.catatan = '',
    this.lokal = false,
    this.terkirim = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'foto': foto,
        'fotoId': fotoId,
        'fotoUrl': fotoUrl,
        'lat': lat,
        'lon': lon,
        'bearing': bearing,
        'akurasi': akurasi,
        'ruas': ruas,
        'idRuas': idRuas,
        'sta': sta,
        'kondisi': kondisi,
        'petugas': petugas,
        'waktu': waktu,
        'catatan': catatan,
      };

  /// Membaca satu titik dari JSON (file sesi atau cache). Null bila koordinat tidak sah.
  static TitikPeta? dari(Map j, {String petugasSesi = ''}) {
    try {
      final id = (j['id'] ?? '').toString();
      final lat = (j['lat'] as num).toDouble();
      final lon = (j['lon'] as num).toDouble();
      if (id.isEmpty || !lat.isFinite || !lon.isFinite) return null;
      if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
      String s(String k) => (j[k] ?? '').toString();
      final p = s('petugas').trim();
      return TitikPeta(
        id: id,
        foto: s('foto'),
        fotoId: s('fotoId'),
        fotoUrl: s('fotoUrl'),
        lat: lat,
        lon: lon,
        bearing: ((j['bearing'] as num?) ?? 0).toInt(),
        akurasi: (j['akurasi'] as num?)?.toDouble(),
        ruas: s('ruas'),
        idRuas: s('idRuas'),
        sta: s('sta'),
        kondisi: s('kondisi'),
        petugas: p.isNotEmpty ? p : petugasSesi,
        waktu: s('waktu'),
        catatan: s('catatan'),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Mengurai daftar sesi dari Apps Script (?aksi=daftar) menjadi titik.
List<TitikPeta> uraiSesi(List sesi) {
  final out = <TitikPeta>[];
  for (final s in sesi) {
    if (s is! Map) continue;
    final petugasSesi = (s['petugas'] ?? '').toString();
    final titik = s['titik'];
    if (titik is! List) continue;
    for (final t in titik) {
      if (t is! Map) continue;
      final x = TitikPeta.dari(t, petugasSesi: petugasSesi);
      if (x != null) out.add(x);
    }
  }
  return out;
}

/// Gabungan titik server dan titik di HP. Bila ID sama, versi HP dipakai (lebih baru, punya foto lokal).
/// Hasil diurutkan dari yang terbaru.
List<TitikPeta> gabung(List<TitikPeta> server, List<TitikPeta> lokal) {
  final peta = <String, TitikPeta>{for (final t in server) t.id: t};
  for (final t in lokal) {
    final s = peta[t.id];
    // Bila foto sudah ada di server, simpan fotoId-nya pada versi HP.
    peta[t.id] = (s != null && t.fotoId.isEmpty && s.fotoId.isNotEmpty)
        ? TitikPeta(
            id: t.id,
            foto: t.foto,
            fotoId: s.fotoId,
            fotoUrl: s.fotoUrl,
            lat: t.lat,
            lon: t.lon,
            bearing: t.bearing,
            akurasi: t.akurasi,
            ruas: t.ruas,
            idRuas: t.idRuas,
            sta: t.sta,
            kondisi: t.kondisi,
            petugas: t.petugas,
            waktu: t.waktu,
            catatan: t.catatan,
            lokal: t.lokal,
            terkirim: t.terkirim,
          )
        : t;
  }
  final d = peta.values.toList();
  d.sort((a, b) => b.waktu.compareTo(a.waktu));
  return d;
}

/// Jarak dua koordinat (meter), rumus haversine.
double jarakMeter(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLon = rad(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.sin(dLon / 2) * math.sin(dLon / 2);
  return 2 * r * math.asin(math.min(1.0, math.sqrt(a)));
}

String teksJarak(double m) => m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';

bool _cocok(String jerami, String q) {
  final kata = q.toLowerCase().split(RegExp(r'\s+')).where((k) => k.isNotEmpty);
  final j = jerami.toLowerCase();
  for (final k in kata) {
    if (!j.contains(k)) return false;
  }
  return true;
}

/// Pencarian titik: semua kata harus ada di nama jalan, ID ruas, STA, kondisi, petugas, atau catatan.
List<TitikPeta> cariTitik(List<TitikPeta> d, String q, {int maks = 30}) {
  if (q.trim().isEmpty) return const [];
  final out = <TitikPeta>[];
  for (final t in d) {
    if (_cocok('${t.ruas} ${t.idRuas} ${t.sta} ${t.kondisi} ${t.petugas} ${t.catatan}', q)) {
      out.add(t);
      if (out.length >= maks) break;
    }
  }
  return out;
}

/// Titik terdekat dari (lat, lon), paling dekat dulu.
List<MapEntry<TitikPeta, double>> terdekat(List<TitikPeta> d, double lat, double lon, int n) {
  final h = [for (final t in d) MapEntry(t, jarakMeter(lat, lon, t.lat, t.lon))];
  h.sort((a, b) => a.value.compareTo(b.value));
  return h.take(n).toList();
}

/// Satu ruas jalan SK dengan geometrinya. Tiap bagian adalah daftar datar [lon, lat, lon, lat, ...].
class Garis {
  final String id;
  final String nama;
  final String kec;
  final String desa;
  final String jenis; // K = SK Kabupaten, D = SK Desa
  final List<List<double>> bagian;
  const Garis(this.id, this.nama, this.kec, this.desa, this.jenis, this.bagian);

  /// [lonMin, latMin, lonMax, latMax]
  List<double> batas() {
    var x1 = double.infinity, y1 = double.infinity, x2 = -double.infinity, y2 = -double.infinity;
    for (final b in bagian) {
      for (var i = 0; i + 1 < b.length; i += 2) {
        x1 = math.min(x1, b[i]);
        x2 = math.max(x2, b[i]);
        y1 = math.min(y1, b[i + 1]);
        y2 = math.max(y2, b[i + 1]);
      }
    }
    return [x1, y1, x2, y2];
  }
}

class Kecamatan {
  final String nama;
  final List<double> cincin; // datar [lon, lat, ...]
  const Kecamatan(this.nama, this.cincin);
}

class TitikDesa {
  final String nama;
  final String kec;
  final String jenis;
  final double lon;
  final double lat;
  const TitikDesa(this.nama, this.kec, this.jenis, this.lon, this.lat);
}

class DataWilayah {
  final List<Garis> kab;
  final List<Garis> desa;
  final List<Kecamatan> kec;
  final List<TitikDesa> titikDesa;
  const DataWilayah(this.kab, this.desa, this.kec, this.titikDesa);
}

List<double> _datar(dynamic l) =>
    [for (final v in (l as List)) (v as num).toDouble()];

/// Berkas trase ringan (sk_kab.json / sk_desa.json): properti i=ID, n=nama, k=kecamatan, d=desa.
List<Garis> uraiGaris(String teks, String jenis) {
  final j = jsonDecode(teks) as Map;
  final out = <Garis>[];
  for (final f in (j['features'] as List)) {
    final p = (f['properties'] as Map?) ?? const {};
    final g = f['geometry'];
    if (g is! Map) continue;
    final koor = g['coordinates'];
    if (koor is! List) continue;
    final bagian = <List<double>>[];
    void tambah(List garis) {
      final d = <double>[];
      for (final pt in garis) {
        d.add((pt[0] as num).toDouble());
        d.add((pt[1] as num).toDouble());
      }
      if (d.length >= 4) bagian.add(d);
    }

    if (g['type'] == 'MultiLineString') {
      for (final l in koor) {
        tambah(l as List);
      }
    } else if (g['type'] == 'LineString') {
      tambah(koor);
    }
    if (bagian.isEmpty) continue;
    out.add(Garis((p['i'] ?? '').toString(), (p['n'] ?? '').toString(), (p['k'] ?? '').toString(),
        (p['d'] ?? '').toString(), jenis, bagian));
  }
  return out;
}

/// Berkas wilayah.json: kec = [{n, p: [poligon: [cincin: [lon,lat,...]]]}], desa = [{n, k, t, x, y}].
DataWilayah uraiWilayahTeks(String kab, String desa, String wilayah) {
  final w = jsonDecode(wilayah) as Map;
  final kec = <Kecamatan>[];
  for (final k in (w['kec'] as List)) {
    final nama = (k['n'] ?? '').toString();
    for (final pol in (k['p'] as List)) {
      for (final cincin in (pol as List)) {
        final d = _datar(cincin);
        if (d.length >= 6) kec.add(Kecamatan(nama, d));
      }
    }
  }
  final td = <TitikDesa>[];
  for (final d in (w['desa'] as List)) {
    final x = (d['x'] as num?)?.toDouble(), y = (d['y'] as num?)?.toDouble();
    if (x == null || y == null) continue;
    td.add(TitikDesa((d['n'] ?? '').toString(), (d['k'] ?? '').toString(), (d['t'] ?? '').toString(), x, y));
  }
  return DataWilayah(uraiGaris(kab, 'K'), uraiGaris(desa, 'D'), kec, td);
}

/// Untuk compute(): [sk_kab, sk_desa, wilayah] (teks JSON).
DataWilayah uraiWilayah(List<String> t) => uraiWilayahTeks(t[0], t[1], t[2]);

/// Pencarian ruas SK (nama, ID, kecamatan, desa).
List<Garis> cariGaris(List<Garis> d, String q, {int maks = 30}) {
  if (q.trim().isEmpty) return const [];
  final out = <Garis>[];
  for (final g in d) {
    if (_cocok('${g.nama} ${g.id} ${g.kec} ${g.desa}', q)) {
      out.add(g);
      if (out.length >= maks) break;
    }
  }
  return out;
}
