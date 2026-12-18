// [FITUR: Overlay jarak di kamera survei]  v0.11, dari draf USULAN-PERUBAHAN.md.
// Overlay perkiraan jarak di tanah untuk layar kamera survei.
// Hanya memakai sensors_plus (sudah ada di pubspec.yaml), tanpa plugin baru.
//
// Model: kamera di tinggi [tinggi] meter, menunduk [pitchBawah] derajat dari
// horizon. Titik tanah berjarak d di depan kamera tampak pada layar di
//   y = f * tan(atan(tinggi / d) - pitch)      (y positif = ke bawah dari tengah)
// dengan f = (tinggi_preview / 2) / tan(fov / 2). Roll memutar seluruh gambar
// di bidang layar, jadi cukup memutar kanvas.

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'hitung_lebar.dart' show rollLayarDeg;

/// Pitch dan roll kamera belakang dari akselerometer.
/// Berdiri sendiri, jadi kompas.dart tidak perlu diubah.
class SudutKamera extends ChangeNotifier {
  List<double>? _a;
  StreamSubscription<AccelerometerEvent>? _sub;

  /// Derajat kamera menunduk dari horizon (+ = ke tanah, - = ke langit).
  double pitchBawah = 0;

  /// Derajat kemiringan horizon pada layar (0 = HP lurus).
  double roll = 0;

  /// True bila tampilan aplikasi sedang lanskap (diisi halaman survei). Menentukan rumus roll.
  bool layarLanskap = false;

  bool siap = false;

  void mulai() {
    if (_sub != null) return;
    _sub = accelerometerEventStream().listen((e) {
      final b = [e.x, e.y, e.z];
      final a = _a;
      _a = a == null ? b : [for (var i = 0; i < 3; i++) a[i] + 0.3 * (b[i] - a[i])];
      _hitung();
    }, onError: (_) {});
  }

  void henti() {
    _sub?.cancel();
    _sub = null;
    _a = null;
    siap = false;
  }

  void _hitung() {
    final a = _a!;
    final n = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
    if (n < 1) return;
    // Kamera menghadap -Z perangkat; vektor "atas" dunia = akselerometer / |a|.
    pitchBawah = math.asin((a[2] / n).clamp(-1.0, 1.0)) * 180 / math.pi;
    // Saat HP hampir rata (kamera lurus ke bawah) roll tidak berarti: pertahankan.
    if (pitchBawah.abs() < 80) {
      roll = rollLayarDeg(a[0], a[1], layarLanskap);
    }
    siap = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// Menggambar garis jarak (2-15 m), garis horizon tipis, dan crosshair berangka.
class PelukisJarak extends CustomPainter {
  final SudutKamera sudut;
  final double tinggi; // meter, tinggi kamera dari tanah
  final double fov; // derajat, sepanjang tinggi layar saat potret (sisi panjang sensor)

  PelukisJarak({required this.sudut, required this.tinggi, required this.fov})
      : super(repaint: sudut);

  static const _jarak = [2.0, 4.0, 6.0, 8.0, 10.0, 12.0, 15.0];
  static const _maksTengah = 50.0;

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
    final f = (size.height / 2) / math.tan(fov * math.pi / 360);
    final p = sudut.pitchBawah * math.pi / 180;
    final lebar = size.longestSide;

    // --- Garis di bidang gambar (ikut roll) ---
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(sudut.roll * math.pi / 180);

    // Horizon (jarak tak hingga), tipis, hanya bila kamera hampir mendatar.
    if (p.abs() < 1.2) {
      final yh = f * math.tan(-p);
      canvas.drawLine(Offset(-lebar, yh), Offset(lebar, yh),
          Paint()..color = Colors.white38..strokeWidth = 1);
    }

    for (final d in _jarak) {
      final sel = math.atan(tinggi / d) - p;
      if (sel.abs() > 1.4) continue; // di luar bidang pandang
      final y = f * math.tan(sel);
      if (y.abs() > lebar) continue;
      final alpha = d <= 8 ? 220 : 150; // makin jauh makin tidak akurat
      canvas.drawLine(
        Offset(-lebar, y),
        Offset(lebar, y),
        Paint()
          ..color = Colors.amber.withAlpha(alpha)
          ..strokeWidth = 2,
      );
      _teks(canvas, '${d.round()} m', Offset(-size.width / 2 + 10, y - 17));
    }
    canvas.restore();

    // --- Crosshair di tengah layar (tidak ikut roll) ---
    final c = size.center(Offset.zero);
    final garis = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.5;
    canvas.drawLine(c + const Offset(-14, 0), c + const Offset(-4, 0), garis);
    canvas.drawLine(c + const Offset(4, 0), c + const Offset(14, 0), garis);
    canvas.drawLine(c + const Offset(0, -14), c + const Offset(0, -4), garis);
    canvas.drawLine(c + const Offset(0, 4), c + const Offset(0, 14), garis);

    String angka;
    if (sudut.pitchBawah < 1.5) {
      angka = '—'; // menatap horizon atau ke atas
    } else {
      final d = tinggi / math.tan(p);
      angka = d > _maksTengah ? '> ${_maksTengah.round()} m' : '≈ ${_fmt(d)} m';
    }
    _teks(canvas, angka, c + const Offset(0, 28), ukuran: 16, tengah: true);

    _teks(canvas, 'perkiraan · tinggi kamera ${_fmt(tinggi)} m',
        Offset(size.width / 2, size.height - 12),
        ukuran: 11, warna: Colors.white70, tengah: true);
  }

  @override
  bool shouldRepaint(PelukisJarak old) => old.tinggi != tinggi || old.fov != fov;
}

/// Panel geser untuk kalibrasi tinggi kamera dan FOV sambil melihat garisnya.
class PanelKalibrasi extends StatefulWidget {
  final double tinggi, fov;
  final void Function(double tinggi, double fov) onUbah;
  const PanelKalibrasi({super.key, required this.tinggi, required this.fov, required this.onUbah});

  @override
  State<PanelKalibrasi> createState() => _PanelKalibrasiState();
}

class _PanelKalibrasiState extends State<PanelKalibrasi> {
  late double _t = widget.tinggi;
  late double _f = widget.fov;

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
            Text('Kalibrasi jarak (perkiraan)', style: tema.titleMedium),
            const SizedBox(height: 8),
            Text('Tinggi kamera dari tanah: ${_t.toStringAsFixed(2).replaceAll('.', ',')} m'),
            Slider(
              value: _t,
              min: 0.8,
              max: 2.2,
              divisions: 28,
              onChanged: (v) {
                setState(() => _t = v);
                widget.onUbah(_t, _f);
              },
            ),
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
            Text('Cocokkan garis dengan titik yang sudah diukur meteran.', style: tema.bodySmall),
          ],
        ),
      ),
    );
  }
}
