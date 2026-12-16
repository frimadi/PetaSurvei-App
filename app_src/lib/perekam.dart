// [FITUR: Tracking trase]  Perekam trase GPS. Tetap berjalan saat layar mati lewat layanan latar depan (notifikasi tetap).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geolocator_android/geolocator_android.dart';
import 'package:path_provider/path_provider.dart';
import 'gudang.dart';
import 'trase.dart';

enum StatusRekam { diam, merekam, jeda }

/// Hidup selama aplikasi hidup (dibuat di main), jadi tetap merekam saat pindah tab.
class Perekam extends ChangeNotifier {
  final Gudang gudang;
  Perekam(this.gudang);

  StatusRekam status = StatusRekam.diam;
  Trase? aktif;
  List<Trase> selesai = []; // terbaru di depan
  String pesan = '';
  bool adaSisa = false; // rekaman sebelumnya terputus (aplikasi tertutup) dan masih bisa dilanjutkan

  StreamSubscription<Position>? _langganan;
  int _sejakSimpan = 0;
  int? _mulaiJedaMs;
  File? _fSelesai;
  File? _fAktif;

  double get jarakM => aktif?.jarakM ?? 0;
  int get jumlahTitik => aktif?.titik.length ?? 0;
  TitikTrase? get terakhir => (aktif == null || aktif!.titik.isEmpty) ? null : aktif!.titik.last;

  double get _intervalM => double.tryParse(gudang.baca('trk_interval', '5')) ?? 5;
  double get _akurasiMaks => double.tryParse(gudang.baca('trk_akurasi', '30')) ?? 30;

