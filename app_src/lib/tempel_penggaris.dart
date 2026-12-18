// [FITUR: Penggaris lebar ikut di foto]  Menempel penggaris perkiraan ke foto hasil jepretan.
// Dijalankan di isolate (compute). Memakai susunPenggaris() yang sama dengan pratinjau.
// Hanya untuk foto yang dijepret saat pilihan "Di foto" menyala; foto lain tidak diubah.
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'hitung_lebar.dart';
import 'watermark.dart' show lebarTeks, bersihkanTeks;

/// Teks [teks] berbayangan hitam, tinggi sekitar [tinggiTarget] piksel, berpusat di ([cx], [cy]).
void _tempelLabel(img.Image o, String teks, double cx, double cy, double tinggiTarget) {
  final font = img.arial48;
  final t = bersihkanTeks(teks);
  final w = lebarTeks(font, t) + 12;
  final kanvas = img.Image(width: w, height: font.lineHeight + 8, numChannels: 4);
  img.drawString(kanvas, t, font: font, x: 6, y: 5, color: img.ColorRgba8(0, 0, 0, 255));
  img.drawString(kanvas, t, font: font, x: 4, y: 3, color: img.ColorRgba8(255, 255, 255, 255));
  final skala = tinggiTarget / font.lineHeight;
  final lb = (w * skala).round().clamp(1, o.width);
  final tb = (kanvas.height * skala).round().clamp(1, o.height);
  final kecil = img.copyResize(kanvas, width: lb, height: tb, interpolation: img.Interpolation.average);
  final x = (cx - lb / 2).round();
  final y = (cy - tb / 2).round();
  if (x < 0 || y < 0 || x + lb > o.width || y + tb > o.height) return;
  img.compositeImage(o, kecil, dstX: x, dstY: y);
}

/// Isi [p]: data (Uint8List JPEG), lebarBox, tinggiBox (double, ukuran pratinjau saat jepret),
/// tinggi (m), pitch (derajat), roll (derajat), fov (derajat), baris (pecahan).
/// Mengembalikan JPEG baru, atau null bila tidak bisa (foto tidak diubah).
Uint8List? tempelPenggarisKeFoto(Map<String, dynamic> p) {
  try {
    final data = p['data'] as Uint8List;
    final lebarBox = (p['lebarBox'] as num).toDouble();
    final tinggiBox = (p['tinggiBox'] as num).toDouble();
    final asli = img.decodeJpg(data);
    if (asli == null) return null;
    final o = img.bakeOrientation(asli);

    // Foto dan pratinjau harus sama orientasi dan sama rasio, kalau tidak letak penggaris meleset.
    if ((o.width >= o.height) != (lebarBox >= tinggiBox)) return null;
    final sx = o.width / lebarBox;
    final sy = o.height / tinggiBox;
    if ((sx / sy - 1).abs() > 0.04) return null;
    final sk = (sx + sy) / 2;

    final geo = susunPenggaris(
      lebar: lebarBox,
      tinggiBox: tinggiBox,
      tinggiKamera: (p['tinggi'] as num).toDouble(),
      pitchBawahDeg: (p['pitch'] as num).toDouble(),
      fovDeg: (p['fov'] as num).toDouble(),
      rollDeg: (p['roll'] as num).toDouble(),
      barisPecahan: (p['baris'] as num).toDouble(),
    );
    if (geo == null) return null;

    final putih = img.ColorRgba8(255, 255, 255, 255);
    final redup = img.ColorRgba8(255, 255, 255, 170);
    final bayang = img.ColorRgba8(0, 0, 0, 150);
    // Garis penggaris utama diberi bayangan tipis agar terbaca di jalan terang.
    for (final g in geo.garis) {
      if (g.jenis != 1) continue;
      img.drawLine(o,
          x1: (g.x1 * sx).round(), y1: (g.y1 * sy + 2 * sk).round(),
          x2: (g.x2 * sx).round(), y2: (g.y2 * sy + 2 * sk).round(),
          color: bayang, thickness: math.max(1.0, 2.0 * sk * 0.6));
    }
    for (final g in geo.garis) {
      final tebal = g.jenis == 1 ? 2.0 : (g.jenis == 0 ? 1.5 : 1.3);
      img.drawLine(o,
          x1: (g.x1 * sx).round(), y1: (g.y1 * sy).round(),
          x2: (g.x2 * sx).round(), y2: (g.y2 * sy).round(),
          color: g.jenis == 0 ? redup : putih,
          thickness: math.max(1.0, tebal * sk * 0.6));
    }
    for (final l in geo.label) {
      _tempelLabel(o, l.teks, l.x * sx, l.y * sy, 15 * sk);
    }
    final tinggiTeks = (p['tinggi'] as num).toStringAsFixed(2).replaceAll('.', ',');
    _tempelLabel(
        o,
        'Penggaris perkiraan | tinggi kamera $tinggiTeks m | FOV ${(p['fov'] as num).round()} deg',
        o.width / 2,
        14 * sk,
        13 * sk);
    return Uint8List.fromList(img.encodeJpg(o, quality: 92));
  } catch (_) {
    return null;
  }
}
