// [FITUR: Overlay lebar jalan di kamera survei]  Menggantikan overlay jarak di chip kamera.
// Penggaris melintang dengan skala meter (dari garis "As Jalan" ke kiri dan kanan) pada
// satu baris layar. Skala dihitung dari tinggi kamera, sudut tunduk HP, dan FOV
// (lihat hitung_lebar.dart). Pitch dan roll dari SudutKamera (overlay_jarak.dart).
// Cara baca: arahkan HP ke jalan, bidik sampai penggaris menyentuh permukaan jalan,
// lalu jumlahkan angka di tepi kiri dan tepi kanan jalan.
// v0.12: bisa dipakai potret maupun lanskap, dan baris penggaris bisa digeser (pecahan [baris]).

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'hitung_lebar.dart';
import 'overlay_jarak.dart' show SudutKamera;

class PelukisLebar extends CustomPainter {
  final SudutKamera sudut;
  final double tinggi; // meter, tinggi kamera dari tanah
  final double fov; // derajat, sepanjang sisi panjang gambar
  final double baris; // letak penggaris: pecahan tinggi kotak di bawah titik tengah

  PelukisLebar({required this.sudut, required this.tinggi, required this.fov, required this.baris})
      : super(repaint: sudut);

  static const _jarakMaksAkurat = 25.0;

  static String _fmt(double d) => d.toStringAsFixed(1).replaceAll('.', ',');

  void _teks(Canvas c, String s, Offset p,
      {double ukuran = 12, Color warna = Colors.white, bool tengah = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: warna,
          fontSize: ukuran,
          fontWeight: FontWeight.w600,
          shadows: const [Shadow(blurRadius: 3, color: Colors.black), Shadow(blurRadius: 1, color: Colors.black)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, tengah ? p - Offset(tp.width / 2, tp.height / 2) : p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!sudut.siap) return;
    final c = size.center(Offset.zero);
    final geo = susunPenggaris(
      lebar: size.width,
      tinggiBox: size.height,
      tinggiKamera: tinggi,
      pitchBawahDeg: sudut.pitchBawah,
      fovDeg: fov,
      rollDeg: sudut.roll,
      barisPecahan: baris,
    );

    if (geo == null) {
      _teks(canvas, 'Tundukkan HP sampai penggaris menyentuh jalan',
          Offset(c.dx, size.height * 0.72), ukuran: 13, tengah: true);
      return;
    }
    final s = geo.skala;

    final garisAs = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1.5;
    final putih = Paint()
      ..color = Colors.white
      ..strokeWidth = 2;
    final tipis = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.3;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final g in geo.garis) {
      final p = g.jenis == 0 ? garisAs : (g.jenis == 1 ? putih : tipis);
      canvas.drawLine(Offset(g.x1, g.y1), Offset(g.x2, g.y2), p);
    }
    for (final l in geo.label) {
      _teks(canvas, l.teks, Offset(l.x, l.y), ukuran: 12, tengah: true);
    }
    // Tulisan "As Jalan" ikut miring bersama as.
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(sudut.roll * math.pi / 180);
    canvas.translate(-14, size.height / 2 - 40);
    canvas.rotate(-math.pi / 2);
    _teks(canvas, 'As Jalan', Offset.zero, ukuran: 11, warna: Colors.white70);
    canvas.restore();
    canvas.restore();

    // Crosshair kecil di tengah layar (tidak ikut roll).
    final garis = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.5;
    canvas.drawLine(c + const Offset(-14, 0), c + const Offset(-4, 0), garis);
    canvas.drawLine(c + const Offset(4, 0), c + const Offset(14, 0), garis);
    canvas.drawLine(c + const Offset(0, -14), c + const Offset(0, -4), garis);
    canvas.drawLine(c + const Offset(0, 4), c + const Offset(0, 14), garis);

    if (s.jarakTanah > _jarakMaksAkurat) {
      _teks(canvas, 'Terlalu jauh, kurang akurat. Tundukkan HP.',
          Offset(c.dx, size.height * 0.62), ukuran: 12, warna: Colors.amber, tengah: true);
    }
    _teks(canvas, 'perkiraan · penggaris di ≈ ${_fmt(s.jarakTanah)} m dari kamera',
        Offset(size.width / 2, size.height - 12),
        ukuran: 11, warna: Colors.white70, tengah: true);
  }

  @override
  bool shouldRepaint(PelukisLebar old) => old.tinggi != tinggi || old.fov != fov || old.baris != baris;
}

/// Panel geser untuk mengatur tinggi kamera (dan FOV) sambil melihat penggarisnya.
class PanelKalibrasiLebar extends StatefulWidget {
  final double tinggi, fov;
  final void Function(double tinggi, double fov) onUbah;
  const PanelKalibrasiLebar({super.key, required this.tinggi, required this.fov, required this.onUbah});

  @override
  State<PanelKalibrasiLebar> createState() => _PanelKalibrasiLebarState();
}

class _PanelKalibrasiLebarState extends State<PanelKalibrasiLebar> {
  static const _tMin = 0.5, _tMax = 2.5;
  late double _t = widget.tinggi;
  late double _f = widget.fov;

  void _setT(double v) {
    setState(() => _t = v.clamp(_tMin, _tMax).toDouble());
    widget.onUbah(_t, _f);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kalibrasi lebar jalan (perkiraan)', style: tema.titleMedium),
            const SizedBox(height: 8),
            Text('Tinggi kamera dari tanah: ${_t.toStringAsFixed(2).replaceAll('.', ',')} m'),
            Row(children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => _setT((_t - 0.05)),
              ),
              Expanded(
                child: Slider(
                  value: _t,
                  min: _tMin,
                  max: _tMax,
                  divisions: 40,
                  onChanged: _setT,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => _setT((_t + 0.05)),
              ),
            ]),
            Text('Sudut pandang (FOV, sisi panjang): ${_f.round()}°'),
            Slider(
              value: _f,
              min: 50,
              max: 85,
              divisions: 35,
              onChanged: (v) {
                setState(() => _f = v);
                widget.onUbah(_t, _f);
              },
            ),
            Row(children: [
              Expanded(
                child: Text(
                  'Bentangkan meteran di jalan, atur tinggi kamera sampai angka penggaris cocok. Atur tinggi dulu, FOV belakangan. Berlaku untuk potret dan lanskap. Geser jari naik-turun di pratinjau untuk memindah penggaris.',
                  style: tema.bodySmall,
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _t = 1.5;
                    _f = 65;
                  });
                  widget.onUbah(_t, _f);
                },
                child: const Text('Setel ulang'),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
