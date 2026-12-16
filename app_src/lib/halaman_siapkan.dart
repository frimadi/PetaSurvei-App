// [FITUR: Foto offline (layar)]  Siapkan untuk lapangan: pilih cakupan, unduh foto ke HP, atur batas, hapus cache.
import 'package:flutter/material.dart';
import 'cache_foto.dart';
import 'daftar_ruas.dart';
import 'data_peta.dart';
import 'titik_server.dart';

class HalamanSiapkan extends StatefulWidget {
  final TitikServer titikServer;
  final DaftarRuas daftarRuas;
  final CacheFoto cache;
  const HalamanSiapkan({super.key, required this.titikServer, required this.daftarRuas, required this.cache});

  @override
  State<HalamanSiapkan> createState() => _HalamanSiapkanState();
}

class _HalamanSiapkanState extends State<HalamanSiapkan> {
  String _cakupan = 'semua'; // semua | kec | ruas
  String? _pilihan;

  CacheFoto get c => widget.cache;

  String _kecDari(TitikPeta t) {
    final r = t.idRuas.isEmpty ? null : widget.daftarRuas.cariId(t.idRuas);
    final k = r?.kec ?? '';
    return k.isEmpty ? '(tanpa kecamatan)' : k;
  }

  /// Pilihan untuk cakupan aktif: nama -> jumlah titik berfoto.
  Map<String, int> _opsi(List<TitikPeta> d) {
    final m = <String, int>{};
    for (final t in d) {
      if (tautanFotoTitik(t) == null) continue;
      final kunci = _cakupan == 'kec' ? _kecDari(t) : (t.ruas.trim().isEmpty ? '(tanpa nama jalan)' : t.ruas.trim());
      m[kunci] = (m[kunci] ?? 0) + 1;
    }
    return m;
  }

  List<TitikPeta> _terpilih(List<TitikPeta> d) {
    final berfoto = [for (final t in d) if (tautanFotoTitik(t) != null) t];
    if (_cakupan == 'semua' || _pilihan == null) return _cakupan == 'semua' ? berfoto : const [];
    return [
      for (final t in berfoto)
        if ((_cakupan == 'kec' ? _kecDari(t) : (t.ruas.trim().isEmpty ? '(tanpa nama jalan)' : t.ruas.trim())) == _pilihan) t
    ];
  }

  Future<void> _hapus() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Hapus foto offline?'),
        content: const Text('Foto yang diunduh di HP dihapus. Foto di Drive dan foto hasil survei Anda tidak terpengaruh.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ya == true) await c.hapusSemua();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Siapkan untuk lapangan')),
      body: AnimatedBuilder(
        animation: Listenable.merge([c, widget.titikServer]),
        builder: (context, _) {
          final semua = widget.titikServer.daftar;
          final berfoto = semua.where((t) => tautanFotoTitik(t) != null).length;
          final opsi = _opsi(semua);
          final kunciUrut = opsi.keys.toList()..sort();
          if (_pilihan != null && !opsi.containsKey(_pilihan)) _pilihan = null;
          final terpilih = _terpilih(semua);
          final belum = c.belumTerunduh(terpilih);
          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text(
              'Unduh foto titik survei ke HP supaya bisa dilihat tanpa sinyal di lapangan. '
              'Lakukan saat ada sinyal. Foto hasil survei Anda sendiri sudah tersimpan di HP.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${semua.length} titik di data HP · $berfoto punya foto di server'),
                  const SizedBox(height: 4),
                  Text('Di HP: ${c.jumlah} foto (${teksUkuran(c.ukuranByte)}) dari batas ${c.batasMb} MB'),
                  if (semua.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('Data titik belum diunduh. Buka tab Peta lalu ketuk tombol segarkan saat ada sinyal.', style: TextStyle(color: Colors.deepOrange)),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Cakupan', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'semua', label: Text('Semua')),
                ButtonSegment(value: 'kec', label: Text('Kecamatan')),
                ButtonSegment(value: 'ruas', label: Text('Ruas')),
              ],
              selected: {_cakupan},
              onSelectionChanged: c.mengunduh
                  ? null
                  : (s) => setState(() {
                        _cakupan = s.first;
                        _pilihan = null;
                      }),
            ),
            if (_cakupan != 'semua') ...[
              const SizedBox(height: 8),
              DropdownButton<String>(
                isExpanded: true,
                hint: Text(_cakupan == 'kec' ? 'Pilih kecamatan' : 'Pilih ruas jalan'),
                value: _pilihan,
                items: [for (final k in kunciUrut) DropdownMenuItem(value: k, child: Text('$k (${opsi[k]})', overflow: TextOverflow.ellipsis))],
                onChanged: c.mengunduh ? null : (v) => setState(() => _pilihan = v),
              ),
            ],
            const SizedBox(height: 12),
            Text('${belum.length} foto belum terunduh · perkiraan ±${teksUkuran(perkiraanByte(belum.length))}'),
            const SizedBox(height: 8),
            if (c.mengunduh) ...[
              LinearProgressIndicator(value: c.total == 0 ? null : (c.selesai + c.gagal) / c.total),
              const SizedBox(height: 6),
              Text('${c.selesai + c.gagal} dari ${c.total}${c.gagal > 0 ? ' (${c.gagal} gagal)' : ''}'),
              const SizedBox(height: 6),
              OutlinedButton.icon(onPressed: c.batalkan, icon: const Icon(Icons.stop), label: const Text('Hentikan')),
            ] else
              FilledButton.icon(
                onPressed: belum.isEmpty ? null : () => c.unduh(terpilih),
                icon: const Icon(Icons.download),
                label: const Text('Unduh foto'),
              ),
            if (c.pesan.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(c.pesan)),
            const Divider(height: 32),
            const Text('Batas penyimpanan foto offline', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 100, label: Text('100 MB')),
                ButtonSegment(value: 300, label: Text('300 MB')),
                ButtonSegment(value: 500, label: Text('500 MB')),
                ButtonSegment(value: 1000, label: Text('1 GB')),
              ],
              selected: {c.batasMb},
              onSelectionChanged: (s) => c.setBatasMb(s.first),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: (c.mengunduh || c.jumlah == 0) ? null : _hapus,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus foto offline'),
            ),
          ]);
        },
      ),
    );
  }
}
