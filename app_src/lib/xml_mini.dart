// [FITUR: Impor berkas (GPX/KML)]  Pembaca XML ringkas, tanpa paket tambahan.
// Cukup untuk GPX dan KML: elemen, atribut, teks, CDATA, komentar, entitas. Nama elemen dijadikan huruf kecil
// dan awalan namespace dibuang (gpx:wpt -> wpt).

class SimpulXml {
  final String nama;
  final Map<String, String> atribut;
  final List<SimpulXml> anak = [];
  final StringBuffer _teks = StringBuffer();
  SimpulXml(this.nama, this.atribut);

  String get teks => _teks.toString().trim();

  /// Anak langsung dengan nama tertentu.
  Iterable<SimpulXml> anakDengan(String n) => anak.where((e) => e.nama == n);

  SimpulXml? anakPertama(String n) {
    for (final e in anak) {
      if (e.nama == n) return e;
    }
    return null;
  }

  /// Semua turunan (kedalaman berapa pun) dengan nama tertentu, urut dokumen.
  List<SimpulXml> turunan(String n) {
    final out = <SimpulXml>[];
    final tumpukan = <SimpulXml>[this];
    while (tumpukan.isNotEmpty) {
      final s = tumpukan.removeLast();
      for (var i = s.anak.length - 1; i >= 0; i--) {
        tumpukan.add(s.anak[i]);
      }
      if (!identical(s, this) && s.nama == n) out.add(s);
    }
    return out;
  }

  /// Teks anak langsung bernama n, atau kosong.
  String teksAnak(String n) => anakPertama(n)?.teks ?? '';
}

class GalatXml implements Exception {
  final String pesan;
  GalatXml(this.pesan);
  @override
  String toString() => pesan;
}

String _nama(String s) {
  final i = s.indexOf(':');
  return (i >= 0 ? s.substring(i + 1) : s).toLowerCase();
}

String _entitas(String s) {
  if (!s.contains('&')) return s;
  return s.replaceAllMapped(RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|amp|lt|gt|quot|apos);'), (m) {
    final e = m[1]!;
    switch (e) {
      case 'amp':
        return '&';
      case 'lt':
        return '<';
      case 'gt':
        return '>';
      case 'quot':
        return '"';
      case 'apos':
        return "'";
    }
    final n = e.startsWith('#x') ? int.tryParse(e.substring(2), radix: 16) : int.tryParse(e.substring(1));
    return n == null ? m[0]! : String.fromCharCode(n);
  });
}

/// Mengurai dokumen XML menjadi pohon. Akar dikembalikan (elemen terluar).
SimpulXml uraiXml(String s) {
  final akar = SimpulXml('#dokumen', {});
  final tumpukan = <SimpulXml>[akar];
  var i = 0;
  final n = s.length;
  while (i < n) {
    final lt = s.indexOf('<', i);
    if (lt < 0) {
      tumpukan.last._teks.write(_entitas(s.substring(i)));
      break;
    }
    if (lt > i) tumpukan.last._teks.write(_entitas(s.substring(i, lt)));
    if (s.startsWith('<!--', lt)) {
      final e = s.indexOf('-->', lt + 4);
      if (e < 0) throw GalatXml('Komentar XML tidak ditutup');
      i = e + 3;
    } else if (s.startsWith('<![CDATA[', lt)) {
      final e = s.indexOf(']]>', lt + 9);
      if (e < 0) throw GalatXml('CDATA tidak ditutup');
      tumpukan.last._teks.write(s.substring(lt + 9, e));
      i = e + 3;
    } else if (s.startsWith('<?', lt)) {
      final e = s.indexOf('?>', lt + 2);
      if (e < 0) throw GalatXml('Instruksi XML tidak ditutup');
      i = e + 2;
    } else if (s.startsWith('<!', lt)) {
      // DOCTYPE dan sejenisnya: lewati sampai '>' (dengan kurung siku bersarang).
      var dalam = 0;
      var k = lt + 2;
      while (k < n) {
        final c = s[k];
        if (c == '[') dalam++;
        if (c == ']') dalam--;
        if (c == '>' && dalam <= 0) break;
        k++;
      }
      i = k + 1;
    } else if (s.startsWith('</', lt)) {
      final e = s.indexOf('>', lt + 2);
      if (e < 0) throw GalatXml('Tag penutup tidak lengkap');
      final nm = _nama(s.substring(lt + 2, e).trim());
      if (tumpukan.length <= 1) throw GalatXml('Tag penutup </$nm> tanpa pembuka');
      // Toleran: naik sampai menemukan pembuka yang cocok.
      var idx = tumpukan.length - 1;
      while (idx > 0 && tumpukan[idx].nama != nm) {
        idx--;
      }
      if (idx == 0) throw GalatXml('Tag penutup </$nm> tidak cocok');
      tumpukan.removeRange(idx, tumpukan.length);
      i = e + 1;
    } else {
      // Tag pembuka: cari '>' di luar tanda kutip.
      var k = lt + 1;
      String? kutip;
      while (k < n) {
        final c = s[k];
        if (kutip != null) {
          if (c == kutip) kutip = null;
        } else if (c == '"' || c == "'") {
          kutip = c;
        } else if (c == '>') {
          break;
        }
        k++;
      }
      if (k >= n) throw GalatXml('Tag pembuka tidak lengkap');
      var isi = s.substring(lt + 1, k);
      final mandiri = isi.endsWith('/');
      if (mandiri) isi = isi.substring(0, isi.length - 1);
      isi = isi.trim();
      final sp = isi.indexOf(RegExp(r'\s'));
      final nm = _nama(sp < 0 ? isi : isi.substring(0, sp));
      final atribut = <String, String>{};
      if (sp >= 0) {
        for (final m in RegExp('([A-Za-z_:][-A-Za-z0-9_:.]*)\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\')').allMatches(isi.substring(sp))) {
          atribut[_nama(m[1]!)] = _entitas(m[2] ?? m[3] ?? '');
        }
      }
      final el = SimpulXml(nm, atribut);
      tumpukan.last.anak.add(el);
      if (!mandiri) tumpukan.add(el);
      i = k + 1;
    }
  }
  if (akar.anak.isEmpty) throw GalatXml('Tidak ada elemen XML');
  return akar.anak.first;
}
