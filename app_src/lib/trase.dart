// [FITUR: Tracking trase]  Model dan hitungan murni (tanpa Flutter) agar bisa diuji.
import 'data_peta.dart';

/// Satu titik rekaman: koordinat, waktu (milidetik sejak epoch), akurasi (m).
class TitikTrase {
  final double lat;
  final double lon;
  final int waktuMs;
  final double akurasi;
  const TitikTrase(this.lat, this.lon, this.waktuMs, this.akurasi);

  List<num> toJson() => [lat, lon, waktuMs, akurasi];

  static TitikTrase? dari(dynamic a) {
    if (a is! List || a.length < 3) return null;
    try {
      final lat = (a[0] as num).toDouble(), lon = (a[1] as num).toDouble();
      if (!lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) return null;
      return TitikTrase(lat, lon, (a[2] as num).toInt(), a.length > 3 ? (a[3] as num).toDouble() : 0);
    } catch (_) {
      return null;
    }
  }
}

/// Aturan menerima titik baru: akurasi cukup baik dan sudah bergeser minimal [jarakMin] meter dari titik terakhir.
bool terimaTitik(TitikTrase? terakhir, TitikTrase baru, {double jarakMin = 5, double akurasiMaks = 30}) {
  if (baru.akurasi > akurasiMaks) return false;
  if (terakhir == null) return true;
  return jarakMeter(terakhir.lat, terakhir.lon, baru.lat, baru.lon) >= jarakMin;
}

double jarakTotal(List<TitikTrase> t) {
  var m = 0.0;
  for (var i = 1; i < t.length; i++) {
    m += jarakMeter(t[i - 1].lat, t[i - 1].lon, t[i].lat, t[i].lon);
  }
  return m;
}

String teksDurasi(Duration d) {
  final j = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  String dua(int n) => n.toString().padLeft(2, '0');
  return j > 0 ? '$j:${dua(m)}:${dua(s)}' : '${dua(m)}:${dua(s)}';
}

class Trase {
  final String id;
  String nama;
  final String mulai; // ISO dengan zona
  String selesai; // kosong bila belum selesai
  final List<TitikTrase> titik;
  int jedaMs; // total waktu jeda (ms), tidak dihitung sebagai durasi

  Trase({
    required this.id,
    required this.nama,
    required this.mulai,
    this.selesai = '',
    List<TitikTrase>? titik,
    this.jedaMs = 0,
  }) : titik = titik ?? [];

  double get jarakM => jarakTotal(titik);

  /// Durasi bergerak = waktu titik terakhir - pertama - jeda.
  Duration get durasi {
    if (titik.length < 2) return Duration.zero;
    final ms = titik.last.waktuMs - titik.first.waktuMs - jedaMs;
    return Duration(milliseconds: ms < 0 ? 0 : ms);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'mulai': mulai,
        'selesai': selesai,
        'jeda': jedaMs,
        't': [for (final p in titik) p.toJson()],
      };

  static Trase? dari(Map j) {
    try {
      final t = <TitikTrase>[];
      for (final e in (j['t'] as List? ?? const [])) {
        final p = TitikTrase.dari(e);
        if (p != null) t.add(p);
      }
      return Trase(
        id: (j['id'] ?? '').toString(),
        nama: (j['nama'] ?? '').toString(),
        mulai: (j['mulai'] ?? '').toString(),
        selesai: (j['selesai'] ?? '').toString(),
        titik: t,
        jedaMs: ((j['jeda'] as num?) ?? 0).toInt(),
      );
    } catch (_) {
      return null;
    }
  }
}
