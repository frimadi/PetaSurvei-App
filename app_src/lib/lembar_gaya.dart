// [FITUR: Gaya peta (warna garis dan nama jalan)]  Pemilih warna bebas dan lembar pengaturan tampilan garis.
import 'package:flutter/material.dart';
import 'gaya_peta.dart';
import 'gudang.dart';

const _warnaCepat = <int>[
  0xFF1F5FBF, 0xFFD9822B, 0xFFC8372D, 0xFF2E9E5B, 0xFF8E24AA, 0xFF00ACC1,
  0xFFF9A825, 0xFFFFFFFF, 0xFF212121, 0xFFE5197A, 0xFF6D4C41, 0xFF3949AB,
];

/// Dialog pemilih warna bebas: slider merah/hijau/biru, kolom kode hex, dan warna cepat. Mengembalikan ARGB atau null.
Future<int?> pilihWarna(BuildContext context, int awal, {String judul = 'Pilih warna'}) {
  return showDialog<int>(context: context, builder: (c) => _DialogWarna(awal: awal, judul: judul));
}

class _DialogWarna extends StatefulWidget {
  final int awal;
  final String judul;
  const _DialogWarna({required this.awal, required this.judul});

  @override
  State<_DialogWarna> createState() => _DialogWarnaState();
}

class _DialogWarnaState extends State<_DialogWarna> {
  late int _r = (widget.awal >> 16) & 0xFF;
  late int _g = (widget.awal >> 8) & 0xFF;
  late int _b = widget.awal & 0xFF;
  late final TextEditingController _hex = TextEditingController(text: hexDariArgb(widget.awal));

  int get _argb => 0xFF000000 | (_r << 16) | (_g << 8) | _b;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _setArgb(int v) {
    setState(() {
      _r = (v >> 16) & 0xFF;
      _g = (v >> 8) & 0xFF;
      _b = v & 0xFF;
      _hex.text = hexDariArgb(v);
    });
  }

  void _dariSlider() {
    _hex.text = hexDariArgb(_argb);
  }

  Widget _slider(String nama, int nilai, Color warna, void Function(int) ubah) {
    return Row(children: [
      SizedBox(width: 18, child: Text(nama)),
      Expanded(
        child: Slider(
          value: nilai.toDouble(),
          min: 0,
          max: 255,
          activeColor: warna,
          onChanged: (v) {
            setState(() => ubah(v.round()));
            _dariSlider();
          },
        ),
      ),
      SizedBox(width: 30, child: Text('$nilai', textAlign: TextAlign.end)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.judul),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: Color(_argb),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.black26),
            ),
          ),
          const SizedBox(height: 8),
          _slider('M', _r, Colors.red, (v) => _r = v),
          _slider('H', _g, Colors.green, (v) => _g = v),
          _slider('B', _b, Colors.blue, (v) => _b = v),
          TextField(
            controller: _hex,
            maxLength: 7,
            decoration: const InputDecoration(labelText: 'Kode warna (hex)', prefixText: '#', counterText: '', border: OutlineInputBorder()),
            onChanged: (t) {
              final v = argbDariHex(t);
              if (v != null) {
                setState(() {
                  _r = (v >> 16) & 0xFF;
                  _g = (v >> 8) & 0xFF;
                  _b = v & 0xFF;
                });
              }
            },
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final w in _warnaCepat)
              GestureDetector(
                onTap: () => _setArgb(w),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(color: Color(w), shape: BoxShape.circle, border: Border.all(color: Colors.black38)),
                ),
              ),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(context, _argb), child: const Text('Pakai')),
      ],
    );
  }
}

/// Lembar pengaturan tampilan garis jalan: warna, tebal, dan nama jalan. Perubahan langsung disimpan dan diterapkan lewat [berubah].
Future<void> lembarGaya(
  BuildContext context, {
  required Gudang gudang,
  required GayaPeta gaya,
  required VoidCallback berubah,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, setSheet) {
        void simpan() {
          gudang.tulis('gaya_warna_kab', '${gaya.warnaKab}');
          gudang.tulis('gaya_warna_desa', '${gaya.warnaDesa}');
          gudang.tulis('gaya_lebar_kab', '${gaya.lebarKab}');
          gudang.tulis('gaya_lebar_desa', '${gaya.lebarDesa}');
          gudang.tulis('gaya_nama', gaya.namaJalan ? '1' : '0');
          berubah();
          setSheet(() {});
        }

        Widget baris(String judul, int warna, double lebar, void Function(int) ubahWarna, void Function(double) ubahLebar) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(children: [
              InkWell(
                onTap: () async {
                  final w = await pilihWarna(c, warna, judul: judul);
                  if (w != null) {
                    ubahWarna(w);
                    simpan();
                  }
                },
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: Color(warna), shape: BoxShape.circle, border: Border.all(color: Colors.black38, width: 1.5)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$judul · tebal ${lebar.toStringAsFixed(1)}'),
                  Slider(
                    value: lebar,
                    min: 0.5,
                    max: 6,
                    divisions: 11,
                    onChanged: (v) {
                      ubahLebar(v);
                      simpan();
                    },
                  ),
                ]),
              ),
            ]),
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text('Tampilan jalan', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              SwitchListTile(
                title: const Text('Tampilkan nama jalan'),
                subtitle: const Text('Muncul saat peta diperbesar, hanya untuk ruas yang cukup panjang di layar'),
                value: gaya.namaJalan,
                onChanged: (v) {
                  gaya.namaJalan = v;
                  simpan();
                },
              ),
              baris('Jalan Kabupaten', gaya.warnaKab, gaya.lebarKab, (w) => gaya.warnaKab = w, (l) => gaya.lebarKab = l),
              baris('Jalan Desa', gaya.warnaDesa, gaya.lebarDesa, (w) => gaya.warnaDesa = w, (l) => gaya.lebarDesa = l),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () {
                      final d = GayaPeta();
                      gaya.warnaKab = d.warnaKab;
                      gaya.warnaDesa = d.warnaDesa;
                      gaya.lebarKab = d.lebarKab;
                      gaya.lebarDesa = d.lebarDesa;
                      gaya.namaJalan = d.namaJalan;
                      simpan();
                    },
                    icon: const Icon(Icons.restore),
                    label: const Text('Kembalikan standar'),
                  ),
                ),
              ),
            ]),
          ),
        );
      },
    ),
  );
}
