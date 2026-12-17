// [FITUR: Atribut tampil]  Atribut SK Jalan dan pemilihan kolom yang ditampilkan. Logika murni.
import 'dart:convert';

/// Kolom yang tampil bawaan di rincian ruas SK (bila pengguna belum memilih).
const atributBawaanKab = <String>{
  'ID_GIS', 'NAMA_JL', 'Nama_Lain', 'kecamatan', 'Desa_Kel', 'Status', 'Fungsi', 'Panjang_M',
  'Ttik_Pangk', 'Titik_Ujun', 'Km_Awal', 'Thn_Data',
};
const atributBawaanDesa = <String>{
  'ID_GIS', 'NAMA_JL', 'Nama_Lain', 'kecamatan', 'DESA_KELUR', 'Status_Jal', 'KONDISI_JL', 'KONSTRUKSI',
  'Lebar', 'Panjang_M', 'Ttik_Pangk', 'Titik_Ujun', 'Keterangan',
};

Set<String> atributBawaan(String jenis) => jenis == 'D' ? atributBawaanDesa : atributBawaanKab;

/// Ringkasan satu kolom untuk dialog pemilihan: nama, contoh nilai, dan jumlah baris yang terisi.
class ProfilKolom {
  final String nama;
  final String contoh;
  final int terisi;
  final int total;
  const ProfilKolom(this.nama, this.contoh, this.terisi, this.total);
}

/// Profil kolom dari sekumpulan baris atribut. Urutan kolom mengikuti kemunculan pertama.
List<ProfilKolom> profilKolom(Iterable<Map<String, String>> baris, {int maksKolom = 200, int maksBaris = 20000}) {
  final urut = <String>[];
  final contoh = <String, String>{};
  final terisi = <String, int>{};
  var n = 0;
  for (final b in baris) {
    n++;
    if (n > maksBaris) break;
    b.forEach((k, v) {
      if (!terisi.containsKey(k)) {
        if (urut.length >= maksKolom) return;
        urut.add(k);
        terisi[k] = 0;
      }
      if (v.trim().isNotEmpty) {
        terisi[k] = terisi[k]! + 1;
        contoh.putIfAbsent(k, () => v.trim());
      }
    });
  }
  return [for (final k in urut) ProfilKolom(k, contoh[k] ?? '', terisi[k] ?? 0, n > maksBaris ? maksBaris : n)];
}

/// Atribut yang akan ditampilkan. [tampil] null berarti semua kolom. Nilai kosong disembunyikan bila diminta.
List<MapEntry<String, String>> saringAtribut(Map<String, String> a, Set<String>? tampil, {bool sembunyiKosong = true}) {
  final out = <MapEntry<String, String>>[];
  a.forEach((k, v) {
    if (tampil != null && !tampil.contains(k)) return;
    if (sembunyiKosong && v.trim().isEmpty) return;
    out.add(MapEntry(k, v));
  });
  return out;
}

/// Pilihan kolom disimpan sebagai teks JSON di pengaturan. Teks kosong berarti belum dipilih (null).
String tampilKeTeks(Set<String>? s) => s == null ? '' : jsonEncode(s.toList());

Set<String>? tampilDariTeks(String t) {
  if (t.trim().isEmpty) return null;
  try {
    final j = jsonDecode(t);
    if (j is List) return {for (final x in j) x.toString()};
  } catch (_) {}
  return null;
}

/// Atribut ruas SK per ID_GIS, dari berkas atr_kab.json / atr_desa.json (format kolom demi kolom, lihat tool/atribut_sk.py).
class AtributSk {
  final String jenis;
  final List<String> kolom;
  final Map<String, List<String?>> _ida;
  AtributSk(this.jenis, this.kolom, this._ida);

  int get jumlah => _ida.length;

  /// Atribut satu ruas (hanya yang terisi), urut menurut kolom. Kosong bila ID tidak ada.
  Map<String, String> untuk(String id) {
    final b = _ida[id];
    if (b == null) return const {};
    final out = <String, String>{};
    for (var i = 0; i < kolom.length && i < b.length; i++) {
      final v = b[i];
      if (v != null && v.isNotEmpty) out[kolom[i]] = v;
    }
    return out;
  }

  List<ProfilKolom> profil() => profilKolom(_ida.keys.map(untuk));
}

AtributSk uraiAtributSk(String teks) {
  final j = jsonDecode(teks) as Map;
  final kolom = [for (final k in (j['kolom'] as List)) k.toString()];
  final ida = <String, List<String?>>{};
  (j['ida'] as Map).forEach((k, v) {
    ida[k.toString()] = [for (final x in (v as List)) x == null ? null : x.toString()];
  });
  return AtributSk((j['j'] ?? '').toString(), kolom, ida);
}
