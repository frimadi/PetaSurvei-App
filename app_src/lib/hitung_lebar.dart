// [FITUR: Overlay lebar jalan di kamera survei]  Hitungan murni (tanpa Flutter).
//
// Model: kamera di tinggi [tinggi] meter, menunduk [pitchBawahDeg] derajat dari horizon.
// Satu baris layar (piksel [yBaris], positif = ke bawah dari tengah) memotong tanah pada
// sudut a = atan(yBaris / f) di bawah sumbu optik, dengan f = (sisiPanjang / 2) / tan(fov / 2).
// FOV selalu dihitung sepanjang SISI PANJANG gambar (potret maupun lanskap), sehingga kalibrasi
// yang dibuat saat potret tetap berlaku saat HP dilanskapkan.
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
/// [sisiPanjang] = sisi terpanjang area gambar (piksel), tempat FOV diukur.
SkalaLebar? hitungSkalaLebar({
  required double tinggi,
  required double pitchBawahDeg,
  required double fovDeg,
  required double sisiPanjang,
  required double yBaris,
}) {
  final f = (sisiPanjang / 2) / math.tan(fovDeg * math.pi / 360);
  final a = math.atan(yBaris / f);
  final sel = pitchBawahDeg * math.pi / 180 + a;
  if (sel < 0.035) return null;
  final r = tinggi / math.sin(sel);
  final z = r * math.cos(a);
  final d = tinggi / math.tan(sel);
  return SkalaLebar(d, f / z);
}

/// Kemiringan horizon terhadap LAYAR (derajat; 0 = HP lurus) dari akselerometer [ax], [ay]
/// (sumbu HP, dalam posisi alami potret). [layarLanskap] = tampilan aplikasi sedang lanskap.
/// Vektor akselerometer menunjuk ke atas dunia. Untuk potret: atas layar = +y HP.
/// Untuk lanskap kiri (HP diputar berlawanan arah jarum jam, ax > 0): atas layar = +x HP.
/// Untuk lanskap kanan (ax < 0): atas layar = -x HP.
double rollLayarDeg(double ax, double ay, bool layarLanskap) {
  double r;
  if (layarLanskap) {
    final s = ax >= 0 ? 1.0 : -1.0;
    r = math.atan2(-s * ay, ax.abs());
  } else {
    final s = ay >= 0 ? 1.0 : -1.0;
    r = math.atan2(s * ax, ay.abs());
  }
  return r * 180 / math.pi;
}

/// Satu garis pada penggaris (koordinat piksel dalam kotak pratinjau, roll sudah diterapkan).
/// jenis: 0 = as jalan (putus-putus), 1 = garis penggaris, 2 = tik kecil, 3 = tik besar (bulat).
class GarisPenggaris {
  final double x1, y1, x2, y2;
  final int jenis;
  const GarisPenggaris(this.x1, this.y1, this.x2, this.y2, this.jenis);
}

class LabelPenggaris {
  final String teks;
  final double x, y; // titik tengah teks
  const LabelPenggaris(this.teks, this.x, this.y);
}

class GeometriPenggaris {
  final SkalaLebar skala;
  final List<GarisPenggaris> garis;
  final List<LabelPenggaris> label;
  const GeometriPenggaris(this.skala, this.garis, this.label);
}

/// Menyusun garis dan label penggaris untuk kotak pratinjau [lebar] x [tinggiBox] piksel.
/// [barisPecahan] = letak penggaris, pecahan tinggi kotak di bawah titik tengah.
/// Dipakai bersama oleh pratinjau (CustomPainter) dan penempelan ke foto, jadi hasilnya sama.
/// Null bila baris penggaris tidak menyentuh tanah.
GeometriPenggaris? susunPenggaris({
  required double lebar,
  required double tinggiBox,
  required double tinggiKamera,
  required double pitchBawahDeg,
  required double fovDeg,
  required double rollDeg,
  required double barisPecahan,
}) {
  final panjang = math.max(lebar, tinggiBox);
  final yBaris = tinggiBox * barisPecahan;
  final s = hitungSkalaLebar(
    tinggi: tinggiKamera,
    pitchBawahDeg: pitchBawahDeg,
    fovDeg: fovDeg,
    sisiPanjang: panjang,
    yBaris: yBaris,
  );
  if (s == null) return null;

  final r = rollDeg * math.pi / 180;
  final cr = math.cos(r), sr = math.sin(r);
  final cx = lebar / 2, cy = tinggiBox / 2;
  double tx(double x, double y) => cx + x * cr - y * sr;
  double ty(double x, double y) => cy + x * sr + y * cr;

  final garis = <GarisPenggaris>[];
  final label = <LabelPenggaris>[];
  void g(double x1, double y1, double x2, double y2, int jenis) =>
      garis.add(GarisPenggaris(tx(x1, y1), ty(x1, y1), tx(x2, y2), ty(x2, y2), jenis));

  // As jalan: garis putus-putus tegak di tengah.
  for (double y = -panjang; y < panjang; y += 14) {
    g(0, y, 0, y + 7, 0);
  }

  // Penggaris melintang.
  final px = s.pxPerM;
  g(-panjang, yBaris, panjang, yBaris, 1);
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
    var jenis = 2;
    if (bulat) {
      tinggiTik = 18;
      jenis = 3;
    } else if (setengah) {
      tinggiTik = 12;
    }
    g(x, yBaris, x, yBaris - tinggiTik, jenis);
    if (bulat && m.round() % langkahLabel == 0) {
      final nilai = m.abs().round();
      label.add(LabelPenggaris('$nilai m', tx(x, yBaris + 14), ty(x, yBaris + 14)));
    }
  }
  return GeometriPenggaris(s, garis, label);
}
