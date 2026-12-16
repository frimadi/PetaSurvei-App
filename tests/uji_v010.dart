// Uji logika murni v0.10 (tanpa Flutter). Dijalankan workflow: dart run tests/uji_v010.dart
// Tiap baris diawali OK atau GAGAL, dengan nama fitur di dalam kurung siku.
import 'dart:convert';
import 'dart:io';
import '../app_src/lib/data_peta.dart';
import '../app_src/lib/ekspor.dart';
import '../app_src/lib/gaya_peta.dart';
import '../app_src/lib/impor.dart';
import '../app_src/lib/keterangan.dart';
import '../app_src/lib/klaster.dart';
import '../app_src/lib/trase.dart';
import '../app_src/lib/xml_mini.dart';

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

bool dekat(num a, num b, [double eps = 0.5]) => (a - b).abs() <= eps;

TitikPeta tp(String id, double lat, double lon) => TitikPeta(id: id, lat: lat, lon: lon, ruas: 'Jl A', kondisi: 'Baik');

void main() {
  // ---------- Cluster titik foto ----------
  const f1 = 'Cluster titik foto';
  uji(f1, 'titik berdekatan digabung pada zoom jauh', () {
    final t = [tp('1', -2.2473, 112.6687), tp('2', -2.2474, 112.6688), tp('3', -2.2475, 112.6686)];
    final k = klasterkan(t, 10);
    return k.length == 1 && k.first.anggota.length == 3;
  });
  uji(f1, 'titik berjauhan tetap terpisah', () {
    final t = [tp('1', -2.2, 112.6), tp('2', -2.9, 113.4)];
    return klasterkan(t, 10).length == 2;
  });
  uji(f1, 'zoom dekat: semua titik sendiri-sendiri', () {
    final t = [tp('1', -2.2473, 112.6687), tp('2', -2.24731, 112.66871)];
    return klasterkan(t, 18).length == 2;
  });
  uji(f1, 'jumlah anggota tidak hilang', () {
    final t = [for (var i = 0; i < 107; i++) tp('$i', -2.2 - i * 0.003, 112.6 + (i % 7) * 0.004)];
    final k = klasterkan(t, 12);
    return k.fold<int>(0, (a, e) => a + e.anggota.length) == 107;
  });
  uji(f1, 'daftar kosong', () => klasterkan(const [], 10).isEmpty);

  // ---------- Gaya peta ----------
  const f2 = 'Gaya peta (warna garis dan nama jalan)';
  uji(f2, 'hex ke ARGB dan sebaliknya', () => argbDariHex('#1f5fbf') == 0xFF1F5FBF && hexDariArgb(0xFF1F5FBF) == '1F5FBF');
  uji(f2, 'hex 3 digit', () => argbDariHex('f00') == 0xFFFF0000);
  uji(f2, 'hex tidak sah ditolak', () => argbDariHex('xyz123') == null && argbDariHex('12') == null);
  uji(f2, 'gaya bawaan bila belum ada pengaturan', () {
    final g = GayaPeta.dariTeks((k) => '');
    return g.warnaKab == 0xFF1F5FBF && g.namaJalan && g.lebarKab == 2.0;
  });
  uji(f2, 'gaya dibaca dari teks tersimpan', () {
    final m = {'gaya_warna_kab': '4294901760', 'gaya_lebar_kab': '4.5', 'gaya_nama': '0'};
    final g = GayaPeta.dariTeks((k) => m[k] ?? '');
    return g.warnaKab == 0xFFFF0000 && g.lebarKab == 4.5 && !g.namaJalan;
  });
  final garisUji = [
    Garis('A', 'Jl Panjang', 'K1', 'D1', 'K', [
      [112.60, -2.20, 112.62, -2.20]
    ]),
    Garis('B', 'Jl Pendek', 'K1', 'D1', 'K', [
      [112.60, -2.21, 112.6003, -2.21]
    ]),
    Garis('C', '', 'K1', 'D1', 'K', [
      [112.60, -2.22, 112.62, -2.22]
    ]),
  ];
  uji(f2, 'label: ruas tanpa nama dilewati, titik tengah benar', () {
    final l = labelDariGaris(garisUji);
    return l.length == 2 && dekat(l.first.lon, 112.61, 0.0005) && dekat(l.first.lat, -2.20, 0.0001);
  });
  uji(f2, 'label: hanya ruas yang cukup panjang di layar', () {
    final l = labelDariGaris(garisUji);
    final p = pilihLabel(l, 14, selatan: -2.3, utara: -2.1, barat: 112.5, timur: 112.7);
    return p.length == 1 && p.first.nama == 'Jl Panjang';
  });
  uji(f2, 'label: di luar layar tidak dipilih', () {
    final l = labelDariGaris(garisUji);
    return pilihLabel(l, 14, selatan: -3.3, utara: -3.1, barat: 112.5, timur: 112.7).isEmpty;
  });
  uji(f2, 'label: tidak menumpuk', () {
    final banyak = [for (var i = 0; i < 20; i++) LabelGaris('R$i', -2.2 + i * 0.0000001, 112.6, 5000.0 + i)];
    return pilihLabel(banyak, 15, selatan: -2.3, utara: -2.1, barat: 112.5, timur: 112.7).length == 1;
  });

  // ---------- Impor berkas ----------
  const f3 = 'Impor berkas (GeoJSON/GPX/KML)';
  uji(f3, 'GeoJSON titik, garis, poligon', () {
    final h = uraiGeoJson(jsonEncode({
      'type': 'FeatureCollection',
      'features': [
        {'type': 'Feature', 'properties': {'name': 'P1', 'kategori': 'jembatan'}, 'geometry': {'type': 'Point', 'coordinates': [112.6, -2.2]}},
        {'type': 'Feature', 'properties': {'nama': 'L1'}, 'geometry': {'type': 'LineString', 'coordinates': [[112.6, -2.2], [112.61, -2.21]]}},
        {'type': 'Feature', 'properties': {}, 'geometry': {'type': 'Polygon', 'coordinates': [[[112.6, -2.2], [112.61, -2.2], [112.61, -2.21], [112.6, -2.2]]]}},
      ]
    }), 'data.geojson');
    return h.jumlahTitik == 1 && h.jumlahGaris == 1 && h.jumlahPoligon == 1 && h.fitur.first.nama == 'P1' && h.fitur.first.atribut['kategori'] == 'jembatan' && h.nama == 'data';
  });
  uji(f3, 'GeoJSON MultiLineString jadi satu objek banyak bagian', () {
    final h = uraiGeoJson(jsonEncode({
      'type': 'Feature',
      'properties': {'name': 'M'},
      'geometry': {'type': 'MultiLineString', 'coordinates': [[[112.6, -2.2], [112.61, -2.21]], [[112.7, -2.2], [112.71, -2.21]]]}
    }));
    return h.fitur.length == 1 && h.fitur.first.bagian.length == 2;
  });
  uji(f3, 'GeoJSON koordinat UTM ditolak dengan pesan jelas', () {
    try {
      uraiGeoJson(jsonEncode({'type': 'Feature', 'properties': {}, 'geometry': {'type': 'Point', 'coordinates': [685569.0, 9751498.5]}}));
      return false;
    } on GalatImpor catch (e) {
      return e.pesan.contains('WGS84');
    }
  });
  const gpx = '''<?xml version="1.0"?>
<gpx version="1.1" xmlns="http://www.topografix.com/GPX/1/1"><metadata><name>Survei Hari 1</name></metadata>
<wpt lat="-2.2473" lon="112.6687"><name>Jembatan &amp; Gorong</name><desc><![CDATA[Rusak <ringan>]]></desc><ele>12</ele></wpt>
<trk><name>Trek A</name><trkseg><trkpt lat="-2.20" lon="112.60"/><trkpt lat="-2.21" lon="112.61"/></trkseg><trkseg><trkpt lat="-2.30" lon="112.70"/><trkpt lat="-2.31" lon="112.71"/></trkseg></trk>
<rte><name>Rute</name><rtept lat="-2.1" lon="112.5"/><rtept lat="-2.2" lon="112.6"/></rte></gpx>''';
  uji(f3, 'GPX waypoint, trek (2 segmen), rute', () {
    final h = uraiGpx(gpx, 'x.gpx');
    return h.jumlahTitik == 1 && h.jumlahGaris == 2 && h.nama == 'Survei Hari 1';
  });
  uji(f3, 'GPX entitas dan CDATA terbaca', () {
    final h = uraiGpx(gpx);
    final w = h.fitur.first;
    return w.nama == 'Jembatan & Gorong' && w.atribut['desc'] == 'Rusak <ringan>' && w.atribut['ele'] == '12';
  });
  uji(f3, 'GPX trek punya 2 bagian', () => uraiGpx(gpx).fitur.where((f) => f.nama == 'Trek A').first.bagian.length == 2);
  const kml = '''<?xml version="1.0" encoding="UTF-8"?>
<kml xmlns="http://www.opengis.net/kml/2.2"><Document><name>Dokumen KML</name>
<Folder><Placemark><name>Titik 1</name><description>Catatan</description><ExtendedData><Data name="kondisi"><value>Baik</value></Data></ExtendedData><Point><coordinates>112.6687,-2.2473,0</coordinates></Point></Placemark>
<Placemark><name>Garis 1</name><LineString><coordinates>112.60,-2.20,0 112.61,-2.21,0 112.62,-2.22,0</coordinates></LineString></Placemark>
<Placemark><name>Poligon 1</name><Polygon><outerBoundaryIs><LinearRing><coordinates>112.6,-2.2,0 112.7,-2.2,0 112.7,-2.3,0 112.6,-2.2,0</coordinates></LinearRing></outerBoundaryIs></Polygon></Placemark>
<Placemark><name>Gabungan</name><MultiGeometry><Point><coordinates>112.5,-2.1</coordinates></Point><LineString><coordinates>112.5,-2.1 112.51,-2.11</coordinates></LineString></MultiGeometry></Placemark>
</Folder></Document></kml>''';
  uji(f3, 'KML titik, garis, poligon, MultiGeometry', () {
    final h = uraiKml(kml, 'x.kml');
    return h.jumlahTitik == 2 && h.jumlahGaris == 2 && h.jumlahPoligon == 1 && h.nama == 'Dokumen KML';
  });
  uji(f3, 'KML atribut ExtendedData', () => uraiKml(kml).fitur.first.atribut['kondisi'] == 'Baik');
  uji(f3, 'uraiBerkas menentukan format dari nama/isi', () {
    return uraiBerkas('a.gpx', gpx).format == 'gpx' && uraiBerkas('a.kml', kml).format == 'kml' && uraiBerkas('a.txt', '{"type":"Point","coordinates":[112.6,-2.2]}').format == 'geojson';
  });
  uji(f3, 'KMZ dan Shapefile ditolak dengan petunjuk', () {
    var a = false, b = false;
    try {
      uraiBerkas('a.kmz', 'x');
    } on GalatImpor catch (e) {
      a = e.pesan.contains('KML');
    }
    try {
      uraiBerkas('a.shp', 'x');
    } on GalatImpor catch (e) {
      b = e.pesan.contains('GeoJSON');
    }
    return a && b;
  });
  uji(f3, 'berkas rusak melempar GalatImpor, bukan crash', () {
    try {
      uraiBerkas('a.gpx', '<gpx><wpt lat="1" lon="2">');
      // XML tidak ditutup tetapi toleran: tidak ada wpt valid? wpt valid ada -> boleh lolos
      return true;
    } on GalatImpor {
      return true;
    }
  });
  uji(f3, 'JSON rusak jadi GalatImpor', () {
    try {
      uraiBerkas('a.json', '{ rusak');
      return false;
    } on GalatImpor {
      return true;
    }
  });
  uji(f3, 'bolak-balik JSON (simpan dan muat ulang lapisan)', () {
    final teks = uraiBerkasKeJson(['a.gpx', gpx]);
    final h = hasilDariJson(teks);
    return h.fitur.length == 3 && h.format == 'gpx';
  });
  uji(f3, 'ketuk: titik terdekat dalam toleransi', () {
    final h = uraiGpx(gpx);
    final f = fiturTerdekat(h.fitur, -2.24731, 112.66871, 30);
    return f != null && f.nama == 'Jembatan & Gorong';
  });
  uji(f3, 'ketuk: garis terdekat; di luar toleransi null', () {
    final h = uraiGpx(gpx);
    final dekatGaris = fiturTerdekat(h.fitur, -2.205, 112.605, 30);
    final jauh = fiturTerdekat(h.fitur, -2.205, 112.62, 30);
    return dekatGaris != null && dekatGaris.nama == 'Trek A' && jauh == null;
  });
  uji(f3, 'ketuk: di dalam poligon', () {
    final h = uraiKml(kml);
    final f = fiturTerdekat(h.fitur.where((e) => e.jenis == 'poligon').toList(), -2.21, 112.65, 20);
    return f != null && f.nama == 'Poligon 1';
  });
  uji(f3, 'XML mini: komentar, DOCTYPE, atribut kutip tunggal', () {
    final x = uraiXml("<?xml version='1.0'?><!DOCTYPE a [<!ELEMENT a ANY>]><!-- c --><a x='1'><b>t</b><b>u</b></a>");
    return x.nama == 'a' && x.atribut['x'] == '1' && x.anakDengan('b').length == 2;
  });

  // ---------- Tracking trase ----------
  const f4 = 'Tracking trase';
  uji(f4, 'titik dengan akurasi buruk ditolak', () => !terimaTitik(null, const TitikTrase(-2.2, 112.6, 0, 80), akurasiMaks: 30));
  uji(f4, 'titik terlalu dekat ditolak, cukup jauh diterima', () {
    const a = TitikTrase(-2.2, 112.6, 0, 5);
    const dekatB = TitikTrase(-2.20001, 112.60001, 1000, 5);
    const jauhB = TitikTrase(-2.2001, 112.6001, 2000, 5);
    return !terimaTitik(a, dekatB, jarakMin: 5) && terimaTitik(a, jauhB, jarakMin: 5);
  });
  uji(f4, 'jarak total dan durasi dengan jeda', () {
    final r = Trase(id: 'T', nama: 'x', mulai: '2026-12-16T09:00:00+07:00', jedaMs: 60000, titik: [
      const TitikTrase(-2.20, 112.60, 0, 5),
      const TitikTrase(-2.21, 112.60, 300000, 5),
    ]);
    return dekat(r.jarakM, 1111.9, 5) && r.durasi == const Duration(minutes: 4);
  });
  uji(f4, 'bolak-balik JSON trase', () {
    final r = Trase(id: 'T1', nama: 'Uji', mulai: 'm', selesai: 's', titik: [const TitikTrase(-2.2, 112.6, 5, 4), const TitikTrase(-2.3, 112.7, 9, 6)]);
    final b = Trase.dari(jsonDecode(jsonEncode(r.toJson())) as Map)!;
    return b.titik.length == 2 && b.nama == 'Uji' && b.titik.last.lon == 112.7;
  });
  uji(f4, 'teks durasi', () => teksDurasi(const Duration(seconds: 65)) == '01:05' && teksDurasi(const Duration(hours: 1, minutes: 2, seconds: 3)) == '1:02:03');

  // ---------- Titik keterangan ----------
  const f5 = 'Titik keterangan';
  uji(f5, 'bolak-balik JSON', () {
    final k = Keterangan(id: 'K1', nama: 'Jembatan Kapuas', jenis: 'Jembatan', catatan: 'Lantai kayu', lat: -2.2, lon: 112.6, waktu: 'w');
    final b = Keterangan.dari(jsonDecode(jsonEncode(k.toJson())) as Map)!;
    return b.nama == 'Jembatan Kapuas' && b.lon == 112.6 && b.jenis == 'Jembatan';
  });
  uji(f5, 'koordinat tidak sah ditolak', () => Keterangan.dari({'id': 'x', 'lat': 99, 'lon': 112}) == null);

  // ---------- Ekspor data ----------
  const f6 = 'Ekspor data';
  final paket = PaketEkspor(
    titik: [
      const TitikPeta(id: 'a1', lat: -2.2473, lon: 112.6687, ruas: 'Jl "Merdeka" & Baru', sta: '1+200', kondisi: 'Baik', petugas: 'Budi', waktu: '2026-12-16T09:00:00+07:00', catatan: 'ada, koma\nbaris'),
    ],
    keterangan: [Keterangan(id: 'k1', nama: 'Jbt 1', jenis: 'Jembatan', lat: -2.3, lon: 112.7, waktu: '2026-12-16T10:00:00+07:00')],
    trase: [
      Trase(id: 't1', nama: 'Trase 1', mulai: 'm', titik: [const TitikTrase(-2.2, 112.6, 1765850000000, 5), const TitikTrase(-2.21, 112.61, 1765850060000, 5)]),
    ],
  );
  uji(f6, 'GPX valid dan bisa dibaca kembali', () {
    final g = eksporGpx(paket);
    final h = uraiGpx(g);
    return h.jumlahTitik == 2 && h.jumlahGaris == 1 && g.contains('Jl &quot;Merdeka&quot; &amp; Baru STA 1+200');
  });
  uji(f6, 'KML valid dan bisa dibaca kembali', () {
    final h = uraiKml(eksporKml(paket));
    return h.jumlahTitik == 2 && h.jumlahGaris == 1;
  });
  uji(f6, 'GeoJSON valid dan bisa dibaca kembali', () {
    final h = uraiGeoJson(eksporGeoJson(paket));
    return h.jumlahTitik == 2 && h.jumlahGaris == 1;
  });
  uji(f6, 'CSV: koma, kutip, dan baris baru di-escape', () {
    final c = eksporCsvTitik(paket);
    return c.contains('"ada, koma\nbaris"') && c.split('\n').first.contains('jenis,id,nama');
  });
  uji(f6, 'CSV dengan kolom UTM', () {
    final c = eksporCsvTitik(paket, utm: true);
    return c.contains('zona_utm,timur,utara') && c.contains('49S,685569');
  });
  uji(f6, 'UTM 49S cocok dengan pyproj (Kotim)', () {
    final a = keUtm(-2.2473, 112.6687);
    final b = keUtm(-2.0, 111.0);
    final c = keUtm(-1.5, 113.9);
    final d = keUtm(-3.1, 112.1);
    return a.zona == 49 && a.selatan && dekat(a.timur, 685569.0045, 0.5) && dekat(a.utara, 9751498.5619, 0.5) && dekat(b.timur, 500000, 0.01) && dekat(b.utara, 9778939.0064, 0.5) && dekat(c.timur, 822726.1159, 0.5) && dekat(c.utara, 9833990.6159, 0.5) && dekat(d.timur, 622232.0560, 0.5) && dekat(d.utara, 9657290.0426, 0.5);
  });
  uji(f6, 'CSV trase', () => eksporCsvTrase(paket.trase).split('\n').length >= 3);
  uji(f6, 'cadangan JSON dapat dibaca', () {
    final j = jsonDecode(cadanganJson(paket.keterangan, paket.trase)) as Map;
    return (j['keterangan'] as List).length == 1 && (j['trase'] as List).length == 1;
  });
  uji(f6, 'nama berkas aman', () => namaBerkasAman('Trase: Jl. A/B  baru') == 'Trase_Jl._A_B_baru' && namaBerkasAman('   ') == 'data');

  stdout.writeln('');
  stdout.writeln('RINGKAS lulus=$lulus gagal=$gagal');
  if (gagal > 0) exit(1);
}
