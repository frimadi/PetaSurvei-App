/// Tautan Google Maps, pesan bagikan, dan pembacaan tautan masuk (Dart murni, teruji).

const alamatWebsiteBawaan = 'https://frimadi.github.io/PetaSurvei/';
const skemaAplikasi = 'surveijalan';

String _koordinat(double lat, double lon) => '${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)}';

String urlMaps(double lat, double lon) =>
    'https://www.google.com/maps/search/?api=1&query=${_koordinat(lat, lon)}';

String urlRute(double lat, double lon) =>
    'https://www.google.com/maps/dir/?api=1&destination=${_koordinat(lat, lon)}&travelmode=driving';

/// Alamat website tanpa query/fragment, selalu berakhiran '/'.
String dasarWebsite(String s) {
  var t = s.trim();
  if (t.isEmpty) t = alamatWebsiteBawaan;
  final a = t.indexOf('#');
  if (a >= 0) t = t.substring(0, a);
  final b = t.indexOf('?');
  if (b >= 0) t = t.substring(0, b);
  if (!t.startsWith('http://') && !t.startsWith('https://')) t = 'https://$t';
  return t.endsWith('/') ? t : '$t/';
}

/// Tautan website yang langsung membuka satu foto. [segarkan] menambah penanda agar halaman yang
/// sudah terbuka tetap bereaksi walau ID-nya sama.
String tautanFoto(String website, String id, {bool segarkan = false}) =>
    '${dasarWebsite(website)}#foto=${Uri.encodeComponent(id)}${segarkan ? '&t=${DateTime.now().millisecondsSinceEpoch}' : ''}';

final _polaId = RegExp(r'^[A-Za-z0-9_-]{6,60}$');

/// Mengambil ID foto dari surveijalan://foto/ID atau dari https://.../#foto=ID. Null bila bukan tautan foto.
String? idFotoDariTautan(Uri? u) {
  if (u == null) return null;
  String? id;
  if (u.scheme == skemaAplikasi) {
    if (u.host == 'foto' && u.pathSegments.isNotEmpty) {
      id = u.pathSegments.first;
    } else if (u.pathSegments.length >= 2 && u.pathSegments[0] == 'foto') {
      id = u.pathSegments[1];
    }
  } else if (u.scheme == 'http' || u.scheme == 'https') {
    final f = u.fragment;
    if (f.startsWith('foto=')) {
      id = Uri.splitQueryString(f)['foto'];
    }
  }
  if (id == null) return null;
  id = Uri.decodeComponent(id);
  return _polaId.hasMatch(id) ? id : null;
}

String _waktuRingkas(String iso) {
  if (iso.length < 16) return iso;
  return '${iso.substring(8, 10)}-${iso.substring(5, 7)}-${iso.substring(0, 4)} ${iso.substring(11, 16)}';
}

/// Pesan siap kirim (WhatsApp dll). Tautan website hanya disertakan bila foto sudah terkirim ke Drive.
String susunPesanBagikan({
  required String id,
  required String ruas,
  required String idRuas,
  required String sta,
  required String kondisi,
  required String waktuIso,
  required double lat,
  required double lon,
  double? akurasi,
  required int bearing,
  required String petugas,
  required String catatan,
  required String website,
  required bool terkirim,
}) {
  final nama = ruas.trim().isEmpty ? '(Jalan tidak diisi)' : ruas.trim();
  final b = StringBuffer('*Survei Jalan*\n');
  b.writeln(idRuas.isEmpty ? nama : '$nama ($idRuas)');
  final rinci = [if (sta.isNotEmpty) 'STA $sta', if (kondisi.isNotEmpty) kondisi];
  if (rinci.isNotEmpty) b.writeln(rinci.join(' | '));
  final wkt = [_waktuRingkas(waktuIso), if (petugas.trim().isNotEmpty) petugas.trim()];
  b.writeln(wkt.join(' | '));
  if (catatan.trim().isNotEmpty) b.writeln('Catatan: ${catatan.trim()}');
  b.writeln('Lokasi: ${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}'
      '${akurasi != null ? ' (akurasi +/-${akurasi.round()} m)' : ''}, arah $bearing derajat');
  b.writeln('Google Maps: ${urlMaps(lat, lon)}');
  if (terkirim) b.writeln('Foto dan peta: ${tautanFoto(website, id)}');
  return b.toString().trimRight();
}