  Future<void> muat() async {
    final d = await getApplicationDocumentsDirectory();
    _fSelesai = File('${d.path}/trase.json');
    _fAktif = File('${d.path}/trase_aktif.json');
    try {
      if (await _fSelesai!.exists()) {
        final j = jsonDecode(await _fSelesai!.readAsString());
        if (j is List) {
          final out = <Trase>[];
          for (final e in j) {
            if (e is Map) {
              final t = Trase.dari(e);
              if (t != null) out.add(t);
            }
          }
          selesai = out;
        }
      }
    } catch (_) {
      selesai = [];
    }
    try {
      if (await _fAktif!.exists()) {
        final j = jsonDecode(await _fAktif!.readAsString());
        if (j is Map) {
          final t = Trase.dari(j);
          if (t != null && t.titik.isNotEmpty) {
            aktif = t;
            adaSisa = true;
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _simpanSelesai() async {
    final f = _fSelesai;
    if (f != null) await f.writeAsString(jsonEncode([for (final t in selesai) t.toJson()]));
  }

  Future<void> _simpanAktif() async {
    final f = _fAktif;
    final t = aktif;
    if (f == null) return;
    if (t == null) {
      if (await f.exists()) await f.delete();
    } else {
      await f.writeAsString(jsonEncode(t.toJson()));
    }
  }

  Future<bool> _izin() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      pesan = 'GPS belum menyala. Nyalakan lokasi lalu coba lagi.';
      return false;
    }
    var izin = await Geolocator.checkPermission();
    if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
    if (izin == LocationPermission.denied || izin == LocationPermission.deniedForever) {
      pesan = 'Izin lokasi ditolak. Aktifkan di pengaturan HP.';
      return false;
    }
    return true;
  }

  void _mulaiAliran() {
    _langganan?.cancel();
    final jarak = _intervalM;
    final pengaturan = AndroidSettings(
      accuracy: LocationAccuracy.best,
      distanceFilter: jarak.round(),
      intervalDuration: const Duration(seconds: 3),
      foregroundNotificationConfig: ForegroundNotificationConfig(
        notificationTitle: 'Survei Jalan: merekam trase',
        notificationText: 'Perekaman berjalan. Ketuk untuk membuka aplikasi.',
        enableWakeLock: true,
        setOngoing: true,
      ),
    );
    _langganan = Geolocator.getPositionStream(locationSettings: pengaturan).listen(_posisiBaru, onError: (Object e) {
      pesan = 'Pembacaan GPS terganggu. Perekaman dijeda.';
      jeda();
    });
  }

  void _posisiBaru(Position p) {
    final t = aktif;
    if (t == null || status != StatusRekam.merekam) return;
    final baru = TitikTrase(p.latitude, p.longitude, DateTime.now().millisecondsSinceEpoch, p.accuracy);
    if (!terimaTitik(terakhir, baru, jarakMin: _intervalM, akurasiMaks: _akurasiMaks)) return;
    t.titik.add(baru);
    _sejakSimpan++;
    if (_sejakSimpan >= 10) {
      _sejakSimpan = 0;
      unawaited(_simpanAktif());
    }
    notifyListeners();
  }

  /// Mulai rekaman baru. Mengembalikan false bila gagal (lihat [pesan]).
  Future<bool> mulai(String nama) async {
    if (status != StatusRekam.diam) return false;
    pesan = '';
    if (!await _izin()) {
      notifyListeners();
      return false;
    }
    final w = waktuSekarangIso();
    aktif = Trase(id: 'T-${buatId(w)}', nama: nama.trim().isEmpty ? 'Trase ${formatWaktu(w)}' : nama.trim(), mulai: w);
    adaSisa = false;
    status = StatusRekam.merekam;
    _sejakSimpan = 0;
    _mulaiAliran();
    await _simpanAktif();
    notifyListeners();
    return true;
  }

  /// Lanjutkan rekaman yang terputus saat aplikasi tertutup.
  Future<bool> lanjutkanSisa() async {
    if (!adaSisa || aktif == null) return false;
    pesan = '';
    if (!await _izin()) {
      notifyListeners();
      return false;
    }
    adaSisa = false;
    status = StatusRekam.merekam;
    _mulaiAliran();
    notifyListeners();
    return true;
  }

  void jeda() {
    if (status != StatusRekam.merekam) return;
    status = StatusRekam.jeda;
    _mulaiJedaMs = DateTime.now().millisecondsSinceEpoch;
    _langganan?.cancel();
    _langganan = null;
    unawaited(_simpanAktif());
    notifyListeners();
  }

  Future<void> lanjut() async {
    if (status != StatusRekam.jeda) return;
    pesan = '';
    if (!await _izin()) {
      notifyListeners();
      return;
    }
    final m = _mulaiJedaMs;
    if (m != null && aktif != null) aktif!.jedaMs += DateTime.now().millisecondsSinceEpoch - m;
    _mulaiJedaMs = null;
    status = StatusRekam.merekam;
    _mulaiAliran();
    notifyListeners();
  }

  /// Hentikan dan simpan. Trase tanpa titik cukup (kurang dari 2) dibuang. Mengembalikan trase tersimpan atau null.
  Future<Trase?> selesaiRekam() async {
    final t = aktif;
    if (t == null) return null;
    await _langganan?.cancel();
    _langganan = null;
    status = StatusRekam.diam;
    adaSisa = false;
    aktif = null;
    _mulaiJedaMs = null;
    Trase? hasil;
    if (t.titik.length >= 2) {
      t.selesai = waktuSekarangIso();
      selesai.insert(0, t);
      await _simpanSelesai();
      hasil = t;
    } else {
      pesan = 'Rekaman terlalu pendek, tidak disimpan.';
    }
    await _simpanAktif();
    notifyListeners();
    return hasil;
  }

  /// Buang rekaman aktif tanpa menyimpan.
  Future<void> batalkan() async {
    await _langganan?.cancel();
    _langganan = null;
    status = StatusRekam.diam;
    adaSisa = false;
    aktif = null;
    await _simpanAktif();
    notifyListeners();
  }

  Future<void> hapus(Trase t) async {
    selesai.remove(t);
    await _simpanSelesai();
    notifyListeners();
  }

  Future<void> ubahNama(Trase t, String nama) async {
    if (nama.trim().isEmpty) return;
    t.nama = nama.trim();
    await _simpanSelesai();
    notifyListeners();
  }

  @override
  void dispose() {
    _langganan?.cancel();
    super.dispose();
  }
}
