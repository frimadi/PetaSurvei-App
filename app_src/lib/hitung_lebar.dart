// [FITUR: Overlay lebar jalan di kamera survei]  Hitungan murni (tanpa Flutter).
//
// Model: kamera di tinggi [tinggi] meter, menunduk [pitchBawahDeg] derajat dari horizon.
// Satu baris layar (piksel [yBaris], positif = ke bawah dari tengah) memotong tanah pada
// sudut a = atan(yBaris / f) di bawah sumbu optik, dengan f = (tinggiLayar / 2) / tan(fov / 2).
// Sinar ke tanah turun (pitch + a) dari horizon, sehingga:
//   jarak sinar   r = tinggi / sin(pitch + a)
//   kedalaman     z = r * cos(a)          (jarak sepanjang sumbu optik)
//   jarak tanah   d = tinggi / tan(pitch + a)
// Benda selebar x di tanah pada baris itu tampak selebar  f * x / z  piksel.
import 'dart:math' as math;

class SkalaLebar {
  /// Jarak di tanah (m) dari kaki kamera ke baris penggaris.
  final double jarakTanah;

  /// Piksel layar untuk setiap 1 meter di sepanjang baris penggaris.
  final double pxPerM;
  const SkalaLebar(this.jarakTanah, this.pxPerM);
}

/// Skala penggaris pada baris [yBaris]. Null bila baris itu tidak menyentuh tanah
/// (sinar kurang dari sekitar 2 derajat di bawah horizon).
SkalaLebar? hitungSkalaLebar({
  required double tinggi,
  required double pitchBawahDeg,
  required double fovDeg,
  required double tinggiLayar,
  required double yBaris,
}) {
  final f = (tinggiLayar / 2) / math.tan(fovDeg * math.pi / 360);
  final a = math.atan(yBaris / f);
  final sel = pitchBawahDeg * math.pi / 180 + a;
  if (sel < 0.035) return null;
  final r = tinggi / math.sin(sel);
  final z = r * math.cos(a);
  final d = tinggi / math.tan(sel);
  return SkalaLebar(d, f / z);
}
