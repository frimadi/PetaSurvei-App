// [FITUR: Titik keterangan (layar)]  Formulir tambah/ubah, rincian, dan daftar titik keterangan.
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'gudang.dart';
import 'keterangan.dart';
import 'penyimpanan_lokal.dart';
import 'tautan.dart';

List<String> jenisSemua(Gudang g) {
  final tambahan = g.baca('jenis_ket').split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  return [...jenisKeteranganBawaan, ...tambahan.where((e) => !jenisKeteranganBawaan.contains(e))];
}

/// Formulir titik keterangan. [ubah] null berarti titik baru di (lat, lon).
Future<void> formKeterangan(
  BuildContext context, {
  required StoreKeterangan store,
  required Gudang gudang,
  required double lat,
  required double lon,
  Keterangan? ubah,
}) async {
  final nama = TextEditingController(text: ubah?.nama ?? '');
  final catatan = TextEditingController(text: ubah?.catatan ?? '');
  final jenisBaru = TextEditingController();
  var jenis = ubah?.jenis ?? jenisKeteranganBawaan.first;
  var daftarJenis = jenisSemua(gudang);
  if (!daftarJenis.contains(jenis)) daftarJenis = [...daftarJenis, jenis];
  var tambahJenis = false;
  final simpan = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setD) => AlertDialog(
        title: Text(ubah == null ? 'Titik keterangan baru' : 'Ubah titik keterangan'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${lat.toStringAsFixed(6)}, ${lon.toStringAsFixed(6)}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
            const SizedBox(height: 8),
            TextField(controller: nama, decoration: const InputDecoration(labelText: 'Nama (opsional)', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            DropdownButton<String>(
              isExpanded: true,
              value: tambahJenis ? '__baru' : jenis,
              items: [
                for (final j in daftarJenis) DropdownMenuItem(value: j, child: Text(j)),
                const DropdownMenuItem(value: '__baru', child: Text('+ Jenis baru…')),
              ],
              onChanged: (v) {
                if (v == null) return;
                setD(() {
                  if (v == '__baru') {
                    tambahJenis = true;
                  } else {
                    tambahJenis = false;
                    jenis = v;
                  }
                });
              },
            ),
            if (tambahJenis)
              TextField(controller: jenisBaru, decoration: const InputDecoration(labelText: 'Nama jenis baru', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(
              controller: catatan,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Catatan (opsional)', border: OutlineInputBorder()),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
        ],
      ),
    ),
  );
  if (simpan != true) return;
  var j = jenis;
  if (tambahJenis && jenisBaru.text.trim().isNotEmpty) {
    j = jenisBaru.text.trim();
    final lama = gudang.baca('jenis_ket');
    await gudang.tulis('jenis_ket', lama.isEmpty ? j : '$lama\n$j');
  }
  if (ubah == null) {
    await store.tambah(nama: nama.text.trim(), jenis: j, catatan: catatan.text.trim(), lat: lat, lon: lon);
  } else {
    ubah.nama = nama.text.trim();
    ubah.jenis = j;
    ubah.catatan = catatan.text.trim();
    await store.perbarui();
  }
}

/// Rincian satu titik keterangan: ubah, hapus, bagikan, buka di Maps.
Future<void> lembarKeterangan(
  BuildContext context, {
  required Keterangan k,
  required StoreKeterangan store,
  required Gudang gudang,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(k.nama.isEmpty ? k.jenis : k.nama, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('${k.jenis} · ${formatWaktu(k.waktu)}'),
          if (k.catatan.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(k.catatan)),
          const SizedBox(height: 4),
          Text('${k.lat.toStringAsFixed(6)}, ${k.lon.toStringAsFixed(6)}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(c);
                formKeterangan(context, store: store, gudang: gudang, lat: k.lat, lon: k.lon, ubah: k);
              },
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Ubah'),
            ),
            OutlinedButton.icon(
              onPressed: () => Share.share('${k.nama.isEmpty ? k.jenis : k.nama} (${k.jenis})\n${urlMaps(k.lat, k.lon)}'),
              icon: const Icon(Icons.share),
              label: const Text('Bagikan'),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final ya = await showDialog<bool>(
                  context: c,
                  builder: (d) => AlertDialog(
                    title: const Text('Hapus titik keterangan?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Batal')),
                      FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Hapus')),
                    ],
                  ),
                );
                if (ya == true) {
                  await store.hapus(k);
                  if (c.mounted) Navigator.pop(c);
                }
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus'),
            ),
          ]),
        ]),
      ),
    ),
  );
}

/// Daftar semua titik keterangan.
class HalamanDaftarKeterangan extends StatelessWidget {
  final StoreKeterangan store;
  final Gudang gudang;
  final void Function(Keterangan) onLihat;
  const HalamanDaftarKeterangan({super.key, required this.store, required this.gudang, required this.onLihat});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Titik keterangan')),
      body: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          if (store.daftar.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada titik keterangan.\nTahan lama di peta untuk menambah satu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54),
                ),
              ),
            );
          }
          return ListView(children: [
            for (final k in store.daftar)
              ListTile(
                leading: const Icon(Icons.place, color: Color(0xFF8E24AA)),
                title: Text(k.nama.isEmpty ? k.jenis : k.nama),
                subtitle: Text('${k.jenis} · ${formatWaktu(k.waktu)}'),
                onTap: () {
                  Navigator.pop(context);
                  onLihat(k);
                },
              ),
          ]);
        },
      ),
    );
  }
}
