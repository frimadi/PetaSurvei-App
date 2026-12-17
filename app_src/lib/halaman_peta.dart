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
import 'atribut.dart';
import 'cache_foto.dart';
import 'daftar_ruas.dart';
import 'data_peta.dart';
import 'gaya_peta.dart';
import 'gudang.dart';
import 'halaman_antrean.dart';
import 'halaman_impor.dart';
import 'halaman_keterangan.dart';
import 'halaman_peta_online.dart';
import 'halaman_siapkan.dart';
import 'halaman_trase.dart';
import 'filter_titik.dart';
import 'impor.dart';
import 'ketuk_garis.dart';
import 'keterangan.dart';
import 'label_lapisan.dart';
import 'klaster.dart';
import 'layanan.dart';
import 'lembar_atribut.dart';
import 'lembar_ekspor.dart';
import 'lembar_filter.dart';
import 'lembar_gaya.dart';
import 'lembar_ruas.dart';
import 'penempat_wilayah.dart';
import 'penyimpanan_lokal.dart';
import 'perekam.dart';
import 'tautan.dart';
import 'titik_server.dart';
import 'trase.dart';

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
const _warnaKeterangan = Color(0xFF8E24AA);
const _warnaTrase = Color(0xFFE53935);

/// Tab Peta: digambar langsung oleh aplikasi dari data yang tersimpan di HP (trase SK, batas kecamatan,
/// titik desa, titik survei), sehingga bisa dipakai tanpa sinyal. Peta dasar (OSM/Esri) hanya tampil bila ada sinyal.
class HalamanPeta extends StatefulWidget {
  final Gudang gudang;
  final DaftarRuas daftarRuas;
  final TitikServer titikServer;
  final ValueNotifier<String?> fotoMasuk;
  final Layanan layanan;
  const HalamanPeta({
    super.key,
    required this.gudang,
    required this.daftarRuas,
    required this.titikServer,
    required this.fotoMasuk,
    required this.layanan,
  });

  @override
  State<HalamanPeta> createState() => _HalamanPetaState();
}

class _HalamanPetaState extends State<HalamanPeta> {
  final MapController _mc = MapController();
  Gudang get g => widget.gudang;
  Layanan get ly => widget.layanan;

  bool _siap = false; // pemuatan data wilayah selesai (berhasil atau gagal)
  String? _galatWilayah;
  List<Garis> _semuaGaris = [];
  List<Garis> _garisKab = [];
  List<Garis> _garisDesa = [];
  List<List<LatLng>> _ptsKab = []; // titik sudah diubah ke LatLng sekali saja (hemat saat warna diganti)
  List<List<LatLng>> _ptsDesa = [];
  List<Polyline> _plKab = [];
  List<Polyline> _plDesa = [];
  List<Polygon> _pgKec = [];
  List<TitikDesa> _titikDesa = [];
  final Map<String, Garis> _garisById = {};

  List<TitikPeta> _titik = [];
  List<TitikPeta> _titikTampil = []; // titik yang lolos filter
  Map<String, TempatTitik> _tempat = {};
  PenempatWilayah? _penempat;
  AtributSk? _atrKab;
  AtributSk? _atrDesa;
  List<LabelGaris> _labelImporAll = [];
  final Map<String, String> _sigLabelImpor = {};
  final Map<String, List<LabelGaris>> _cacheLabelImpor = {};
  FilterTitik get _filter => ly.filterPeta.nilai;
  set _filter(FilterTitik v) => ly.filterPeta.nilai = v;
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
  late bool _lKet;
  late bool _lTrase;
  late String _dasar; // osm | esri | tanpa
  late GayaPeta _gaya;

  // Kamera (diperbarui dengan jeda singkat agar peta tetap lancar)
  double _zoom = 8.5;
  double _zoomBaru = 8.5;
  LatLngBounds? _batas;
  LatLngBounds? _batasBaru;
  Timer? _tunda;
  List<LabelGaris> _labelAll = [];
  List<LabelGaris> _labelTampil = [];

  // Ukur jarak
  bool _ukur = false;
  final List<LatLng> _titikUkur = [];

  // Lapisan impor
  List<Polyline> _plImpor = [];
  List<Polygon> _pgImpor = [];
  List<Marker> _mkImpor = [];

  // Trase
  final Map<String, List<LatLng>> _cacheTrase = {};
  Timer? _jam;

