// [FITUR: Penyimpanan lokal (keterangan dan lapisan impor)]
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'gudang.dart';
import 'impor.dart';
import 'keterangan.dart';

/// Titik keterangan buatan petugas, disimpan di keterangan.json (aman dari penghapusan antrean foto).
class StoreKeterangan extends ChangeNotifier {
  List<Keterangan> daftar = [];
  File? _berkas;

  Future<void> muat() async {
    final d = await getApplicationDocumentsDirectory();
    _berkas = File('${d.path}/keterangan.json');
    if (!await _berkas!.exists()) return;
    try {
      final j = jsonDecode(await _berkas!.readAsString());
      final out = <Keterangan>[];
      if (j is List) {
        for (final e in j) {
          if (e is Map) {
            final k = Keterangan.dari(e);
            if (k != null) out.add(k);
          }
        }
      }
      daftar = out;
    } catch (_) {
      daftar = [];
    }
  }

  Future<void> _simpan() async {
    final f = _berkas;
    if (f != null) await f.writeAsString(jsonEncode([for (final k in daftar) k.toJson()]));
    notifyListeners();
  }

  Future<Keterangan> tambah({required String nama, required String jenis, required String catatan, required double lat, required double lon}) async {
    final w = waktuSekarangIso();
    final k = Keterangan(id: 'K-${buatId(w)}', nama: nama, jenis: jenis, catatan: catatan, lat: lat, lon: lon, waktu: w);
    daftar.insert(0, k);
    await _simpan();
    return k;
  }

  Future<void> perbarui() => _simpan();

  Future<void> hapus(Keterangan k) async {
    daftar.remove(k);
    await _simpan();
  }
}

/// Satu lapisan hasil impor beserta pengaturan tampilannya.
class LapisanTersimpan {
  final String id;
  String nama;
  final String format;
  bool aktif;
  int warna;
  List<FiturImpor> fitur;
  bool termuat;
  int titik;
  int garis;
  int poligon;
  double tebal; // tebal garis/tepi poligon, atau ukuran titik (1 sampai 10)
  bool labelAktif; // tampilkan label di peta
  String kolomLabel; // sumber label: '' = nama otomatis, '#panjang', '#nomor', atau nama kolom
  Set<String>? atributTampil; // kolom di lembar rincian; null = semua
  bool sembunyiKosong; // sembunyikan kolom yang nilainya kosong

  LapisanTersimpan({
    required this.id,
    required this.nama,
    required this.format,
    this.aktif = true,
    required this.warna,
    this.fitur = const [],
    this.termuat = false,
    this.titik = 0,
    this.garis = 0,
    this.poligon = 0,
    this.tebal = 3.0,
    this.labelAktif = false,
    this.kolomLabel = '',
    this.atributTampil,
    this.sembunyiKosong = true,
  });

  Map<String, dynamic> metaJson() => {
        'id': id,
        'nama': nama,
        'format': format,
        'aktif': aktif,
        'warna': warna,
        'titik': titik,
        'garis': garis,
        'poligon': poligon,
        'tebal': tebal,
        'label': labelAktif,
        'kolomLabel': kolomLabel,
        if (atributTampil != null) 'atr': atributTampil!.toList(),
        'sembunyiKosong': sembunyiKosong,
      };
}

const _paletLapisan = <int>[0xFF8E24AA, 0xFF00897B, 0xFFE53935, 0xFF6D4C41, 0xFF3949AB, 0xFFF4511E];

/// Lapisan impor (GeoJSON/GPX/KML): metadata di impor_meta.json, isi tiap lapisan di impor/ID.json.
class StoreImpor extends ChangeNotifier {
  List<LapisanTersimpan> daftar = [];
  late Directory _akar;
  late Directory _dirData;
  bool sibuk = false;

  File get _meta => File('${_akar.path}/impor_meta.json');

  Future<void> muat() async {
    _akar = await getApplicationDocumentsDirectory();
    _dirData = Directory('${_akar.path}/impor');
    if (!await _dirData.exists()) await _dirData.create(recursive: true);
    if (!await _meta.exists()) return;
    try {
      final j = jsonDecode(await _meta.readAsString());
      if (j is List) {
        for (final e in j) {
          if (e is! Map) continue;
          daftar.add(LapisanTersimpan(
            id: (e['id'] ?? '').toString(),
            nama: (e['nama'] ?? '').toString(),
            format: (e['format'] ?? '').toString(),
            aktif: (e['aktif'] as bool?) ?? true,
            warna: (e['warna'] as num?)?.toInt() ?? _paletLapisan.first,
            titik: (e['titik'] as num?)?.toInt() ?? 0,
            garis: (e['garis'] as num?)?.toInt() ?? 0,
            poligon: (e['poligon'] as num?)?.toInt() ?? 0,
            tebal: ((e['tebal'] as num?)?.toDouble() ?? 3.0).clamp(1.0, 10.0).toDouble(),
            labelAktif: (e['label'] as bool?) ?? false,
            kolomLabel: (e['kolomLabel'] ?? '').toString(),
            atributTampil: e['atr'] is List ? {for (final x in (e['atr'] as List)) x.toString()} : null,
            sembunyiKosong: (e['sembunyiKosong'] as bool?) ?? true,
          ));
        }
      }
    } catch (_) {
      daftar = [];
    }
    for (final l in daftar) {
      unawaited(_muatIsi(l));
    }
  }

  Future<void> _muatIsi(LapisanTersimpan l) async {
    try {
      final f = File('${_dirData.path}/${l.id}.json');
      if (await f.exists()) {
        final h = await compute(hasilDariJson, await f.readAsString());
        l.fitur = h.fitur;
      }
    } catch (_) {
      l.fitur = [];
    }
    l.termuat = true;
    notifyListeners();
  }

  Future<void> _simpanMeta() async {
    await _meta.writeAsString(jsonEncode([for (final l in daftar) l.metaJson()]));
    notifyListeners();
  }

  /// Mengurai isi berkas di isolate terpisah lalu menyimpannya. Melempar [GalatImpor] bila gagal.
  Future<LapisanTersimpan> tambahDariBerkas(String namaBerkas, String isi) async {
    if (isi.length > batasImporByte) {
      throw GalatImpor('Berkas lebih dari 5 MB. Sederhanakan atau potong datanya di QGIS dulu.');
    }
    sibuk = true;
    notifyListeners();
    try {
      final teks = await compute(uraiBerkasKeJson, [namaBerkas, isi]);
      final h = hasilDariJson(teks);
      final id = 'L-${buatId(waktuSekarangIso())}';
      await File('${_dirData.path}/$id.json').writeAsString(teks);
      final l = LapisanTersimpan(
        id: id,
        nama: h.nama.isEmpty ? namaBerkas : h.nama,
        format: h.format,
        warna: _paletLapisan[daftar.length % _paletLapisan.length],
        fitur: h.fitur,
        termuat: true,
        titik: h.jumlahTitik,
        garis: h.jumlahGaris,
        poligon: h.jumlahPoligon,
      );
      daftar.add(l);
      await _simpanMeta();
      return l;
    } finally {
      sibuk = false;
      notifyListeners();
    }
  }

  Future<void> perbarui() => _simpanMeta();

  /// Memberi tahu pendengar (peta) tanpa menulis ke berkas, untuk perubahan beruntun seperti geser slider.
  void segarkan() => notifyListeners();

  Future<void> hapus(LapisanTersimpan l) async {
    daftar.remove(l);
    final f = File('${_dirData.path}/${l.id}.json');
    if (await f.exists()) await f.delete();
    await _simpanMeta();
  }
}
