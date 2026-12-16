// [FITUR: Foto offline]  Mengunduh foto titik survei ke HP agar bisa dilihat tanpa sinyal.
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'data_peta.dart';
import 'gudang.dart';

/// Tautan foto untuk sebuah titik: tautan langsung bila ada, kalau tidak miniatur Drive dari ID berkas.
String? tautanFotoTitik(TitikPeta t, {int lebar = 800}) {
  if (t.fotoUrl.isNotEmpty) return t.fotoUrl;
  if (t.fotoId.isNotEmpty) return 'https://drive.google.com/thumbnail?id=${t.fotoId}&sz=w$lebar';
  return null;
}

/// Perkiraan ukuran unduhan (byte) untuk [n] foto (rata-rata 200 KB per foto lebar 800 px).
int perkiraanByte(int n) => n * 200 * 1024;

String teksUkuran(int byte) {
  if (byte < 1024 * 1024) return '${(byte / 1024).round()} KB';
  return '${(byte / (1024 * 1024)).toStringAsFixed(byte < 10 * 1024 * 1024 ? 1 : 0)} MB';
}

class CacheFoto extends ChangeNotifier {
  final Gudang gudang;
  CacheFoto(this.gudang);

  late Directory _dir;
  final Set<String> _ada = {};
  int ukuranByte = 0;
  bool mengunduh = false;
  bool _batal = false;
  int selesai = 0;
  int total = 0;
  int gagal = 0;
  String pesan = '';

  /// Batas total cache (MB), diatur di halaman Siapkan lapangan. Bawaan 300.
  int get batasMb => int.tryParse(gudang.baca('cache_batas_mb', '300')) ?? 300;

  Future<void> muat() async {
    final d = await getApplicationDocumentsDirectory();
    _dir = Directory('${d.path}/cache_foto');
    if (!await _dir.exists()) await _dir.create(recursive: true);
    await _hitung();
  }

  Future<void> _hitung() async {
    _ada.clear();
    var b = 0;
    await for (final e in _dir.list()) {
      if (e is File && e.path.endsWith('.jpg')) {
        final nama = e.uri.pathSegments.last;
        _ada.add(nama.substring(0, nama.length - 4));
        b += await e.length();
      }
    }
    ukuranByte = b;
    notifyListeners();
  }

  int get jumlah => _ada.length;

  bool sudahAda(String idTitik) => _ada.contains(_aman(idTitik));

  File? berkas(String idTitik) {
    if (!_ada.contains(_aman(idTitik))) return null;
    final f = File('${_dir.path}/${_aman(idTitik)}.jpg');
    return f.existsSync() ? f : null;
  }

  String _aman(String id) => id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');

  /// Titik yang punya foto di server tetapi belum diunduh.
  List<TitikPeta> belumTerunduh(List<TitikPeta> daftar) =>
      [for (final t in daftar) if (!t.lokal && tautanFotoTitik(t) != null && !_ada.contains(_aman(t.id))) t];

  void batalkan() => _batal = true;

  /// Mengunduh berurutan. Berhenti bila batas ukuran tercapai atau dibatalkan. Foto yang gagal dihitung, tidak menghentikan proses.
  Future<void> unduh(List<TitikPeta> daftar) async {
    if (mengunduh) return;
    final antre = belumTerunduh(daftar);
    if (antre.isEmpty) {
      pesan = 'Semua foto di pilihan ini sudah ada di HP.';
      notifyListeners();
      return;
    }
    mengunduh = true;
    _batal = false;
    selesai = 0;
    gagal = 0;
    total = antre.length;
    pesan = '';
    notifyListeners();
    final batas = batasMb * 1024 * 1024;
    try {
      for (final t in antre) {
        if (_batal) {
          pesan = 'Dihentikan. $selesai foto terunduh.';
          break;
        }
        if (ukuranByte >= batas) {
          pesan = 'Batas penyimpanan $batasMb MB tercapai. Naikkan batas atau hapus cache.';
          break;
        }
        final u = tautanFotoTitik(t);
        if (u == null) continue;
        try {
          final r = await http.get(Uri.parse(u)).timeout(const Duration(seconds: 40));
          final tipe = r.headers['content-type'] ?? '';
          if (r.statusCode == 200 && r.bodyBytes.length > 500 && tipe.startsWith('image/')) {
            await File('${_dir.path}/${_aman(t.id)}.jpg').writeAsBytes(r.bodyBytes);
            _ada.add(_aman(t.id));
            ukuranByte += r.bodyBytes.length;
            selesai++;
          } else {
            gagal++;
          }
        } on TimeoutException {
          gagal++;
        } on SocketException {
          pesan = 'Sinyal terputus. $selesai foto terunduh. Coba lagi saat ada sinyal.';
          gagal++;
          break;
        } catch (_) {
          gagal++;
        }
        notifyListeners();
      }
      if (pesan.isEmpty) {
        pesan = gagal == 0 ? 'Selesai: $selesai foto terunduh.' : 'Selesai: $selesai foto terunduh, $gagal gagal (coba lagi nanti).';
      }
    } finally {
      mengunduh = false;
      notifyListeners();
    }
  }

  Future<void> hapusSemua() async {
    if (mengunduh) return;
    await for (final e in _dir.list()) {
      if (e is File) await e.delete();
    }
    await _hitung();
    pesan = 'Foto offline dihapus.';
    notifyListeners();
  }

  void setBatasMb(int mb) {
    gudang.tulis('cache_batas_mb', '$mb');
    notifyListeners();
  }
}
