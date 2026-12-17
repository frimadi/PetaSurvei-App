// [FITUR: Filter foto di peta]  Lembar filter seperti di website: Tahun > Bulan > Tanggal, Kecamatan > Desa, Kondisi, Petugas.
import 'package:flutter/material.dart';
import 'data_peta.dart';
import 'filter_titik.dart';

Future<void> lembarFilter(
  BuildContext context, {
  required List<TitikPeta> semua,
  required Map<String, TempatTitik> tempat,
  required FilterTitik awal,
  required DateTime sekarang,
  required Color Function(String) warnaKondisi,
  required void Function(FilterTitik) berubah,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => _LembarFilter(semua: semua, tempat: tempat, awal: awal, sekarang: sekarang, warnaKondisi: warnaKondisi, berubah: berubah),
  );
}

class _LembarFilter extends StatefulWidget {
  final List<TitikPeta> semua;
  final Map<String, TempatTitik> tempat;
  final FilterTitik awal;
  final DateTime sekarang;
  final Color Function(String) warnaKondisi;
  final void Function(FilterTitik) berubah;
  const _LembarFilter({
    required this.semua,
    required this.tempat,
    required this.awal,
    required this.sekarang,
    required this.warnaKondisi,
    required this.berubah,
  });

  @override
  State<_LembarFilter> createState() => _LembarFilterState();
}

class _LembarFilterState extends State<_LembarFilter> {
  late FilterTitik _f = widget.awal;

  void _set(FilterTitik f) {
    setState(() => _f = f);
    widget.berubah(f);
  }

  static String _namaBulan(String k) {
    final b = int.tryParse(k);
    return (b != null && b >= 1 && b <= 12) ? namaBulanPanjang[b - 1] : k;
  }

  Widget _drop(String label, String nilai, Map<String, int> opsi, void Function(String) ubah,
      {String Function(String)? teks, bool aktif = true}) {
    final nama = teks ?? (String k) => k;
    final item = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: '', child: Text('Semua')),
      for (final e in opsi.entries) DropdownMenuItem(value: e.key, child: Text('${nama(e.key)} (${e.value})', overflow: TextOverflow.ellipsis)),
      // Pilihan yang sedang aktif tetapi belum ada fotonya (mis. bulan ini masih kosong) tetap ditampilkan.
      if (nilai.isNotEmpty && !opsi.containsKey(nilai)) DropdownMenuItem(value: nilai, child: Text('${nama(nilai)} (0)')),
    ];
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          isDense: true,
          value: nilai,
          items: item,
          onChanged: aktif ? (v) => ubah(v ?? '') : null,
        ),
      ),
    );
  }

  Widget _bagian(String judul) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(judul, style: const TextStyle(fontWeight: FontWeight.w600)),
      );

  Widget _chips(Map<String, int> opsi, Set<String> terpilih, void Function(Set<String>) ubah, {Color? Function(String)? warna}) {
    // Pilihan yang aktif tetapi tidak ada di data tetap tampil agar bisa dilepas.
    final kunci = <String>[...opsi.keys, for (final k in terpilih) if (!opsi.containsKey(k)) k];
    return Wrap(spacing: 8, runSpacing: 4, children: [
      for (final k in kunci)
        FilterChip(
          avatar: warna == null ? null : CircleAvatar(radius: 6, backgroundColor: warna(k)),
          label: Text('${k.isEmpty ? '(kosong)' : k} (${opsi[k] ?? 0})'),
          selected: terpilih.contains(k),
          onSelected: (v) {
            final s = {...terpilih};
            if (v) {
              s.add(k);
            } else {
              s.remove(k);
            }
            ubah(s);
          },
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final o = bangunOpsi(widget.semua, _f, widget.tempat);
    final n = terapkanFilter(widget.semua, _f, widget.tempat).length;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Text('Filter foto', style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              Text('$n dari ${widget.semua.length} titik', style: const TextStyle(color: Colors.black54)),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              ChoiceChip(
                label: const Text('Bulan ini'),
                selected: _f.adalahBulanIni(widget.sekarang),
                onSelected: (_) => _set(FilterTitik.bulanIni(widget.sekarang)),
              ),
              ChoiceChip(
                label: const Text('Semua'),
                selected: _f.kosong,
                onSelected: (_) => _set(const FilterTitik()),
              ),
            ]),
            _bagian('Waktu foto'),
            Row(children: [
              Expanded(child: _drop('Tahun', _f.tahun, o.tahun, (v) => _set(_f.denganTahun(v)))),
              const SizedBox(width: 8),
              Expanded(
                child: _drop('Bulan', _f.bulan, o.bulan, (v) => _set(_f.denganBulan(v)),
                    teks: (k) {
                      final b = int.tryParse(k);
                      return (b != null && b >= 1 && b <= 12) ? namaBulanPendek[b - 1] : k;
                    },
                    aktif: _f.tahun.isNotEmpty),
              ),
              const SizedBox(width: 8),
              Expanded(child: _drop('Tanggal', _f.tanggal, o.tanggal, (v) => _set(_f.denganTanggal(v)), aktif: _f.bulan.isNotEmpty)),
            ]),
            if (_f.tahun.isNotEmpty && _f.bulan.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_namaBulan(_f.bulan) + ' ${_f.tahun}', style: const TextStyle(color: Colors.black45, fontSize: 12)),
              ),
            _bagian('Wilayah'),
            Row(children: [
              Expanded(child: _drop('Kecamatan', _f.kec, o.kec, (v) => _set(_f.denganKec(v)))),
              const SizedBox(width: 8),
              Expanded(child: _drop('Desa', _f.desa, o.desa, (v) => _set(_f.denganDesa(v)), aktif: _f.kec.isNotEmpty)),
            ]),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Desa adalah perkiraan (titik desa terdekat dalam kecamatan).', style: TextStyle(color: Colors.black45, fontSize: 12)),
            ),
            if (o.kondisi.isNotEmpty) ...[
              _bagian('Kondisi'),
              _chips(o.kondisi, _f.kondisi, (s) => _set(_f.denganKondisi(s)), warna: widget.warnaKondisi),
            ],
            if (o.petugas.isNotEmpty) ...[
              _bagian('Petugas'),
              _chips(o.petugas, _f.petugas, (s) => _set(_f.denganPetugas(s))),
            ],
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Selesai')),
            ),
          ]),
        ),
      ),
    );
  }
}
