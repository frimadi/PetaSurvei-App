// [FITUR: Titik keterangan]  Model murni (tanpa Flutter).

const jenisKeteranganBawaan = ['Jembatan', 'Gorong-gorong', 'Kerusakan', 'Patok / KM', 'Persimpangan', 'Lainnya'];

/// Titik yang ditambahkan petugas langsung di peta (bukan foto): jembatan, gorong-gorong, kerusakan, dan sebagainya.
class Keterangan {
  final String id;
  String nama;
  String jenis;
  String catatan;
  double lat;
  double lon;
  final String waktu; // ISO dengan zona

  Keterangan({
    required this.id,
    required this.nama,
    required this.jenis,
    this.catatan = '',
    required this.lat,
    required this.lon,
    required this.waktu,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'jenis': jenis,
        'catatan': catatan,
        'lat': lat,
        'lon': lon,
        'waktu': waktu,
      };

  static Keterangan? dari(Map j) {
    try {
      final lat = (j['lat'] as num).toDouble(), lon = (j['lon'] as num).toDouble();
      if (!lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) return null;
      final id = (j['id'] ?? '').toString();
      if (id.isEmpty) return null;
      return Keterangan(
        id: id,
        nama: (j['nama'] ?? '').toString(),
        jenis: (j['jenis'] ?? 'Lainnya').toString(),
        catatan: (j['catatan'] ?? '').toString(),
        lat: lat,
        lon: lon,
        waktu: (j['waktu'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }
}