  @override
  void initState() {
    super.initState();
    _kab = g.baca('pl_kab', '1') == '1';
    _desa = g.baca('pl_desa', '1') == '1';
    _kec = g.baca('pl_kec', '1') == '1';
    _tDesa = g.baca('pl_tdesa', '0') == '1';
    _lKet = g.baca('pl_ket', '1') == '1';
    _lTrase = g.baca('pl_trase', '1') == '1';
    final d = g.baca('petaDasar', 'osm');
    _dasar = (d == 'osm' || d == 'esri' || d == 'tanpa') ? d : 'osm';
    _gaya = GayaPeta.dariTeks((k) => g.baca(k));
    _hitungTitik();
    _susunImpor();
    widget.titikServer.addListener(_titikBerubah);
    g.addListener(_titikBerubah);
    widget.fotoMasuk.addListener(_fotoBaru);
    ly.keterangan.addListener(_lainBerubah);
    ly.impor.addListener(_imporBerubah);
    ly.perekam.addListener(_rekamBerubah);
    _idTertunda = widget.fotoMasuk.value;
    _muatWilayah();
    _mulaiLokasi();
    widget.titikServer.perbaruiOtomatis();
    _rekamBerubah();
  }

  @override
  void dispose() {
    widget.titikServer.removeListener(_titikBerubah);
    g.removeListener(_titikBerubah);
    widget.fotoMasuk.removeListener(_fotoBaru);
    ly.keterangan.removeListener(_lainBerubah);
    ly.impor.removeListener(_imporBerubah);
    ly.perekam.removeListener(_rekamBerubah);
    _tunda?.cancel();
    _jam?.cancel();
    _langgananPosisi?.cancel();
    _mc.dispose();
    super.dispose();
  }

  // ---------- Data ----------

  void _hitungTitik() {
    _titik = gabung(widget.titikServer.daftar, [for (final t in g.daftar) titikPetaDariLokal(t)]);
    _saringTitik();
  }

  /// Menerapkan filter ke semua titik. Kecamatan dan desa dihitung sekali per titik (di-cache).
  void _saringTitik() {
    final p = _penempat;
    if (p != null) _tempat = p.petaUntuk(_titik);
    _titikTampil = terapkanFilter(_titik, _filter, _tempat);
  }

  void _titikBerubah() {
    if (!mounted) return;
    setState(_hitungTitik);
  }

  void _lainBerubah() {
    if (mounted) setState(() {});
  }

  void _imporBerubah() {
    if (!mounted) return;
    setState(_susunImpor);
  }

  /// Jam satu detik hanya berjalan saat merekam, untuk memperbarui durasi di layar.
  void _rekamBerubah() {
    if (!mounted) return;
    final merekam = ly.perekam.status == StatusRekam.merekam;
    if (merekam && _jam == null) {
      _jam = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!merekam && _jam != null) {
      _jam?.cancel();
      _jam = null;
    }
    setState(() {});
  }

  List<LatLng> _ke(List<double> f) => [for (var i = 0; i + 1 < f.length; i += 2) LatLng(f[i + 1], f[i])];

  List<Polyline> _bangunGaris(List<List<LatLng>> pts, Color warna, double lebar) =>
      [for (final p in pts) Polyline(points: p, strokeWidth: lebar, color: warna)];

  List<List<LatLng>> _ubahKeLatLng(List<Garis> d) => [
        for (final r in d)
          for (final b in r.bagian) _ke(b),
      ];

  /// Menyusun ulang garis jalan sesuai warna dan tebal pilihan pengguna.
  void _terapkanGaya() {
    _plKab = _bangunGaris(_ptsKab, Color(_gaya.warnaKab), _gaya.lebarKab);
    _plDesa = _bangunGaris(_ptsDesa, Color(_gaya.warnaDesa), _gaya.lebarDesa);
    _hitungLabel();
  }

  void _susunImpor() {
    final pl = <Polyline>[];
    final pg = <Polygon>[];
    final mk = <Marker>[];
    final lb = <LabelGaris>[];
    for (final l in ly.impor.daftar) {
      if (!l.aktif) continue;
      final w = Color(l.warna);
      final uk = 10 + 2 * l.tebal; // ukuran ikon titik
      if (l.labelAktif && l.termuat) {
        final kunci = kunciLabelSah(l.kolomLabel, l.fitur);
        final sig = '$kunci|${l.fitur.length}|${l.warna}';
        if (_sigLabelImpor[l.id] != sig) {
          _sigLabelImpor[l.id] = sig;
          _cacheLabelImpor[l.id] = labelLapisan(l.fitur, kunci, warna: l.warna);
        }
        lb.addAll(_cacheLabelImpor[l.id] ?? const []);
      }
      for (final f in l.fitur) {
        if (f.jenis == 'garis') {
          for (final b in f.bagian) {
            pl.add(Polyline(points: _ke(b), strokeWidth: l.tebal, color: w));
          }
        } else if (f.jenis == 'poligon') {
          for (final b in f.bagian) {
            pg.add(Polygon(points: _ke(b), borderColor: w, borderStrokeWidth: l.tebal));
          }
        } else if (f.bagian.isNotEmpty && f.bagian.first.length >= 2) {
          final b = f.bagian.first;
          mk.add(Marker(
            point: LatLng(b[1], b[0]),
            width: uk + 8,
            height: uk + 8,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _infoFitur(l, f),
              child: Center(
                child: Container(
                  width: uk,
                  height: uk,
                  decoration: BoxDecoration(color: w, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                ),
              ),
            ),
          ));
        }
      }
    }
    _plImpor = pl;
    _pgImpor = pg;
    _mkImpor = mk;
    _labelImporAll = lb;
    _hitungLabel();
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
      final pgKec = <Polygon>[
        for (final k in w.kec)
          Polygon(points: _ke(k.cincin), borderColor: const Color(0xFF6B6B6B), borderStrokeWidth: 1.3),
      ];
      setState(() {
        _garisKab = w.kab;
        _garisDesa = w.desa;
        _ptsKab = _ubahKeLatLng(w.kab);
        _ptsDesa = _ubahKeLatLng(w.desa);
        _semuaGaris = [...w.kab, ...w.desa];
        for (final r in _semuaGaris) {
          _garisById[r.id] = r;
        }
        _labelAll = labelDariGaris(_semuaGaris);
        _pgKec = pgKec;
        _titikDesa = w.titikDesa;
        _penempat = PenempatWilayah(w.kec, w.titikDesa);
        _saringTitik();
        _siap = true;
        _terapkanGaya();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          _kameraBerubah(_mc.camera);
        } catch (_) {}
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

  // ---------- Kamera, cluster, nama jalan ----------

  void _kameraBerubah(MapCamera camera) {
    _zoomBaru = camera.zoom;
    _batasBaru = camera.visibleBounds;
    if (_tunda?.isActive ?? false) return;
    _tunda = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      setState(() {
        _zoom = _zoomBaru;
        _batas = _batasBaru;
        _zoomDekat = _zoom >= 12.5;
        _hitungLabel();
      });
    });
  }

