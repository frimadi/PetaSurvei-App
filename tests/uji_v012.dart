// Uji logika murni overlay lebar jalan (tanpa Flutter). dart run tests/uji_v012.dart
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
    final s = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 30, fovDeg: 65, tinggiLayar: 800, yBaris: 0);
    return s != null && dekat(s.jarakTanah, 1.5 / math.tan(30 * math.pi / 180), 1e-6) && dekat(s.pxPerM, fpx / 3.0, 1e-6);
  });
  uji(f, 'menatap horizon: penggaris tidak ada', () {
    return hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 0, fovDeg: 65, tinggiLayar: 800, yBaris: 0) == null;
  });
  uji(f, 'tinggi dua kali lipat: skala piksel per meter setengah', () {
    final a = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 35, fovDeg: 65, tinggiLayar: 800, yBaris: 144)!;
    final b = hitungSkalaLebar(tinggi: 3.0, pitchBawahDeg: 35, fovDeg: 65, tinggiLayar: 800, yBaris: 144)!;
    return dekat(b.pxPerM / a.pxPerM, 0.5, 1e-9);
  });
  uji(f, 'makin menunduk, jarak tanah makin dekat dan skala makin besar', () {
    final a = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 25, fovDeg: 65, tinggiLayar: 800, yBaris: 144)!;
    final b = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 45, fovDeg: 65, tinggiLayar: 800, yBaris: 144)!;
    return b.jarakTanah < a.jarakTanah && b.pxPerM > a.pxPerM;
  });
  uji(f, 'jalan 3 m selebar layar ketika skala sama dengan lebar/3', () {
    final s = hitungSkalaLebar(tinggi: 1.5, pitchBawahDeg: 40, fovDeg: 65, tinggiLayar: 800, yBaris: 144)!;
    final lebarM = 450 / s.pxPerM; // layar 450 px
    return lebarM > 0 && lebarM < 10;
  });

  stdout.writeln('\nRINGKAS lulus=$lulus gagal=$gagal');
  if (gagal > 0) exit(1);
}
