// [FITUR: Impor berkas (layar)]  Kelola lapisan hasil impor: tambah dari berkas, nyalakan/matikan, warna, hapus.
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'atribut.dart';
import 'impor.dart';
import 'label_lapisan.dart';
import 'lembar_atribut.dart';
import 'lembar_gaya.dart';
import 'penyimpanan_lokal.dart';

class HalamanImpor extends StatefulWidget {
  final StoreImpor store;
  final void Function(LapisanTersimpan) onZoom;
  const HalamanImpor({super.key, required this.store, required this.onZoom});

  @override
  State<HalamanImpor> createState() => _HalamanImporState();
}

class _HalamanImporState extends State<HalamanImpor> {
  StoreImpor get s => widget.store;
  String? _pesan;

  Future<void> _impor() async {
    setState(() => _pesan = null);
    FilePickerResult? r;
    try {
      r = await FilePicker.platform.pickFiles(type: FileType.any, withData: false);
    } catch (e) {
      setState(() => _pesan = 'Tidak bisa membuka pemilih berkas.');
      return;
    }
    if (r == null || r.files.isEmpty) return;
    final pf = r.files.single;
    final path = pf.path;
    if (path == null) {
      setState(() => _pesan = 'Berkas tidak bisa dibaca.');
      return;
    }
    try {
      final f = File(path);
      final ukuran = await f.length();
      if (ukuran > batasImporByte) {
        setState(() => _pesan = 'Berkas ${(ukuran / 1048576).toStringAsFixed(1)} MB, melebihi batas 5 MB. Sederhanakan atau potong datanya di QGIS.');
        return;
      }
      final isi = utf8.decode(await f.readAsBytes(), allowMalformed: true);
      final l = await s.tambahDariBerkas(pf.name, isi);
      if (!mounted) return;
      setState(() => _pesan = 'Berhasil: ${l.nama} (${l.titik} titik, ${l.garis} garis, ${l.poligon} poligon).');
    } on GalatImpor catch (e) {
      if (mounted) setState(() => _pesan = e.pesan);
    } catch (e) {
      if (mounted) setState(() => _pesan = 'Gagal mengimpor berkas.');
    }
  }

  Future<void> _hapus(LapisanTersimpan l) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus lapisan?'),
        content: Text('"${l.nama}" dihapus dari HP. Berkas aslinya tidak terpengaruh.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ya == true) await s.hapus(l);
  }

  Widget _pilihLabel(LapisanTersimpan l) {
    final opsi = opsiLabel(l.fitur);
    final nilai = kunciLabelSah(l.kolomLabel, l.fitur);
    return Row(children: [
      const Text('Sumber label: '),
      Expanded(
        child: DropdownButton<String>(
          isExpanded: true,
          isDense: true,
          value: nilai,
          items: [
            for (final o in opsi) DropdownMenuItem(value: o.kunci, child: Text(o.teks, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) async {
            l.kolomLabel = v ?? '';
            await s.perbarui();
          },
        ),
      ),
    ]);
  }

  Future<void> _aturAtribut(LapisanTersimpan l) async {
    final profil = profilKolom([for (final f in l.fitur) f.atribut]);
    if (profil.isEmpty) {
      setState(() => _pesan = 'Lapisan "${l.nama}" tidak punya atribut.');
      return;
    }
    final terpilih = l.atributTampil ?? {for (final k in profil) k.nama};
    final h = await lembarAtribut(
      context,
      judul: 'Atribut di rincian: ${l.nama}',
      kolom: profil,
      terpilih: terpilih,
      sembunyiKosong: l.sembunyiKosong,
      ketSetelUlang: 'Tampilkan semua',
    );
    if (h == null) return;
    l.atributTampil = h.tampil;
    l.sembunyiKosong = h.sembunyiKosong;
    await s.perbarui();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lapisan impor')),
      body: AnimatedBuilder(
        animation: s,
        builder: (context, _) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text(
            'Impor berkas GeoJSON, GPX, atau KML (maks. 5 MB) sebagai lapisan di peta. '
            'Koordinat harus lintang/bujur (WGS84). Shapefile: ubah dulu ke GeoJSON lewat QGIS.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: s.sibuk ? null : _impor,
              icon: const Icon(Icons.upload_file),
              label: Text(s.sibuk ? 'Memproses…' : 'Impor berkas'),
            ),
          ),
          if (_pesan != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_pesan!)),
          const SizedBox(height: 8),
          if (s.daftar.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: Center(child: Text('Belum ada lapisan impor.', style: TextStyle(color: Colors.black54))),
            ),
          for (final l in s.daftar)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    InkWell(
                      onTap: () async {
                        final w = await pilihWarna(context, l.warna, judul: 'Warna lapisan');
                        if (w != null) {
                          l.warna = w;
                          await s.perbarui();
                        }
                      },
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(color: Color(l.warna), shape: BoxShape.circle, border: Border.all(color: Colors.black38)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(l.nama, style: const TextStyle(fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis)),
                    Switch(
                      value: l.aktif,
                      onChanged: (v) async {
                        l.aktif = v;
                        await s.perbarui();
                      },
                    ),
                  ]),
                  Text(
                    '${l.format.toUpperCase()} · ${l.titik} titik, ${l.garis} garis, ${l.poligon} poligon${l.termuat ? '' : ' · memuat…'}',
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  if (l.termuat) ...[
                    Row(children: [
                      const Icon(Icons.line_weight, size: 18, color: Colors.black54),
                      const SizedBox(width: 6),
                      const Text('Tebal'),
                      Expanded(
                        child: Slider(
                          value: l.tebal,
                          min: 1,
                          max: 10,
                          divisions: 18,
                          label: l.tebal.toStringAsFixed(1),
                          onChanged: (v) {
                            setState(() => l.tebal = v);
                            s.segarkan();
                          },
                          onChangeEnd: (_) => s.perbarui(),
                        ),
                      ),
                      SizedBox(width: 30, child: Text(l.tebal.toStringAsFixed(1), style: const TextStyle(fontSize: 12))),
                    ]),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Tampilkan label'),
                      value: l.labelAktif,
                      onChanged: (v) async {
                        l.labelAktif = v;
                        await s.perbarui();
                      },
                    ),
                    if (l.labelAktif) _pilihLabel(l),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _aturAtribut(l),
                        icon: const Icon(Icons.checklist),
                        label: const Text('Atribut di rincian…'),
                      ),
                    ),
                  ],
                  Row(children: [
                    TextButton.icon(
                      onPressed: l.termuat
                          ? () {
                              Navigator.pop(context);
                              widget.onZoom(l);
                            }
                          : null,
                      icon: const Icon(Icons.zoom_in_map),
                      label: const Text('Lihat di peta'),
                    ),
                    TextButton.icon(
                      onPressed: () => _hapus(l),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Hapus'),
                    ),
                  ]),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
