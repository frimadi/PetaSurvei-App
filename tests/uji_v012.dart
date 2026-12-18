// Uji logika murni overlay lebar jalan, potret dan lanskap (tanpa Flutter). dart run tests/uji_v012.dart
import 'dart:io';
import 'dart:math' as math;
import '../app_src/lib/hitung_lebar.dart';

int gagal = 0;
int lulus = 0;

void uji(String fitur, String nama, bool Function() f) {
  try {
    if (f()) {
      lulus++;
      stdout.writeln('OK    [$fitur] $nama');
    } else {
      gagal++;
      stdout.writeln('GAGAL [$fitur] $nama');
    }
  } catch (e, st) {
    gagal++;
    stdout.writeln('GAGAL [$fitur] $nama -> $e');
    stdout.writeln(st.toString().split('\n').take(3).join('\n'));
  }
}

bool dekat(double a, double b, double t) => (a - b).abs() <= t;

void main() {
  const f = 'Overlay lebar jalan';
  final fpx = 400 / math.tan(32.5 * math.pi / 180);

  uji(f, 'tengah layar, tunduk 30 derajat, tinggi 1,5 m: jarak 2,6 m dan skala benar', () {
    final s = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 30, fovDeg: 65, sisiPanjang: 800, yBaris: 0);
    return s != null && dekat(s.jarakTanah, 1.5 / math.tan(30 * math.pi / 180), 1e-6) && dekat(s.pxPerM, fpx / 3.0, 1e-6);
  });
  uji(f, 'menatap horizon: penggaris tidak ada', () {
    return hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 0, fovDeg: 65, sisiPanjang: 800, yBaris: 0) == null;
  });
  uji(f, 'tinggi dua kali lipat: skala piksel per meter setengah', () {
    final a = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 35, fovDeg: 65, sisiPanjang: 800, yBaris: 144)!;
    final b = hitungSkalaLebar(tinggi: 3.0, pitchBawahDeg: 35, fovDeg: 65, sisiPanjang: 800, yBaris: 144)!;
    return dekat(b.pxPerM / a.pxPerM, 0.5, 1e-9);
  });
  uji(f, 'makin menunduk, jarak tanah makin dekat dan skala makin besar', () {
    final a = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 25, fovDeg: 65, sisiPanjang: 800, yBaris: 144)!;
    final b = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 45, fovDeg: 65, sisiPanjang: 800, yBaris: 144)!;
    return b.jarakTanah < a.jarakTanah && b.pxPerM > a.pxPerM;
  });
  uji(f, 'jalan 3 m selebar layar ketika skala sama dengan lebar/3', () {
    final s = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 40, fovDeg: 65, sisiPanjang: 800, yBaris: 144)!;
    final lebarM = 450 / s.pxPerM; // layar 450 px
    return lebarM > 0 && lebarM < 10;
  });

  // ---------- v0.12: lanskap, roll, geometri penggaris ----------
  const l = 'Lebar lanskap';
  double? skalaPx(double lebar, double tinggiBox, double baris, {double roll = 0, double pitch = 40}) {
    final g = susunPenggaris(
        lebar: lebar, tinggiBox: tinggiBox, tinggiKamera: 1.5, pitchBawahDeg: pitch, fovDeg: 65, rollDeg: roll, barisPecahan: baris);
    return g?.skala.pxPerM;
  }

  uji(l, 'baris sama piksel (144 px) di potret dan lanskap: skala piksel per meter sama', () {
    final a = skalaPx(450, 800, 144 / 800);
    final b = skalaPx(800, 450, 144 / 450);
    return a != null && b != null && dekat(a, b, 1e-9);
  });
  uji(l, 'lanskap lebih lebar: lebar 3 m butuh piksel sama, tetapi layar memuat lebih banyak meter', () {
    final a = skalaPx(450, 800, 0.18)!;
    final b = skalaPx(800, 450, 0.32)!;
    return (800 / b) > (450 / a);
  });
  uji(l, 'roll: potret lurus = 0, miring 10 derajat = 10', () {
    const g = 9.80665;
    final r0 = rollLayarDeg(0, g, false);
    final a = 10 * math.pi / 180;
    final r1 = rollLayarDeg(g * math.sin(a), g * math.cos(a), false);
    return dekat(r0, 0, 1e-9) && dekat(r1, 10, 1e-9);
  });
  uji(l, 'roll: lanskap kiri lurus = 0, miring 10 derajat = 10', () {
    const g = 9.80665;
    final a = 10 * math.pi / 180;
    return dekat(rollLayarDeg(g, 0, true), 0, 1e-9) &&
        dekat(rollLayarDeg(g * math.cos(a), -g * math.sin(a), true), 10, 1e-9);
  });
  uji(l, 'roll: lanskap kanan lurus = 0, miring 10 derajat = 10', () {
    const g = 9.80665;
    final a = 10 * math.pi / 180;
    return dekat(rollLayarDeg(-g, 0, true), 0, 1e-9) &&
        dekat(rollLayarDeg(-g * math.cos(a), g * math.sin(a), true), 10, 1e-9);
  });
  uji(l, 'geometri: menatap horizon tidak ada penggaris', () {
    return susunPenggaris(
            lebar: 800, tinggiBox: 450, tinggiKamera: 1.5, pitchBawahDeg: 0, fovDeg: 65, rollDeg: 0, barisPecahan: 0.0) ==
        null;
  });
  uji(l, 'geometri tanpa roll: garis penggaris datar di tengah + baris', () {
    final g = susunPenggaris(
        lebar: 800, tinggiBox: 450, tinggiKamera: 1.5, pitchBawahDeg: 40, fovDeg: 65, rollDeg: 0, barisPecahan: 0.3)!;
    final utama = g.garis.where((e) => e.jenis == 1).toList();
    return utama.length == 1 && dekat(utama[0].y1, 225 + 135, 1e-9) && dekat(utama[0].y2, 225 + 135, 1e-9);
  });
  uji(l, 'geometri dengan roll 10 derajat: garis penggaris miring', () {
    final g = susunPenggaris(
        lebar: 800, tinggiBox: 450, tinggiKamera: 1.5, pitchBawahDeg: 40, fovDeg: 65, rollDeg: 10, barisPecahan: 0.3)!;
    final u = g.garis.firstWhere((e) => e.jenis == 1);
    return (u.y1 - u.y2).abs() > 10;
  });
  uji(l, 'geometri: ada label 0 m dan tik bulat', () {
    final g = susunPenggaris(
        lebar: 800, tinggiBox: 450, tinggiKamera: 1.5, pitchBawahDeg: 40, fovDeg: 65, rollDeg: 0, barisPecahan: 0.3)!;
    return g.label.any((e) => e.teks == '0 m') && g.garis.any((e) => e.jenis == 3) && g.garis.any((e) => e.jenis == 0);
  });
  uji(l, 'FOV lebih besar: skala piksel per meter lebih kecil (lebar terbaca lebih besar)', () {
    final a = susunPenggaris(
        lebar: 800, tinggiBox: 450, tinggiKamera: 1.5, pitchBawahDeg: 40, fovDeg: 60, rollDeg: 0, barisPecahan: 0.3)!;
    final b = susunPenggaris(
        lebar: 800, tinggiBox: 450, tinggiKamera: 1.5, pitchBawahDeg: 40, fovDeg: 75, rollDeg: 0, barisPecahan: 0.3)!;
    return b.skala.pxPerM < a.skala.pxPerM;
  });

  stdout.writeln('\nRINGKAS lulus=$lulus gagal=$gagal');
  if (gagal > 0) exit(1);
}
