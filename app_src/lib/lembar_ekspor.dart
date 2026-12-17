// [FITUR: Ekspor data (layar)]  Memilih data dan format, menulis berkas sementara, lalu dibagikan lewat share sheet.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'data_peta.dart';
import 'ekspor.dart';
import 'gudang.dart';
import 'keterangan.dart';
import 'trase.dart';

String _stempel() {
  final w = waktuSekarangIso();
  return '${w.substring(0, 4)}${w.substring(5, 7)}${w.substring(8, 10)}_${w.substring(11, 13)}${w.substring(14, 16)}';
}

Future<File> _tulis(String nama, String isi) async {
  final d = await getTemporaryDirectory();
  final f = File('${d.path}/$nama');
  await f.writeAsString(isi);
  return f;
}

Future<void> _bagikan(List<File> berkas, String teks) async {
  await Share.shareXFiles([for (final f in berkas) XFile(f.path)], text: teks);
}

/// Lembar ekspor. Hanya data yang tersedia yang bisa dipilih.
Future<void> lembarEkspor(
  BuildContext context, {
  required List<TitikPeta> titik,
  List<TitikPeta>? titikSemua, // semua titik, bila [titik] sudah disaring oleh filter
  String? ketFilter, // ringkasan filter yang aktif
  required List<Keterangan> keterangan,
  required List<Trase> trase,
  String judul = 'Ekspor data',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => _LembarEkspor(judul: judul, titik: titik, titikSemua: titikSemua, ketFilter: ketFilter, keterangan: keterangan, trase: trase),
  );
}

class _LembarEkspor extends StatefulWidget {
  final String judul;
  final List<TitikPeta> titik;
  final List<TitikPeta>? titikSemua;
  final String? ketFilter;
  final List<Keterangan> keterangan;
  final List<Trase> trase;
  const _LembarEkspor({required this.judul, required this.titik, this.titikSemua, this.ketFilter, required this.keterangan, required this.trase});

  @override
  State<_LembarEkspor> createState() => _LembarEksporState();
}

class _LembarEksporState extends State<_LembarEkspor> {
  late bool _pTitik = widget.titik.isNotEmpty;
  late bool _pKet = widget.keterangan.isNotEmpty;
  late bool _pTrase = widget.trase.isNotEmpty;
  bool _semuaTitik = false; // true = abaikan filter peta
  List<TitikPeta> get _titikPakai => (_semuaTitik && widget.titikSemua != null) ? widget.titikSemua! : widget.titik;
  bool get _filterMenyaring => widget.titikSemua != null && widget.titikSemua!.length != widget.titik.length;
  String _format = 'GPX';
  bool _utm = false;
  bool _sibuk = false;
  String? _hasil;

  PaketEkspor _paket() => PaketEkspor(
        titik: _pTitik ? _titikPakai : const [],
        keterangan: _pKet ? widget.keterangan : const [],
        trase: _pTrase ? widget.trase : const [],
      );

  Future<void> _ekspor() async {
    final p = _paket();
    if (p.kosong) {
      setState(() => _hasil = 'Pilih minimal satu jenis data.');
      return;
    }
    setState(() {
      _sibuk = true;
      _hasil = null;
    });
    try {
      final s = _stempel();
      final berkas = <File>[];
      switch (_format) {
        case 'GPX':
          berkas.add(await _tulis('survei_jalan_$s.gpx', eksporGpx(p)));
          break;
        case 'KML':
          berkas.add(await _tulis('survei_jalan_$s.kml', eksporKml(p)));
          break;
        case 'GeoJSON':
          berkas.add(await _tulis('survei_jalan_$s.geojson', eksporGeoJson(p)));
          break;
        default:
          if (p.titik.isNotEmpty || p.keterangan.isNotEmpty) {
            berkas.add(await _tulis('survei_jalan_titik_$s.csv', eksporCsvTitik(p, utm: _utm)));
          }
          if (p.trase.isNotEmpty) {
            berkas.add(await _tulis('survei_jalan_trase_$s.csv', eksporCsvTrase(p.trase, utm: _utm)));
          }
      }
      await _bagikan(berkas, 'Data Survei Jalan ($_format)');
    } catch (e) {
      if (mounted) setState(() => _hasil = 'Gagal membuat berkas ekspor.');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  Future<void> _cadangan() async {
    setState(() {
      _sibuk = true;
      _hasil = null;
    });
    try {
      final s = _stempel();
      final p = PaketEkspor(titik: widget.titikSemua ?? widget.titik, keterangan: widget.keterangan, trase: widget.trase);
      final berkas = <File>[
        await _tulis('cadangan_survei_jalan_$s.json', cadanganJson(widget.keterangan, widget.trase)),
        await _tulis('survei_jalan_$s.geojson', eksporGeoJson(p)),
        await _tulis('survei_jalan_titik_$s.csv', eksporCsvTitik(p, utm: true)),
      ];
      await _bagikan(berkas, 'Cadangan data Survei Jalan');
    } catch (e) {
      if (mounted) setState(() => _hasil = 'Gagal membuat cadangan.');
    } finally {
      if (mounted) setState(() => _sibuk = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bawah = MediaQuery.of(context).viewPadding.bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bawah),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.judul, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(height: 4),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Titik survei foto (${_titikPakai.length}${_filterMenyaring && !_semuaTitik ? ', sesuai filter' : ''})'),
          value: _pTitik,
          onChanged: _titikPakai.isEmpty ? null : (v) => setState(() => _pTitik = v ?? false),
        ),
        if (_filterMenyaring)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Semua titik (${widget.titikSemua!.length})'),
            subtitle: Text('Mati: hanya yang tampil di peta (${widget.ketFilter ?? 'filter aktif'})'),
            value: _semuaTitik,
            onChanged: (v) => setState(() {
              _semuaTitik = v;
              _pTitik = _titikPakai.isNotEmpty;
            }),
          ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Titik keterangan (${widget.keterangan.length})'),
          value: _pKet,
          onChanged: widget.keterangan.isEmpty ? null : (v) => setState(() => _pKet = v ?? false),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Trase rekaman (${widget.trase.length})'),
          value: _pTrase,
          onChanged: widget.trase.isEmpty ? null : (v) => setState(() => _pTrase = v ?? false),
        ),
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: [
          for (final f in const ['GPX', 'KML', 'GeoJSON', 'CSV'])
            ChoiceChip(label: Text(f), selected: _format == f, onSelected: (_) => setState(() => _format = f)),
        ]),
        if (_format == 'CSV')
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tambah kolom UTM'),
            subtitle: const Text('Zona, timur, dan utara (WGS84)'),
            value: _utm,
            onChanged: (v) => setState(() => _utm = v),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: _sibuk ? null : _ekspor,
              icon: const Icon(Icons.ios_share),
              label: Text(_sibuk ? 'Menyiapkan…' : 'Bagikan $_format'),
            ),
          ),
        ]),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: _sibuk ? null : _cadangan,
          icon: const Icon(Icons.backup_outlined),
          label: const Text('Ekspor semua (cadangan)'),
        ),
        if (_hasil != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(_hasil!)),
      ]),
    );
  }
}
