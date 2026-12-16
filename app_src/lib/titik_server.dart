import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'data_peta.dart';
import 'gudang.dart';

/// Mengubah foto di HP ini menjadi titik peta.
TitikPeta titikPetaDariLokal(Titik t) => TitikPeta(
      id: t.id,
      foto: t.foto,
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
      lokal: true,
      terkirim: t.status == 'terkirim',
    );

/// Daftar titik survei dari server (Drive lewat Apps Script) yang disimpan di HP (titik_server.json),
/// supaya peta dan pencarian bisa dipakai tanpa sinyal. Ikut menjadi cadangan riwayat bila aplikasi diinstal ulang.
class TitikServer extends ChangeNotifier {
  final Gudang gudang;
  TitikServer(this.gudang);

  List<TitikPeta> daftar = [];
  String diperbarui = ''; // waktu unduhan terakhir berhasil (ISO)
  bool sibuk = false;
  File? _berkas;

  Future<void> muat() async {
    final d = await getApplicationDocumentsDirectory();
    _berkas = File('${d.path}/titik_server.json');
    if (!await _berkas!.exists()) return;
    try {
      final j = jsonDecode(await _berkas!.readAsString()) as Map<String, dynamic>;
      diperbarui = (j['diperbarui'] as String?) ?? '';
      final out = <TitikPeta>[];
      for (final e in (j['t'] as List? ?? const [])) {
        if (e is Map) {
          final t = TitikPeta.dari(e);
          if (t != null) out.add(t);
        }
      }
      daftar = out;
    } catch (_) {
      // Berkas rusak: abaikan, akan diunduh ulang.
      daftar = [];
      diperbarui = '';
    }
  }

  /// Dipanggil saat tab Peta dibuka: unduh diam-diam bila belum pernah atau sudah lebih dari 6 jam.
  Future<void> perbaruiOtomatis() async {
    if (gudang.baca('url').trim().isEmpty || sibuk) return;
    final t = DateTime.tryParse(diperbarui);
    if (t != null && DateTime.now().difference(t).inHours < 6) return;
    await perbarui();
  }

  /// Mengembalikan pesan hasil untuk ditampilkan ke pengguna.
  Future<String> perbarui() async {
    if (sibuk) return 'Sedang memperbarui…';
    final url = gudang.baca('url').trim();
    if (url.isEmpty) return 'Isi alamat skrip di Pengaturan dulu.';
    sibuk = true;
    notifyListeners();
    try {
      final dasar = Uri.parse(url);
      final u = dasar.replace(queryParameters: {
        ...dasar.queryParameters,
        'aksi': 'daftar',
        'segarkan': '1',
      });
      final r = await http.get(u).timeout(const Duration(seconds: 120));
      final j = jsonDecode(r.body);
      if (j is! Map) return 'Jawaban skrip tidak dikenali.';
      if (j['ok'] != true) return (j['pesan'] ?? 'Ditolak oleh skrip').toString();
      if (j['sesi'] is! List) return 'Skrip belum diperbarui ke versi yang mendukung daftar titik.';
      final baru = uraiSesi(j['sesi'] as List);
      daftar = baru;
      diperbarui = DateTime.now().toIso8601String();
      final f = _berkas;
      if (f != null) {
        await f.writeAsString(jsonEncode({
          'diperbarui': diperbarui,
          't': [for (final t in baru) t.toJson()],
        }));
      }
      return 'Data titik diperbarui: ${baru.length} titik.';
    } on TimeoutException {
      return 'Waktu habis. Coba lagi saat sinyal lebih baik.';
    } on SocketException {
      return 'Tidak ada koneksi internet.';
    } on FormatException {
      return 'Jawaban skrip bukan JSON. Periksa alamat skrip.';
    } catch (e) {
      return 'Gagal memperbarui data titik.';
    } finally {
      sibuk = false;
      notifyListeners();
    }
  }
}