  void _hitungLabel() {
    final b = _batas;
    if (b == null) {
      _labelTampil = const [];
      return;
    }
    // Nama jalan SK (zoom 12+) dan label lapisan impor (zoom 13+) bersaing di satu kisi agar tidak bertumpuk.
    final semua = <LabelGaris>[
      if (_gaya.namaJalan && _zoom >= 12) ..._labelAll,
      if (_zoom >= 13) ..._labelImporAll,
    ];
    if (semua.isEmpty) {
      _labelTampil = const [];
      return;
    }
    _labelTampil = pilihLabel(semua, _zoom, selatan: b.south, utara: b.north, barat: b.west, timur: b.east);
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

  void _lihatBatas(double x1, double y1, double x2, double y2, {double maxZoom = 18}) {
    try {
      _mc.fitCamera(CameraFit.bounds(
        bounds: LatLngBounds(LatLng(y1, x1), LatLng(y2, x2)),
        padding: const EdgeInsets.all(48),
        maxZoom: maxZoom,
      ));
    } catch (_) {}
  }

  void _pilih(TitikPeta t, {bool geser = true}) {
    // Titik di luar filter (mis. dari tautan atau pencarian) tetap dibuka: filter dilonggarkan.
    final longgar = !_filter.lolos(t, _tempat[t.id]);
    if (longgar) {
      _filter = const FilterTitik();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Titik ini di luar filter, jadi filter dilonggarkan.')));
    }
    setState(() {
      _dipilih = t.id;
      if (longgar) _saringTitik();
    });
    if (geser) _geser(LatLng(t.lat, t.lon), 16);
    _lembarDetail(t);
  }

  void _pilihRuas(Garis r) {
    setState(() => _sorot = r.id);
    final b = r.batas();
    if (b.every((v) => v.isFinite)) _lihatBatas(b[0], b[1], b[2], b[3], maxZoom: 17);
  }

  void _zoomKeKlaster(Klaster k) {
    try {
      final pts = [for (final t in k.anggota) LatLng(t.lat, t.lon)];
      _mc.fitCamera(CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(pts),
        padding: const EdgeInsets.all(64),
        maxZoom: 19,
      ));
    } catch (_) {}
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
        berkasCache: ly.cacheFoto.berkas(t.id),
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
    final hasil = terdekat(_titikTampil, p.latitude, p.longitude, 10);
    if (hasil.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_titik.isEmpty ? 'Belum ada titik survei di data HP.' : 'Tidak ada titik pada filter ini. Ubah filter dulu.')));
      return;
    }
    final tersembunyi = _titik.length - _titikTampil.length;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Titik terdekat dari posisi Anda', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          if (tersembunyi > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Filter menyembunyikan $tersembunyi titik.', style: const TextStyle(color: Colors.black54, fontSize: 12)),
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
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) {
          void ubah(String kunci, bool v, VoidCallback atur) {
            setState(atur);
            setSheet(() {});
            g.tulis(kunci, v ? '1' : '0');
          }

          return SafeArea(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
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
                SwitchListTile(
                  title: const Text('Titik keterangan'),
                  value: _lKet,
                  onChanged: (v) => ubah('pl_ket', v, () => _lKet = v),
                ),
                SwitchListTile(
                  title: const Text('Trase rekaman'),
                  value: _lTrase,
                  onChanged: (v) => ubah('pl_trase', v, () => _lTrase = v),
                ),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Tampilan jalan'),
                  subtitle: const Text('Warna, tebal garis, nama jalan'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(c);
                    _bukaGaya();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.upload_file),
                  title: const Text('Lapisan impor'),
                  subtitle: Text('${ly.impor.daftar.length} lapisan (GeoJSON, GPX, KML)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(c);
                    _bukaImpor();
                  },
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
            ),
          );
        },
      ),
    );
  }

  // ---------- Gaya, impor, ekspor, siapkan ----------

  Future<void> _bukaGaya() => lembarGaya(context, gudang: g, gaya: _gaya, berubah: () {
        if (mounted) setState(_terapkanGaya);
      });

  void _bukaImpor() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HalamanImpor(store: ly.impor, onZoom: _zoomKeLapisan),
      ),
    );
  }

  void _zoomKeLapisan(LapisanTersimpan l) {
    final b = batasFitur(l.fitur);
    if (b == null) return;
    if (!l.aktif) {
      l.aktif = true;
      ly.impor.perbarui();
    }
    _lihatBatas(b[0], b[1], b[2], b[3]);
  }

  void _infoFitur(LapisanTersimpan l, FiturImpor f) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(f.nama.isEmpty ? '(tanpa nama)' : f.nama, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            Text('Lapisan: ${l.nama} · ${f.jenis}', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 8),
            if (f.atribut.isEmpty) const Text('Tidak ada atribut.', style: TextStyle(color: Colors.black54)),
            if (f.atribut.isNotEmpty && saringAtribut(f.atribut, l.atributTampil, sembunyiKosong: l.sembunyiKosong).isEmpty)
              const Text('Semua kolom disembunyikan.', style: TextStyle(color: Colors.black54)),
            for (final e in saringAtribut(f.atribut, l.atributTampil, sembunyiKosong: l.sembunyiKosong).take(60))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 110, child: Text(e.key, style: const TextStyle(color: Colors.black54))),
                  Expanded(child: Text(e.value)),
                ]),
              ),
            if (f.atribut.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    Navigator.pop(c);
                    await _aturAtributLapisan(l);
                    if (mounted) _infoFitur(l, f);
                  },
                  icon: const Icon(Icons.checklist),
                  label: const Text('Atur kolom'),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _aturAtributLapisan(LapisanTersimpan l) async {
    final profil = profilKolom([for (final f in l.fitur) f.atribut]);
    final h = await lembarAtribut(
      context,
      judul: 'Atribut di rincian: ${l.nama}',
      kolom: profil,
      terpilih: l.atributTampil ?? {for (final k in profil) k.nama},
      sembunyiKosong: l.sembunyiKosong,
      ketSetelUlang: 'Tampilkan semua',
    );
    if (h == null) return;
    l.atributTampil = h.tampil;
    l.sembunyiKosong = h.sembunyiKosong;
    await ly.impor.perbarui();
  }

  void _bukaSiapkan() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HalamanSiapkan(titikServer: widget.titikServer, daftarRuas: widget.daftarRuas, cache: ly.cacheFoto),
      ),
    );
  }

  void _bukaEkspor() {
    lembarEkspor(
      context,
      titik: _titikTampil,
      titikSemua: _titik,
      ketFilter: _filter.ringkas(),
      keterangan: ly.keterangan.daftar,
      trase: ly.perekam.selesai,
    );
  }

  // ---------- Ukur jarak ----------

  double _panjangUkur() {
    var m = 0.0;
    for (var i = 1; i < _titikUkur.length; i++) {
      m += jarakMeter(_titikUkur[i - 1].latitude, _titikUkur[i - 1].longitude, _titikUkur[i].latitude, _titikUkur[i].longitude);
    }
    return m;
  }

  void _toggleUkur() {
    setState(() {
      _ukur = !_ukur;
      if (!_ukur) _titikUkur.clear();
    });
    if (_ukur) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ketuk peta untuk menambah titik ukur.')));
    }
  }

  // ---------- Ketuk dan tahan ----------

  void _ketuk(TapPosition tp, LatLng p) {
    if (_ukur) {
      setState(() => _titikUkur.add(p));
      return;
    }
    final tol = 22 * meterPerPiksel(p.latitude, _zoom);
    for (final l in ly.impor.daftar) {
      if (!l.aktif) continue;
      final f = fiturTerdekat(l.fitur, p.latitude, p.longitude, tol);
      if (f != null) {
        _infoFitur(l, f);
        return;
      }
    }
    // Trase SK Jalan (hanya lapisan yang sedang tampil).
    final tolSk = 18 * meterPerPiksel(p.latitude, _zoom);
    final hit = <MapEntry<Garis, double>>[
      if (_kab) ...garisDekat(_garisKab, p.latitude, p.longitude, tolSk),
      if (_desa) ...garisDekat(_garisDesa, p.latitude, p.longitude, tolSk),
    ]..sort((a, b) => a.value.compareTo(b.value));
    if (hit.isEmpty) return;
    final atas = hit.length > 5 ? hit.sublist(0, 5) : hit;
    if (atas.length == 1 || atas[1].value - atas[0].value > tolSk * 0.45) {
      _bukaRuas(atas.first.key);
    } else {
      _lembarPilihRuas(atas);
    }
  }

  Future<AtributSk?> _muatAtribut(String jenis) async {
    final ada = jenis == 'D' ? _atrDesa : _atrKab;
    if (ada != null) return ada;
    try {
      final t = await rootBundle.loadString(jenis == 'D' ? 'assets/data/atr_desa.json' : 'assets/data/atr_kab.json');
      final a = await compute(uraiAtributSk, t);
      if (jenis == 'D') {
        _atrDesa = a;
      } else {
        _atrKab = a;
      }
      return a;
    } catch (_) {
      return null;
    }
  }

  Set<String> _tampilSk(String jenis) => tampilDariTeks(g.baca('atr_tampil_$jenis')) ?? atributBawaan(jenis);

  Future<void> _bukaRuas(Garis r) async {
    setState(() => _sorot = r.id);
    final a = await _muatAtribut(r.jenis);
    if (!mounted) return;
    final foto = [
      for (final t in _titik)
        if (t.idRuas == r.id) t,
    ];
    await lembarRuas(
      context,
      ruas: r,
      atribut: a,
      tampil: _tampilSk(r.jenis),
      jumlahFoto: foto.length,
      onZoom: () => _pilihRuas(r),
      onFoto: () => _daftarFotoRuas(r, foto),
      onAtur: () => _aturAtributSk(r),
    );
  }

  Future<void> _aturAtributSk(Garis r) async {
    final a = await _muatAtribut(r.jenis);
    if (a == null || !mounted) return;
    final h = await lembarAtribut(
      context,
      judul: 'Kolom rincian ruas SK ${r.jenis == 'D' ? 'Desa' : 'Kabupaten'}',
      kolom: a.profil(),
      terpilih: _tampilSk(r.jenis),
      sembunyiKosong: true,
      bisaSembunyiKosong: false,
    );
    if (h != null) await g.tulis('atr_tampil_${r.jenis}', tampilKeTeks(h.tampil));
    if (mounted) _bukaRuas(r);
  }

  Future<void> _lembarPilihRuas(List<MapEntry<Garis, double>> hit) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Beberapa ruas di dekat ketukan', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          for (final e in hit)
            ListTile(
              leading: Icon(Icons.timeline, color: Color(e.key.jenis == 'D' ? _gaya.warnaDesa : _gaya.warnaKab)),
              title: Text(e.key.nama.isEmpty ? '(tanpa nama)' : e.key.nama),
              subtitle: Text(['SK ${e.key.jenis == 'D' ? 'Desa' : 'Kabupaten'}', if (e.key.kec.isNotEmpty) e.key.kec].join(' · ')),
              trailing: Text(teksJarak(e.value)),
              onTap: () {
                Navigator.pop(c);
                _bukaRuas(e.key);
              },
            ),
        ]),
      ),
    );
  }

  Future<void> _daftarFotoRuas(Garis r, List<TitikPeta> foto) async {
    final urut = [...foto]..sort((a, b) => b.waktu.compareTo(a.waktu));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.7),
          child: ListView(shrinkWrap: true, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Foto di ${r.nama.isEmpty ? r.id : r.nama} (${urut.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            for (final t in urut.take(100))
              ListTile(
                leading: Icon(Icons.place, color: warnaKondisi(t.kondisi)),
                title: Text(t.sta.isEmpty ? '(STA tidak diisi)' : 'STA ${t.sta}'),
                subtitle: Text([t.kondisi, if (t.waktu.length >= 10) t.waktu.substring(0, 10)].where((s) => s.isNotEmpty).join(' | ')),
                onTap: () {
                  Navigator.pop(c);
                  _pilih(t);
                },
              ),
          ]),
        ),
      ),
    );
  }

  void _bukaFilter() {
    lembarFilter(
      context,
      semua: _titik,
      tempat: _tempat,
      awal: _filter,
      sekarang: DateTime.now(),
      warnaKondisi: warnaKondisi,
      berubah: (f) {
        if (!mounted) return;
        setState(() {
          _filter = f;
          _saringTitik();
        });
      },
    );
  }

  void _tahan(TapPosition tp, LatLng p) {
    if (_ukur) return;
    formKeterangan(context, store: ly.keterangan, gudang: g, lat: p.latitude, lon: p.longitude);
  }

  // ---------- Rekam trase ----------

  Duration _durasiAktif() {
    final pr = ly.perekam;
    final t = pr.aktif;
    if (t == null) return Duration.zero;
    if (pr.status != StatusRekam.merekam) return t.durasi;
    final m = DateTime.tryParse(t.mulai);
    if (m == null) return t.durasi;
    final ms = DateTime.now().difference(m).inMilliseconds - t.jedaMs;
    return Duration(milliseconds: ms < 0 ? 0 : ms);
  }

  Future<void> _tombolRekam() async {
    final pr = ly.perekam;
    if (pr.status == StatusRekam.diam && !(pr.adaSisa && pr.aktif != null)) {
      final k = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Mulai merekam trase'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: k,
              decoration: const InputDecoration(labelText: 'Nama trase (opsional)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            const Text(
              'Rekaman tetap berjalan saat layar mati. Notifikasi tetap akan muncul selama merekam. '
              'Jangan matikan GPS dan jangan tutup paksa aplikasi.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Mulai')),
          ],
        ),
      );
      if (ok != true) return;
      final berhasil = await pr.mulai(k.text);
      if (!berhasil && mounted && pr.pesan.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pr.pesan)));
      }
      return;
    }
    await _lembarRekam();
  }

  Future<void> _lembarRekam() async {
    final pr = ly.perekam;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => AnimatedBuilder(
        animation: pr,
        builder: (context, _) {
          final t = pr.aktif;
          final sisa = pr.adaSisa && pr.status == StatusRekam.diam;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t?.nama ?? 'Rekaman', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(sisa
                    ? 'Rekaman sebelumnya terputus (aplikasi tertutup). ${pr.jumlahTitik} titik tersimpan.'
                    : '${teksJarak(pr.jarakM)} · ${teksDurasi(_durasiAktif())} · ${pr.jumlahTitik} titik'
                        '${pr.status == StatusRekam.jeda ? ' · dijeda' : ''}'),
                if (pr.pesan.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(pr.pesan, style: const TextStyle(color: Colors.deepOrange))),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (sisa)
                    FilledButton.icon(
                      onPressed: () async {
                        await pr.lanjutkanSisa();
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Lanjutkan'),
                    ),
                  if (pr.status == StatusRekam.merekam)
                    OutlinedButton.icon(onPressed: pr.jeda, icon: const Icon(Icons.pause), label: const Text('Jeda')),
                  if (pr.status == StatusRekam.jeda)
                    FilledButton.icon(onPressed: pr.lanjut, icon: const Icon(Icons.play_arrow), label: const Text('Lanjut')),
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      final hasil = await pr.selesaiRekam();
                      if (c.mounted) Navigator.pop(c);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(hasil == null ? (pr.pesan.isEmpty ? 'Rekaman dihentikan.' : pr.pesan) : 'Trase disimpan: ${hasil.nama}'),
                      ));
                    },
                    icon: const Icon(Icons.stop),
                    label: const Text('Selesai & simpan'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ya = await showDialog<bool>(
                        context: c,
                        builder: (d) => AlertDialog(
                          title: const Text('Buang rekaman?'),
                          content: const Text('Rekaman ini dihapus tanpa disimpan.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
                            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Buang')),
                          ],
                        ),
                      );
                      if (ya == true) {
                        await pr.batalkan();
                        if (c.mounted) Navigator.pop(c);
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Buang'),
                  ),
                ]),
              ]),
            ),
          );
        },
      ),
    );
  }

  List<LatLng> _ptsTrase(Trase t) {
    final c = _cacheTrase[t.id];
    if (c != null && c.length == t.titik.length) return c;
    final p = [for (final x in t.titik) LatLng(x.lat, x.lon)];
    _cacheTrase[t.id] = p;
    return p;
  }

  void _lihatTrase(Trase t) {
    if (t.titik.isEmpty) return;
    if (!_lTrase) {
      setState(() => _lTrase = true);
      g.tulis('pl_trase', '1');
    }
    var x1 = double.infinity, y1 = double.infinity, x2 = -double.infinity, y2 = -double.infinity;
    for (final p in t.titik) {
      x1 = math.min(x1, p.lon);
      x2 = math.max(x2, p.lon);
      y1 = math.min(y1, p.lat);
      y2 = math.max(y2, p.lat);
    }
    _lihatBatas(x1, y1, x2, y2);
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
    final biasa = <TitikPeta>[];
    for (final t in _titikTampil) {
      if (t.id == _dipilih) {
        terpilih = t;
      } else {
        biasa.add(t);
      }
    }
    for (final k in klasterkan(biasa, _zoom)) {
      out.add(k.tunggal ? _penanda(k.anggota.first, false) : _penandaKlaster(k));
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

  Marker _penandaKlaster(Klaster k) {
    final n = k.anggota.length;
    final ukuran = n >= 100 ? 48.0 : (n >= 10 ? 42.0 : 36.0);
    final warna = n >= 100 ? const Color(0xFFD9822B) : (n >= 10 ? const Color(0xFF3B7DDD) : const Color(0xFF2F6F6A));
    return Marker(
      point: LatLng(k.lat, k.lon),
      width: ukuran,
      height: ukuran,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _zoomKeKlaster(k),
        child: Container(
          decoration: BoxDecoration(
            color: warna,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
          ),
          alignment: Alignment.center,
          child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      ),
    );
  }

  List<Marker> _penandaLabel() => [
        for (final l in _labelTampil)
          Marker(
            point: LatLng(l.titik ? l.lat - 12 * meterPerPiksel(l.lat, _zoom) / 111320 : l.lat, l.lon),
            width: 130,
            height: 16,
            child: IgnorePointer(
              child: Center(
                child: Text(
                  l.nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: l.warna == null ? const Color(0xFF1B1B1B) : Color(l.warna!),
                    shadows: const [
                      Shadow(color: Colors.white, blurRadius: 3),
                      Shadow(color: Colors.white, blurRadius: 3),
                      Shadow(color: Colors.white, blurRadius: 3),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ];

  List<Marker> _penandaKeterangan() => [
        for (final k in ly.keterangan.daftar)
          Marker(
            point: LatLng(k.lat, k.lon),
            width: 30,
            height: 30,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => lembarKeterangan(context, k: k, store: ly.keterangan, gudang: g),
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: _warnaKeterangan,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 3)],
                  ),
                  child: const Icon(Icons.flag, size: 13, color: Colors.white),
                ),
              ),
            ),
          ),
      ];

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

  List<Polyline> _plTrase() {
    final out = <Polyline>[];
    if (_lTrase) {
      for (final t in ly.perekam.selesai) {
        if (t.titik.length >= 2) out.add(Polyline(points: _ptsTrase(t), strokeWidth: 4, color: _warnaTrase));
      }
    }
    final a = ly.perekam.aktif;
    if (a != null && a.titik.length >= 2) {
      out.add(Polyline(points: _ptsTrase(a), strokeWidth: 5, color: const Color(0xFFFF1744)));
    }
    return out;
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

  Widget _panelBawah() {
    final pr = ly.perekam;
    final anak = <Widget>[];
    if (pr.status != StatusRekam.diam) {
      anak.add(Material(
        elevation: 2,
        borderRadius: BorderRadius.circular(8),
        color: const Color(0xF2FFFFFF),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: _lembarRekam,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(pr.status == StatusRekam.merekam ? Icons.fiber_manual_record : Icons.pause_circle_filled,
                  size: 16, color: pr.status == StatusRekam.merekam ? Colors.red : Colors.orange),
              const SizedBox(width: 6),
              Text('${pr.status == StatusRekam.merekam ? 'Merekam' : 'Dijeda'} · ${teksJarak(pr.jarakM)} · ${teksDurasi(_durasiAktif())}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ));
    }
    if (_ukur) {
      if (anak.isNotEmpty) anak.add(const SizedBox(height: 6));
      anak.add(Material(
        elevation: 2,
        borderRadius: BorderRadius.circular(8),
        color: const Color(0xF2FFFFFF),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.straighten, size: 18),
            const SizedBox(width: 6),
            Text(_titikUkur.length < 2 ? 'Ketuk peta untuk mengukur' : 'Jarak: ${teksJarak(_panjangUkur())} (${_titikUkur.length} titik)',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            IconButton(
              tooltip: 'Batalkan titik terakhir',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.undo, size: 18),
              onPressed: _titikUkur.isEmpty ? null : () => setState(_titikUkur.removeLast),
            ),
            IconButton(
              tooltip: 'Hapus semua titik',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              onPressed: _titikUkur.isEmpty ? null : () => setState(_titikUkur.clear),
            ),
            IconButton(
              tooltip: 'Selesai mengukur',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 18),
              onPressed: _toggleUkur,
            ),
          ]),
        ),
      ));
    }
    return Positioned(
      left: 8,
      right: 72,
      bottom: 28,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: anak),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ts = widget.titikServer;
    final sorot = _sorot == null ? null : _garisById[_sorot];
    final atribusi = _atribusi();
    final pr = ly.perekam;
    final merekam = pr.status != StatusRekam.diam || (pr.adaSisa && pr.aktif != null);
    final info = ts.diperbarui.length >= 10
        ? 'Data titik: ${formatWaktu(ts.diperbarui)}'
        : 'Data titik belum diunduh (ketuk tombol segarkan saat ada sinyal)';
    final plTrase = _plTrase();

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
              switch (v) {
                case 'online':
                  _bukaOnline();
                  break;
                case 'gaya':
                  _bukaGaya();
                  break;
                case 'ket':
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => HalamanDaftarKeterangan(
                        store: ly.keterangan,
                        gudang: g,
                        onLihat: (k) => _geser(LatLng(k.lat, k.lon), 17),
                      ),
                    ),
                  );
                  break;
                case 'trase':
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => HalamanTrase(perekam: ly.perekam, onLihat: _lihatTrase)),
                  );
                  break;
                case 'impor':
                  _bukaImpor();
                  break;
                case 'ekspor':
                  _bukaEkspor();
                  break;
                case 'siapkan':
                  _bukaSiapkan();
                  break;
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'gaya', child: Text('Tampilan jalan (warna, nama)')),
              PopupMenuItem(value: 'ket', child: Text('Titik keterangan')),
              PopupMenuItem(value: 'trase', child: Text('Trase rekaman')),
              PopupMenuItem(value: 'impor', child: Text('Lapisan impor')),
              PopupMenuItem(value: 'ekspor', child: Text('Ekspor data')),
              PopupMenuItem(value: 'siapkan', child: Text('Siapkan foto offline')),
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
            onPositionChanged: (camera, gerakan) => _kameraBerubah(camera),
            onTap: _ketuk,
            onLongPress: _tahan,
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
            if (_pgImpor.isNotEmpty) PolygonLayer(polygons: _pgImpor),
            if (_desa && _plDesa.isNotEmpty) PolylineLayer(polylines: _plDesa),
            if (_kab && _plKab.isNotEmpty) PolylineLayer(polylines: _plKab),
            if (_plImpor.isNotEmpty) PolylineLayer(polylines: _plImpor),
            if (plTrase.isNotEmpty) PolylineLayer(polylines: plTrase),
            if (sorot != null)
              PolylineLayer(polylines: [
                for (final b in sorot.bagian) Polyline(points: _ke(b), strokeWidth: 6, color: const Color(0xFFE5197A)),
              ]),
            if (_titikUkur.length >= 2)
              PolylineLayer(polylines: [Polyline(points: List<LatLng>.of(_titikUkur), strokeWidth: 3.5, color: const Color(0xFFFF6F00))]),
            if (_labelTampil.isNotEmpty) MarkerLayer(markers: _penandaLabel()),
            if (_tDesa && _titikDesa.isNotEmpty) MarkerLayer(markers: _penandaDesa()),
            if (_mkImpor.isNotEmpty) MarkerLayer(markers: _mkImpor),
            if (_lKet && ly.keterangan.daftar.isNotEmpty) MarkerLayer(markers: _penandaKeterangan()),
            MarkerLayer(markers: _penandaTitik()),
            if (_titikUkur.isNotEmpty)
              MarkerLayer(markers: [
                for (final p in _titikUkur)
                  Marker(
                    point: p,
                    width: 14,
                    height: 14,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6F00),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
              ]),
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
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: _siap ? _bukaFilter : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    if (_siap && _galatWilayah == null)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.filter_alt, size: 16, color: _filter.kosong ? Colors.black54 : const Color(0xFF2F6F6A)),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${_filter.ringkas()} · ${_titikTampil.length} dari ${_titik.length} titik',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, size: 18),
                      ]),
                    Text(
                      _galatWilayah ?? (_siap ? info : 'Memuat data peta…'),
                      style: const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                    if (_siap && _titik.isNotEmpty && _titikTampil.isEmpty)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        const Flexible(child: Text('Tidak ada foto pada filter ini.', style: TextStyle(fontSize: 12))),
                        TextButton(
                          onPressed: () => setState(() {
                            _filter = const FilterTitik();
                            _saringTitik();
                          }),
                          child: const Text('Tampilkan semua'),
                        ),
                      ]),
                  ]),
                ),
              ),
            ),
          ),
        ),
        if (sorot != null)
          Positioned(
            top: 70,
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
        _panelBawah(),
        Positioned(
          right: 12,
          bottom: 16,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FloatingActionButton.small(
              heroTag: null,
              tooltip: merekam ? 'Kontrol rekaman' : 'Rekam trase',
              backgroundColor: merekam ? Colors.red : null,
              foregroundColor: merekam ? Colors.white : null,
              onPressed: _tombolRekam,
              child: Icon(merekam ? Icons.fiber_manual_record : Icons.timeline),
            ),
            const SizedBox(height: 8),
            FloatingActionButton.small(
              heroTag: null,
              tooltip: _ukur ? 'Selesai mengukur' : 'Ukur jarak',
              backgroundColor: _ukur ? const Color(0xFFFF6F00) : null,
              foregroundColor: _ukur ? Colors.white : null,
              onPressed: _toggleUkur,
              child: const Icon(Icons.straighten),
            ),
            const SizedBox(height: 8),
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
  final File? berkasCache; // foto yang sudah diunduh untuk dipakai tanpa sinyal
  final String website;
  final VoidCallback? onDetail;
  const _DetailTitik(
      {required this.t, required this.berkasLokal, required this.berkasCache, required this.website, required this.onDetail});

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
    final fc = berkasCache;
    final url = tautanFotoTitik(t);
    if (f != null && f.existsSync()) {
      isi = Image.file(f, fit: BoxFit.cover);
    } else if (fc != null && fc.existsSync()) {
      isi = Image.file(fc, fit: BoxFit.cover);
    } else if (url != null) {
      isi = Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => kosong('Foto belum diunduh (butuh internet)'),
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
