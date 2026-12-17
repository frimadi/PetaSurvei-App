// [FITUR: Atribut tampil]  Lembar untuk memilih kolom atribut yang ditampilkan di rincian.
import 'package:flutter/material.dart';
import 'atribut.dart';

class HasilAtribut {
  /// Kolom yang dipilih. null = setel ulang (bawaan untuk SK, semua kolom untuk lapisan impor).
  final Set<String>? tampil;
  final bool sembunyiKosong;
  const HasilAtribut(this.tampil, this.sembunyiKosong);
}

Future<HasilAtribut?> lembarAtribut(
  BuildContext context, {
  required String judul,
  required List<ProfilKolom> kolom,
  required Set<String> terpilih,
  required bool sembunyiKosong,
  String ketSetelUlang = 'Setel ulang',
  bool bisaSembunyiKosong = true,
}) {
  return showModalBottomSheet<HasilAtribut>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => _LembarAtribut(judul: judul, kolom: kolom, terpilih: terpilih, sembunyiKosong: sembunyiKosong, ketSetelUlang: ketSetelUlang, bisaSembunyiKosong: bisaSembunyiKosong),
  );
}

class _LembarAtribut extends StatefulWidget {
  final String judul;
  final List<ProfilKolom> kolom;
  final Set<String> terpilih;
  final bool sembunyiKosong;
  final String ketSetelUlang;
  final bool bisaSembunyiKosong;
  const _LembarAtribut({
    required this.judul,
    required this.kolom,
    required this.terpilih,
    required this.sembunyiKosong,
    required this.ketSetelUlang,
    required this.bisaSembunyiKosong,
  });

  @override
  State<_LembarAtribut> createState() => _LembarAtributState();
}

class _LembarAtributState extends State<_LembarAtribut> {
  late final Set<String> _p = {...widget.terpilih};
  late bool _kosong = widget.sembunyiKosong;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(widget.judul, style: Theme.of(context).textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(spacing: 8, children: [
                ActionChip(
                  label: const Text('Pilih semua'),
                  onPressed: () => setState(() => _p.addAll(widget.kolom.map((k) => k.nama))),
                ),
                ActionChip(label: const Text('Kosongkan'), onPressed: () => setState(_p.clear)),
                ActionChip(
                  label: Text(widget.ketSetelUlang),
                  onPressed: () => Navigator.pop(context, HasilAtribut(null, _kosong)),
                ),
              ]),
            ),
          ),
          if (widget.bisaSembunyiKosong)
            SwitchListTile(
              dense: true,
              title: const Text('Sembunyikan kolom yang kosong'),
              value: _kosong,
              onChanged: (v) => setState(() => _kosong = v),
            ),
          const Divider(height: 1),
          Expanded(
            child: ListView(children: [
              for (final k in widget.kolom)
                CheckboxListTile(
                  dense: true,
                  value: _p.contains(k.nama),
                  title: Text(k.nama),
                  subtitle: Text(
                    '${k.contoh.isEmpty ? '(kosong)' : k.contoh} · terisi ${k.terisi}/${k.total}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _p.add(k.nama);
                    } else {
                      _p.remove(k.nama);
                    }
                  }),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Batal'))),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, HasilAtribut({..._p}, _kosong)),
                  child: Text('Terapkan (${_p.length})'),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
