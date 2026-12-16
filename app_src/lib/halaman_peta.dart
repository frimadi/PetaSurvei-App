import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'daftar_ruas.dart';
import 'data_peta.dart';
import 'gudang.dart';
import 'halaman_antrean.dart';
import 'halaman_peta_online.dart';
import 'tautan.dart';
import 'titik_server.dart';

const _warnaKondisi = <String, Color>{
  'Baik': Color(0xFF2E9E5B),
  'Sedang': Color(0xFFD4B02A),
  'Rusak ringan': Color(0xFFE0862B),
  'Rusak berat': Color(0xFFC8372D),
  'Dalam pekerjaan': Color(0xFF3B7DDD),
};
Color warnaKondisi(String k) => _warnaKondisi[k] ?? const Color(0xFFD9822B);

const _pusatKotim = LatLng(-2.2473, 112.6687);
const _paketAplikasi = 'id.go.kotim.peta_survei_app';

/// Tab Peta: digambar langsung oleh aplikasi dari data yang tersimpan di HP (trase SK, batas kecamatan,
/// titik desa, titik survei), sehingga bisa dipakai tanpa sinyal. Peta dasar (OSM/Esri) hanya tampil bila ada sinyal.
class HalamanPeta extends StatefulWidget {
  final Gudang gudang;
  final DaftarRuas daftarRuas;
  final TitikServer titikServer;
  final ValueNotifier<String?> fotoMasuk;
  const HalamanPeta({
    super.key,
    required this.gudang,
    required this.daftarRuas,
    required this.titikServer,
    required this.fotoMasuk,
  });

  @override
  State<HalamanPeta> createState() => _HalamanPetaState();
}

class _HalamanPetaState extends State<HalamanPeta> {
  final MapController _mc = MapController();
  Gudang get g => widget.gudang;

  bool _siap = false; // pemuatan data wilayah selesai (berhasil atau gagal)
  String? _galatWilayah;
  List<Garis> _semuaGaris = [];
  List<Polyline> _plKab = [];
  List<Polyline> _plDesa = [];
  List<Polygon> _pgKec = [];
  List<TitikDesa> _titikDesa = [];
  final Map<String, Garis> _garisById = {};

  List<TitikPeta> _titik = [];
  String? _dipilih; // ID titik yang sedang dipilih
  String? _sorot; // ID ruas yang disorot
  LatLng? _posisi;
  StreamSubscription<Position>? _langgananPosisi;
  bool _zoomDekat = false;
  String? _idTertunda;

  late bool _kab;
  late bool _desa;
  late bool _kec;
  late bool _tDesa;
  late String _dasar; // osm | esri | tanpa

  @override
  void initState() {
    super.initState();
    _kab = g.baca('pl_kab', '1') == '1';
    _desa = g.baca('pl_desa', '1') == '1';
    _kec = g.baca('pl_kec', '1') == '1';
    _tDesa = g.baca('pl_tdesa', '0') == '1';
    final d = g.baca('petaDasar', 'osm');
    _dasar = (d == 'osm' || d == 'esri' || d == 'tanpa') ? d : 'osm';
    _hitungTitik();
    widget.titikServer.addListener(_titikBerubah);
    g.addListener(_titikBerubah);
    widget.fotoMasuk.addListener(_fotoBaru);
    _idTertunda = widget.fotoMasuk.value;
    _muatWilayah();
    _mulaiLokasi();
    widget.titikServer.perbaruiOtomatis();
  }

  @override
  void dispose() {
    widget.titikServer.removeListener(_titikBerubah);
    g.removeListener(_titikBerubah);
    widget.fotoMasuk.removeListener(_fotoBaru);
    _langgananPosisi?.cancel();
    _mc.dispose();
    super.dispose();
  }

  // ---------- Data ----------

  void _hitungTitik() {
    _titik = gabung(widget.titikServer.daftar, [for (final t in g.daftar) titikPetaDariLokal(t)]);
  }

  void _titikBerubah() {
    if (!mounted) return;
    setState(_hitungTitik);
  }

  List<LatLng> _ke(List<double> f) => [for (var i = 0; i + 1 < f.length; i += 2) LatLng(f[i + 1], f[i])];

