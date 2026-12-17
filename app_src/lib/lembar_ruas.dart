// [FITUR: Ketuk trase SK]  Rincian ruas SK Jalan yang diketuk di peta.
import 'package:flutter/material.dart';
import 'atribut.dart';
import 'data_peta.dart';
import 'ketuk_garis.dart';

Future<void> lembarRuas(
  BuildContext context, {
  required Garis ruas,
  required AtributSk? atribut,
  required Set<String> tampil,
  required int jumlahFoto,
  required VoidCallback onZoom,
  required VoidCallback onFoto,
  required VoidCallback onAtur,
}) {
  final lengkap = atribut?.untuk(ruas.id) ?? const <String, String>{};
  final ada = lengkap.isNotEmpty;
  final peta = ada
      ? lengkap
      : <String, String>{
          'ID_GIS': ruas.id,
          'NAMA_JL': ruas.nama,
          'kecamatan': ruas.kec,
          'Desa_Kel': ruas.desa,
        };
  final baris = ada ? saringAtribut(peta, tampil) : saringAtribut(peta, null);
  final jenis = ruas.jenis == 'D' ? 'Desa' : 'Kabupaten';
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.8),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(ruas.nama.isEmpty ? '(tanpa nama)' : ruas.nama, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            Text('SK Jalan $jenis · ${ruas.id}', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 8),
            if (!ada)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('Atribut lengkap tidak ditemukan di HP.', style: TextStyle(color: Colors.black54, fontSize: 12)),
              ),
            if (baris.isEmpty) const Text('Tidak ada kolom yang dipilih.', style: TextStyle(color: Colors.black54)),
            for (final e in baris)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 110, child: Text(e.key, style: const TextStyle(color: Colors.black54))),
                  Expanded(child: Text(e.value)),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(width: 110, child: Text('Panjang (peta)', style: TextStyle(color: Colors.black54))),
                Expanded(child: Text(teksJarak(panjangGaris(ruas)))),
              ]),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 4, children: [
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(c);
                  onZoom();
                },
                icon: const Icon(Icons.zoom_in_map),
                label: const Text('Zoom ke ruas'),
              ),
              TextButton.icon(
                onPressed: jumlahFoto == 0
                    ? null
                    : () {
                        Navigator.pop(c);
                        onFoto();
                      },
                icon: const Icon(Icons.photo_library_outlined),
                label: Text('Foto di ruas ini ($jumlahFoto)'),
              ),
              if (ada)
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(c);
                    onAtur();
                  },
                  icon: const Icon(Icons.checklist),
                  label: const Text('Atur kolom'),
                ),
            ]),
          ]),
        ),
      ),
    ),
  );
}
