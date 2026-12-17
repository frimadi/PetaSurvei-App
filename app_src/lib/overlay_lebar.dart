// [FITUR: Overlay lebar jalan di kamera survei]  Menggantikan overlay jarak di chip kamera.
// Penggaris melintang dengan skala meter (dari garis "As Jalan" ke kiri dan kanan) pada
// satu baris layar. Skala dihitung dari tinggi kamera, sudut tunduk HP, dan FOV
// (lihat hitung_lebar.dart). Pitch dan roll dari SudutKamera (overlay_jarak.dart).
// Cara baca: arahkan HP ke jalan, bidik sampai penggaris menyentuh permukaan jalan,
// lalu jumlahkan angka di tepi kiri dan tepi kanan jalan.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'hitung_lebar.dart';
import 'overlay_jarak.dart' show SudutKamera;

class PelukisLebar extends CustomPainter {
  final SudutKamera sudut;
  final double tinggi; // meter, tinggi kamera dari tanah
  final double fov; // derajat, sepanjang tinggi layar saat potret

  PelukisLebar({required this.sudut, required this.tinggi, required this.fov})
      : super(repaint: sudut);

  /// Letak penggaris: pecahan tinggi layar di bawah titik tengah.
  static const _barisPecahan = 0.18;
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
    final panjang = size.longestSide;
    final yBaris = size.height * _barisPecahan;
    final s = hitungSkalaLebar(
      tinggi: tinggi,
      pitchBawahDeg: sudut.pitchBawah,
      fovDeg: fov,
      tinggiLayar: size.height,
      yBaris: yBaris,
    );
    final c = size.center(Offset.zero);

    if (s == null) {
      _teks(canvas, 'Tundukkan HP sampai penggaris menyentuh jalan',
          Offset(c.dx, size.height * 0.72), ukuran: 13, tengah: true);
      return;
    }

    final px = s.pxPerM;
    final putih = Paint()
      ..color = Colors.white
      ..strokeWidth = 2;
    final tipis = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.3;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(c.dx, c.dy);
    canvas.rotate(sudut.roll * math.pi / 180);

    // As jalan: garis putus-putus tegak di tengah.
    final garisAs = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1.5;
    for (double y = -panjang; y < panjang; y += 14) {
      canvas.drawLine(Offset(0, y), Offset(0, y + 7), garisAs);
    }
    canvas.save();
    canvas.translate(-14, size.height / 2 - 40);
    canvas.rotate(-math.pi / 2);
    _teks(canvas, 'As Jalan', Offset.zero, ukuran: 11, warna: Colors.white70);
    canvas.restore();

    // Penggaris.
    canvas.drawLine(Offset(-panjang, yBaris), Offset(panjang, yBaris), putih);
    final langkahKecil = px >= 60 ? 0.1 : (px >= 20 ? 0.5 : 1.0);
    final langkahLabel = px >= 30 ? 1 : (px >= 14 ? 2 : 5);
    final maksM = panjang / px;
    final n = (maksM / langkahKecil).ceil();
    for (var i = -n; i <= n; i++) {
      final m = i * langkahKecil;
      final x = m * px;
      final bulat = (m - m.round()).abs() < 1e-6;
      final setengah = (m * 2 - (m * 2).round()).abs() < 1e-6;
      double tinggiTik = 7;
      if (bulat) {
        tinggiTik = 18;
      } else if (setengah) {
        tinggiTik = 12;
      }
      canvas.drawLine(Offset(x, yBaris), Offset(x, yBaris - tinggiTik), tipis);
      if (bulat && m.round() % langkahLabel == 0) {
        final nilai = m.abs().round();
        _teks(canvas, '$nilai m', Offset(x, yBaris + 14), ukuran: 12, tengah: true);
      }
    }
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
  bool shouldRepaint(PelukisLebar old) => old.tinggi != tinggi || old.fov != fov;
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
      child: Padding(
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
            Text('Sudut pandang (FOV): ${_f.round()}°'),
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
                  'Bentangkan meteran di jalan, atur tinggi kamera sampai angka penggaris cocok. Atur tinggi dulu, FOV belakangan.',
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
