import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'daftar_ruas.dart';
import 'gudang.dart';
import 'halaman_siapkan.dart';
import 'layanan.dart';
import 'titik_server.dart';
import 'halaman_tentang.dart';
import 'info_app.dart';
import 'tautan.dart';

class HalamanPengaturan extends StatefulWidget {
  final Gudang gudang;
  final DaftarRuas daftarRuas;
  final TitikServer titikServer;
  final Layanan layanan;
  const HalamanPengaturan(
      {super.key, required this.gudang, required this.daftarRuas, required this.titikServer, required this.layanan});

  @override
  State<HalamanPengaturan> createState() => _HalamanPengaturanState();
}

class _HalamanPengaturanState extends State<HalamanPengaturan> {
  Gudang get g => widget.gudang;
  late final _url = TextEditingController(text: g.baca('url'));
  late final _kode = TextEditingController(text: g.baca('kode'));
  late final _web = TextEditingController(text: g.baca('website', alamatWebsiteBawaan));
  late bool _tulisan = g.baca('tulisan', '0') == '1';
  late bool _galeri = g.baca('galeri', '1') == '1';
  late String _ukuran = g.baca('ukuran', 'Sedang');
  late String _hari = g.baca('hari', '7');
  late String _trkInterval = g.baca('trk_interval', '5');
  late String _trkAkurasi = g.baca('trk_akurasi', '30');
  String? _hasil;
  bool _menguji = false;
  String? _hasilRuas;

  @override
  void dispose() {
    _url.dispose();
    _kode.dispose();
    _web.dispose();
    super.dispose();
  }

  Future<void> _uji() async {
    final u = _url.text.trim();
    if (u.isEmpty) {
      setState(() => _hasil = 'Isi alamat skrip dulu.');
      return;
    }
    setState(() {
      _menguji = true;
      _hasil = 'Menguji…';
    });
    try {
      final r = await http.get(Uri.parse(u)).timeout(const Duration(seconds: 20));
      final j = jsonDecode(r.body);
      setState(() => _hasil = (j is Map && j['ok'] == true)
          ? 'Terhubung: skrip aktif.'
          : 'Skrip menjawab, tetapi bukan jawaban yang diharapkan.');
    } catch (e) {
      setState(() => _hasil = 'Gagal terhubung. Periksa alamat dan koneksi.');
    } finally {
      if (mounted) setState(() => _menguji = false);
    }
  }

  Future<void> _perbaruiRuas() async {
    setState(() => _hasilRuas = 'Memperbarui…');
    final p = await widget.daftarRuas.perbarui(paksa: true);
    if (mounted) setState(() => _hasilRuas = p);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Tentang aplikasi dan panduan'),
            subtitle: const Text('Fungsi, cara pakai, versi, developer'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HalamanTentang())),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
              labelText: 'Alamat skrip (berakhiran /exec)', border: OutlineInputBorder()),
          onChanged: (v) => g.tulis('url', v.trim()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _kode,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Kode akses petugas', border: OutlineInputBorder()),
          onChanged: (v) => g.tulis('kode', v.trim()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _web,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
              labelText: 'Alamat website peta',
              helperText: 'Dipakai untuk Peta online dan tautan bagikan',
              border: OutlineInputBorder()),
          onChanged: (v) => g.tulis('website', v.trim()),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonal(onPressed: _menguji ? null : _uji, child: const Text('Uji koneksi')),
        ),
        if (_hasil != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_hasil!)),
        const Divider(height: 32),
        const Text('Daftar ruas SK Jalan', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        AnimatedBuilder(
          animation: widget.daftarRuas,
          builder: (context, _) {
            final d = widget.daftarRuas;
            final info = d.kosong
                ? 'Belum diunduh.'
                : '${d.semua.length} ruas · diperbarui ${d.diperbarui.length >= 10 ? formatWaktu(d.diperbarui) : '-'}';
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(info, style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: d.sibuk ? null : _perbaruiRuas,
                child: Text(d.sibuk ? 'Memperbarui…' : 'Perbarui daftar ruas'),
              ),
            ]);
          },
        ),
        if (_hasilRuas != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_hasilRuas!)),
        const Divider(height: 32),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.cloud_download_outlined),
            title: const Text('Siapkan untuk lapangan'),
            subtitle: const Text('Unduh foto titik survei agar bisa dilihat tanpa sinyal'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => HalamanSiapkan(
                    titikServer: widget.titikServer, daftarRuas: widget.daftarRuas, cache: widget.layanan.cacheFoto),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Rekam trase (tracking)', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _trkInterval,
          decoration: const InputDecoration(labelText: 'Catat titik setiap bergerak', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: '2', child: Text('2 meter (rapat)')),
            DropdownMenuItem(value: '5', child: Text('5 meter')),
            DropdownMenuItem(value: '10', child: Text('10 meter')),
            DropdownMenuItem(value: '20', child: Text('20 meter (hemat baterai)')),
          ],
          onChanged: (v) {
            if (v == null) return;
            setState(() => _trkInterval = v);
            g.tulis('trk_interval', v);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _trkAkurasi,
          decoration: const InputDecoration(labelText: 'Abaikan titik bila akurasi lebih buruk dari', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: '15', child: Text('15 meter (ketat)')),
            DropdownMenuItem(value: '30', child: Text('30 meter')),
            DropdownMenuItem(value: '50', child: Text('50 meter (longgar)')),
          ],
          onChanged: (v) {
            if (v == null) return;
            setState(() => _trkAkurasi = v);
            g.tulis('trk_akurasi', v);
          },
        ),
        const Divider(height: 32),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Simpan juga ke galeri'),
          subtitle: const Text('Foto asli disalin ke album "Survei Jalan" di galeri HP sebagai cadangan. Bila Google Foto aktif, foto dapat ikut tercadang ke akun Google di HP ini.'),
          value: _galeri,
          onChanged: (v) {
            setState(() => _galeri = v);
            g.tulis('galeri', v ? '1' : '0');
          },
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Tulisan pada foto'),
          subtitle: const Text('Nama jalan, koordinat, arah, waktu, dan petugas ditempel pada foto saat dikirim ke Drive. Foto asli di HP dan galeri tetap tanpa tulisan.'),
          value: _tulisan,
          onChanged: (v) {
            setState(() => _tulisan = v);
            g.tulis('tulisan', v ? '1' : '0');
          },
        ),
        const SizedBox(height: 8),
        const Text('Ukuran huruf tulisan'),
        const SizedBox(height: 6),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'Kecil', label: Text('Kecil')),
            ButtonSegment(value: 'Sedang', label: Text('Sedang')),
            ButtonSegment(value: 'Besar', label: Text('Besar')),
          ],
          selected: {_ukuran},
          onSelectionChanged: (s) {
            setState(() => _ukuran = s.first);
            g.tulis('ukuran', s.first);
          },
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _hari,
          decoration: const InputDecoration(
              labelText: 'Ingatkan foto terkirim setelah (hari)', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: '3', child: Text('3 hari')),
            DropdownMenuItem(value: '7', child: Text('7 hari')),
            DropdownMenuItem(value: '14', child: Text('14 hari')),
            DropdownMenuItem(value: '30', child: Text('30 hari')),
          ],
          onChanged: (v) {
            if (v == null) return;
            setState(() => _hari = v);
            g.tulis('hari', v);
          },
        ),
        const SizedBox(height: 24),
        Text('$namaAplikasi v$versiAplikasi',
            style: const TextStyle(color: Colors.grey)),
      ]),
    );
  }
}