  List<Polyline> _bangunGaris(List<Garis> d, Color warna, double lebar) {
    final out = <Polyline>[];
    for (final r in d) {
      for (final b in r.bagian) {
        out.add(Polyline(points: _ke(b), strokeWidth: lebar, color: warna));
      }
    }
    return out;
  }

  Future<void> _muatWilayah() async {
    try {
      final t = await Future.wait<String>([
        rootBundle.loadString('assets/data/sk_kab.json'),
        rootBundle.loadString('assets/data/sk_desa.json'),
        rootBundle.loadString('assets/data/wilayah.json'),
      ]);
      final w = await compute(uraiWilayah, t);
      if (!mounted) return;
      final plKab = _bangunGaris(w.kab, const Color(0xFF1F5FBF), 2.0);
      final plDesa = _bangunGaris(w.desa, const Color(0xFFD9822B), 1.6);
      final pgKec = <Polygon>[
        for (final k in w.kec)
          Polygon(points: _ke(k.cincin), borderColor: const Color(0xFF6B6B6B), borderStrokeWidth: 1.3),
      ];
      setState(() {
        _semuaGaris = [...w.kab, ...w.desa];
        for (final r in _semuaGaris) {
          _garisById[r.id] = r;
        }
        _plKab = plKab;
        _plDesa = plDesa;
        _pgKec = pgKec;
        _titikDesa = w.titikDesa;
        _siap = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _galatWilayah = 'Data wilayah gagal dimuat: $e';
          _siap = true;
        });
      }
    }
    _prosesTertunda();
  }

  Future<void> _mulaiLokasi() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
      if (izin == LocationPermission.denied || izin == LocationPermission.deniedForever) return;
      final terakhir = await Geolocator.getLastKnownPosition();
      if (terakhir != null && mounted) {
        setState(() => _posisi = LatLng(terakhir.latitude, terakhir.longitude));
      }
      _langgananPosisi = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 5),
      ).listen((p) {
        if (mounted) setState(() => _posisi = LatLng(p.latitude, p.longitude));
      }, onError: (_) {});
    } catch (_) {}
  }

  // ---------- Tautan masuk (surveijalan://foto/ID) ----------

  void _fotoBaru() {
    final id = widget.fotoMasuk.value;
    if (id == null) return;
    _idTertunda = id;
    _prosesTertunda();
  }

  void _prosesTertunda() {
    final id = _idTertunda;
    if (id == null || !_siap || !mounted) return;
    _idTertunda = null;
    TitikPeta? cari;
    for (final x in _titik) {
      if (x.id == id) {
        cari = x;
        break;
      }
    }
    final ketemu = cari;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.fotoMasuk.value != null) widget.fotoMasuk.value = null;
      if (!mounted) return;
      if (ketemu != null) {
        _pilih(ketemu);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Titik ini belum ada di data HP. Perbarui data, atau buka peta online.'),
          action: SnackBarAction(label: 'Peta online', onPressed: () => _bukaOnline(id)),
        ));
      }
    });
  }

  void _bukaOnline([String? id]) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => HalamanPetaOnline(gudang: g, fotoAwal: id)));
  }

  // ---------- Aksi ----------

  void _geser(LatLng p, double zoomMin) {
    try {
      _mc.move(p, math.max(_mc.camera.zoom, zoomMin));
    } catch (_) {}
  }

  void _pilih(TitikPeta t, {bool geser = true}) {
    setState(() => _dipilih = t.id);
    if (geser) _geser(LatLng(t.lat, t.lon), 16);
    _lembarDetail(t);
  }

  void _pilihRuas(Garis r) {
    setState(() => _sorot = r.id);
    final b = r.batas();
    if (b.every((v) => v.isFinite)) {
      try {
        _mc.fitCamera(CameraFit.bounds(
          bounds: LatLngBounds(LatLng(b[1], b[0]), LatLng(b[3], b[2])),
          padding: const EdgeInsets.all(48),
          maxZoom: 17,
        ));
      } catch (_) {}
    }
  }

  Future<void> _segarkan() async {
    final p = await widget.titikServer.perbarui();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(p)));
  }

  void _kePosisiSaya() {
    final p = _posisi;
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Posisi belum terbaca. Pastikan GPS menyala dan izin lokasi diberikan.')));
      return;
    }
    _geser(p, 16);
  }

  Future<void> _lembarDetail(TitikPeta t) async {
    Titik? cari;
    if (t.lokal) {
      for (final x in g.daftar) {
        if (x.id == t.id) {
          cari = x;
          break;
        }
      }
    }
    final tl = cari;
    final berkas = tl == null ? null : File(g.jalur(tl));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => _DetailTitik(
        t: t,
        berkasLokal: berkas,
        website: dasarWebsite(g.baca('website', alamatWebsiteBawaan)),
        onDetail: tl == null
            ? null
            : () {
                Navigator.pop(c);
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => HalamanDetail(
                            gudang: g, daftarRuas: widget.daftarRuas, daftar: <Titik>[tl], awal: 0)));
              },
      ),
    );
    if (mounted && _dipilih == t.id) setState(() => _dipilih = null);
  }

  Future<void> _lembarCari() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => _SheetCari(
        titik: _titik,
        garis: _semuaGaris,
        onTitik: (t) {
          Navigator.pop(c);
          _pilih(t);
        },
        onGaris: (r) {
          Navigator.pop(c);
          _pilihRuas(r);
        },
      ),
    );
  }

  Future<void> _lembarTerdekat() async {
    var p = _posisi;
    if (p == null) {
      try {
        final x = await Geolocator.getPositionStream(
                locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 0))
            .first
            .timeout(const Duration(seconds: 15));
        p = LatLng(x.latitude, x.longitude);
      } catch (_) {}
    }
    if (!mounted) return;
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Posisi belum terbaca. Pastikan GPS menyala dan izin lokasi diberikan.')));
      return;
    }
    final hasil = terdekat(_titik, p.latitude, p.longitude, 10);
    if (hasil.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Belum ada titik survei di data HP.')));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Titik terdekat dari posisi Anda', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          for (final e in hasil)
            ListTile(
              leading: Icon(Icons.navigation, color: warnaKondisi(e.key.kondisi)),
              title: Text(e.key.ruas.isEmpty ? '(Jalan tidak diisi)' : e.key.ruas),
              subtitle: Text([if (e.key.sta.isNotEmpty) 'STA ${e.key.sta}', e.key.kondisi]
                  .where((s) => s.isNotEmpty)
                  .join(' | ')),
              trailing: Text(teksJarak(e.value), style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(c);
                _pilih(e.key);
              },
            ),
        ]),
      ),
    );
  }

  Future<void> _lembarLapisan() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) {
          void ubah(String kunci, bool v, VoidCallback atur) {
            setState(atur);
            setSheet(() {});
            g.tulis(kunci, v ? '1' : '0');
          }

          return SafeArea(
            child: ListView(shrinkWrap: true, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text('Lapisan peta', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              SwitchListTile(
                title: const Text('Trase SK Jalan Kabupaten'),
                value: _kab,
                onChanged: (v) => ubah('pl_kab', v, () => _kab = v),
              ),
              SwitchListTile(
                title: const Text('Trase SK Jalan Desa'),
                value: _desa,
                onChanged: (v) => ubah('pl_desa', v, () => _desa = v),
              ),
              SwitchListTile(
                title: const Text('Batas kecamatan'),
                value: _kec,
                onChanged: (v) => ubah('pl_kec', v, () => _kec = v),
              ),
              SwitchListTile(
                title: const Text('Titik desa'),
                value: _tDesa,
                onChanged: (v) => ubah('pl_tdesa', v, () => _tDesa = v),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Peta dasar (butuh sinyal)'),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'osm', label: Text('OSM')),
                      ButtonSegment(value: 'esri', label: Text('Satelit')),
                      ButtonSegment(value: 'tanpa', label: Text('Tanpa')),
                    ],
                    selected: {_dasar},
                    onSelectionChanged: (s) {
                      setState(() => _dasar = s.first);
                      setSheet(() {});
                      g.tulis('petaDasar', s.first);
                    },
                  ),
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }

  // ---------- Tampilan ----------

  Widget _ikonTitik(TitikPeta t, bool pilih) {
    final w = warnaKondisi(t.kondisi);
    return Stack(alignment: Alignment.center, children: [
      if (pilih)
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white54,
            border: Border.all(color: Colors.black87, width: 2),
          ),
        ),
      Transform.rotate(
        angle: t.bearing * math.pi / 180,
        child: Icon(Icons.navigation, size: 24, color: w, shadows: const [
          Shadow(color: Colors.white, blurRadius: 3),
          Shadow(color: Colors.white, blurRadius: 3),
        ]),
      ),
      if (t.lokal && !t.terkirim)
        Positioned(
          right: 6,
          top: 6,
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black54),
            ),
          ),
        ),
    ]);
  }

  List<Marker> _penandaTitik() {
    final out = <Marker>[];
    TitikPeta? terpilih;
    for (final t in _titik) {
      if (t.id == _dipilih) {
        terpilih = t;
        continue;
      }
      out.add(_penanda(t, false));
    }
    if (terpilih != null) out.add(_penanda(terpilih, true));
    return out;
  }

  Marker _penanda(TitikPeta t, bool pilih) => Marker(
        point: LatLng(t.lat, t.lon),
        width: 34,
        height: 34,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _pilih(t, geser: false),
          child: _ikonTitik(t, pilih),
        ),
      );

  List<Marker> _penandaDesa() {
    final out = <Marker>[];
    for (final d in _titikDesa) {
      out.add(Marker(
        point: LatLng(d.lat, d.lon),
        width: 12,
        height: 12,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF8D5B2E),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 1.5),
          ),
        ),
      ));
      if (_zoomDekat) {
        out.add(Marker(
          point: LatLng(d.lat, d.lon),
          width: 120,
          height: 36,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Text(
              d.nama,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5A3A17),
                shadows: [Shadow(color: Colors.white, blurRadius: 3), Shadow(color: Colors.white, blurRadius: 3)],
              ),
            ),
          ),
        ));
      }
    }
    return out;
  }

  void _zoomBerubah(double zoom) {
    final dekat = zoom >= 12.5;
    if (dekat == _zoomDekat) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _zoomDekat != dekat) setState(() => _zoomDekat = dekat);
    });
  }

  Widget? _atribusi() {
    String? t;
    if (_dasar == 'osm') t = '© OpenStreetMap contributors';
    if (_dasar == 'esri') t = 'Tiles © Esri, Maxar, Earthstar Geographics';
    if (t == null) return null;
    return Positioned(
      left: 4,
      bottom: 4,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        color: Colors.white70,
        child: Text(t, style: const TextStyle(fontSize: 10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ts = widget.titikServer;
    final sorot = _sorot == null ? null : _garisById[_sorot];
    final atribusi = _atribusi();
    final info = ts.diperbarui.length >= 10
        ? 'Data titik: ${formatWaktu(ts.diperbarui)}'
        : 'Data titik belum diunduh (ketuk tombol segarkan saat ada sinyal)';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Peta'),
        actions: [
          IconButton(tooltip: 'Cari', icon: const Icon(Icons.search), onPressed: _lembarCari),
          AnimatedBuilder(
            animation: ts,
            builder: (context, _) => ts.sibuk
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                  )
                : IconButton(tooltip: 'Perbarui data titik', icon: const Icon(Icons.sync), onPressed: _segarkan),
          ),
          IconButton(tooltip: 'Lapisan', icon: const Icon(Icons.layers_outlined), onPressed: _lembarLapisan),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'online') _bukaOnline();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'online', child: Text('Peta online (website)')),
            ],
          ),
        ],
      ),
      body: Stack(children: [
        FlutterMap(
          mapController: _mc,
          options: MapOptions(
            initialCenter: _pusatKotim,
            initialZoom: 8.5,
            minZoom: 5,
            maxZoom: 19,
            backgroundColor: const Color(0xFFEFEFEA),
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            onPositionChanged: (camera, gerakan) => _zoomBerubah(camera.zoom),
          ),
          children: [
            if (_dasar == 'osm')
              TileLayer(
                key: const ValueKey('osm'),
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: _paketAplikasi,
                maxNativeZoom: 19,
              ),
            if (_dasar == 'esri')
              TileLayer(
                key: const ValueKey('esri'),
                urlTemplate: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
                userAgentPackageName: _paketAplikasi,
                maxNativeZoom: 17,
              ),
            if (_kec && _pgKec.isNotEmpty) PolygonLayer(polygons: _pgKec),
            if (_desa && _plDesa.isNotEmpty) PolylineLayer(polylines: _plDesa),
            if (_kab && _plKab.isNotEmpty) PolylineLayer(polylines: _plKab),
            if (sorot != null)
              PolylineLayer(polylines: [
                for (final b in sorot.bagian) Polyline(points: _ke(b), strokeWidth: 6, color: const Color(0xFFE5197A)),
              ]),
            if (_tDesa && _titikDesa.isNotEmpty) MarkerLayer(markers: _penandaDesa()),
            MarkerLayer(markers: _penandaTitik()),
            if (_posisi != null)
              MarkerLayer(markers: [
                Marker(
                  point: _posisi!,
                  width: 22,
                  height: 22,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A73E8),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
                    ),
                  ),
                ),
              ]),
          ],
        ),
        Positioned(
          top: 8,
          left: 8,
          right: 8,
          child: Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 2,
              borderRadius: BorderRadius.circular(8),
              color: const Color(0xEBFFFFFF),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Text(
                  _galatWilayah ?? (_siap ? '${_titik.length} titik survei · $info' : 'Memuat data peta…'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        ),
        if (sorot != null)
          Positioned(
            top: 52,
            left: 8,
            right: 80,
            child: Align(
              alignment: Alignment.topLeft,
              child: InputChip(
                label: Text('Ruas: ${sorot.nama}', overflow: TextOverflow.ellipsis),
                onDeleted: () => setState(() => _sorot = null),
                backgroundColor: Colors.white,
              ),
            ),
          ),
        if (atribusi != null) atribusi,
        Positioned(
          right: 12,
          bottom: 16,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FloatingActionButton.small(
              heroTag: null,
              tooltip: 'Titik terdekat',
              onPressed: _lembarTerdekat,
              child: const Icon(Icons.near_me_outlined),
            ),
            const SizedBox(height: 8),
            FloatingActionButton.small(
              heroTag: null,
              tooltip: 'Posisi saya',
              onPressed: _kePosisiSaya,
              child: const Icon(Icons.my_location),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Rincian satu titik: foto, data, dan tombol Maps / Rute / Bagikan.
class _DetailTitik extends StatelessWidget {
  final TitikPeta t;
  final File? berkasLokal;
  final String website;
  final VoidCallback? onDetail;
  const _DetailTitik({required this.t, required this.berkasLokal, required this.website, required this.onDetail});

  Future<void> _luar(String u) async {
    try {
      await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Widget _foto() {
    Widget kosong(String teks) => Container(
          color: Colors.black12,
          alignment: Alignment.center,
          child: Text(teks, style: const TextStyle(color: Colors.black54)),
        );
    Widget isi;
    final f = berkasLokal;
    if (f != null && f.existsSync()) {
      isi = Image.file(f, fit: BoxFit.cover);
    } else if (t.fotoId.isNotEmpty) {
      isi = Image.network(
        'https://drive.google.com/thumbnail?id=${t.fotoId}&sz=w800',
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => kosong('Foto butuh internet'),
        loadingBuilder: (c, child, p) => p == null ? child : kosong('Memuat foto…'),
      );
    } else {
      isi = kosong('Foto belum tersedia');
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(height: 200, width: double.infinity, child: isi),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nama = t.ruas.trim().isEmpty ? '(Jalan tidak diisi)' : t.ruas.trim();
    final bawah = MediaQuery.of(context).viewPadding.bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bawah),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        _foto(),
        const SizedBox(height: 12),
        Text(nama, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        if (t.idRuas.isNotEmpty) Text(t.idRuas, style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (t.sta.isNotEmpty) Text('STA ${t.sta}'),
          if (t.kondisi.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: warnaKondisi(t.kondisi), borderRadius: BorderRadius.circular(10)),
              child: Text(t.kondisi, style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
          if (t.lokal && !t.terkirim)
            const Text('belum terkirim', style: TextStyle(color: Colors.deepOrange, fontSize: 12)),
        ]),
        const SizedBox(height: 4),
        Text([formatWaktu(t.waktu), if (t.petugas.isNotEmpty) t.petugas].join(' | ')),
        if (t.catatan.trim().isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('Catatan: ${t.catatan.trim()}')),
        const SizedBox(height: 4),
        Text(
          '${t.lat.toStringAsFixed(5)}, ${t.lon.toStringAsFixed(5)}'
          '${t.akurasi != null ? ' (akurasi ±${t.akurasi!.round()} m)' : ''} · arah ${t.bearing}°',
          style: const TextStyle(color: Colors.black54, fontSize: 12),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: () => _luar(urlMaps(t.lat, t.lon)),
            icon: const Icon(Icons.map_outlined),
            label: const Text('Maps'),
          ),
          OutlinedButton.icon(
            onPressed: () => _luar(urlRute(t.lat, t.lon)),
            icon: const Icon(Icons.directions),
            label: const Text('Rute'),
          ),
          OutlinedButton.icon(
            onPressed: () => Share.share(susunPesanBagikan(
              id: t.id,
              ruas: t.ruas,
              idRuas: t.idRuas,
              sta: t.sta,
              kondisi: t.kondisi,
              waktuIso: t.waktu,
              lat: t.lat,
              lon: t.lon,
              akurasi: t.akurasi,
              bearing: t.bearing,
              petugas: t.petugas,
              catatan: t.catatan,
              website: website,
              terkirim: t.terkirim,
            )),
            icon: const Icon(Icons.share),
            label: const Text('Bagikan'),
          ),
          if (onDetail != null)
            FilledButton.tonalIcon(
              onPressed: onDetail,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Detail / ubah'),
            ),
          if (t.terkirim)
            OutlinedButton.icon(
              onPressed: () => _luar(tautanFoto(website, t.id)),
              icon: const Icon(Icons.open_in_browser),
              label: const Text('Di website'),
            ),
        ]),
      ]),
    );
  }
}

/// Pencarian titik survei dan ruas SK.
class _SheetCari extends StatefulWidget {
  final List<TitikPeta> titik;
  final List<Garis> garis;
  final void Function(TitikPeta) onTitik;
  final void Function(Garis) onGaris;
  const _SheetCari({required this.titik, required this.garis, required this.onTitik, required this.onGaris});

  @override
  State<_SheetCari> createState() => _SheetCariState();
}

class _SheetCariState extends State<_SheetCari> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final rt = cariTitik(widget.titik, _q);
    final rg = cariGaris(widget.garis, _q);
    final tinggi = MediaQuery.of(context).size.height * 0.8;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: tinggi,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Nama jalan, ID ruas, STA, petugas, kecamatan',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: _q.trim().isEmpty
                ? const Center(
                    child: Text('Ketik untuk mencari titik survei dan ruas SK.', style: TextStyle(color: Colors.black54)))
                : (rt.isEmpty && rg.isEmpty)
                    ? const Center(child: Text('Tidak ada hasil.', style: TextStyle(color: Colors.black54)))
                    : ListView(children: [
                        if (rt.isNotEmpty)
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
                            child: Text('Titik survei', style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                        for (final t in rt)
                          ListTile(
                            dense: true,
                            leading: Icon(Icons.navigation, color: warnaKondisi(t.kondisi)),
                            title: Text(t.ruas.isEmpty ? '(Jalan tidak diisi)' : t.ruas),
                            subtitle: Text([
                              if (t.sta.isNotEmpty) 'STA ${t.sta}',
                              formatWaktu(t.waktu),
                              if (t.petugas.isNotEmpty) t.petugas,
                            ].join(' | ')),
                            onTap: () => widget.onTitik(t),
                          ),
                        if (rg.isNotEmpty)
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: Text('Ruas SK Jalan', style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                        for (final r in rg)
                          ListTile(
                            dense: true,
                            leading: Icon(Icons.timeline,
                                color: r.jenis == 'D' ? const Color(0xFFD9822B) : const Color(0xFF1F5FBF)),
                            title: Text(r.nama),
                            subtitle: Text([r.id, r.kec, r.desa].where((s) => s.isNotEmpty).join(' | ')),
                            onTap: () => widget.onGaris(r),
                          ),
                      ]),
          ),
        ]),
      ),
    );
  }
}
