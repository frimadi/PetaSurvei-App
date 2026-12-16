// [FITUR: Tracking trase (layar)]  Daftar trase rekaman: lihat di peta, ubah nama, ekspor, hapus.
import 'package:flutter/material.dart';
import 'gudang.dart';
import 'lembar_ekspor.dart';
import 'perekam.dart';
import 'trase.dart';

class HalamanTrase extends StatelessWidget {
  final Perekam perekam;
  final void Function(Trase) onLihat;
  const HalamanTrase({super.key, required this.perekam, required this.onLihat});

  Future<void> _ubahNama(BuildContext context, Trase t) async {
    final k = TextEditingController(text: t.nama);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nama trase'),
        content: TextField(controller: k, autofocus: true, decoration: const InputDecoration(border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true) await perekam.ubahNama(t, k.text);
  }

  Future<void> _hapus(BuildContext context, Trase t) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus trase?'),
        content: Text('"${t.nama}" dihapus dari HP.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ya == true) await perekam.hapus(t);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trase rekaman'),
        actions: [
          AnimatedBuilder(
            animation: perekam,
            builder: (context, _) => IconButton(
              tooltip: 'Ekspor semua trase',
              icon: const Icon(Icons.ios_share),
              onPressed: perekam.selesai.isEmpty
                  ? null
                  : () => lembarEkspor(context, titik: const [], keterangan: const [], trase: perekam.selesai, judul: 'Ekspor trase'),
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: perekam,
        builder: (context, _) {
          if (perekam.selesai.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Belum ada trase tersimpan.\nMulai rekam dari tombol di peta.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54),
                ),
              ),
            );
          }
          return ListView(children: [
            for (final t in perekam.selesai)
              ListTile(
                leading: const Icon(Icons.timeline, color: Color(0xFFE53935)),
                title: Text(t.nama),
                subtitle: Text('${teksJarak2(t.jarakM)} · ${teksDurasi(t.durasi)} · ${t.titik.length} titik\n${formatWaktu(t.mulai)}'),
                isThreeLine: true,
                onTap: () {
                  Navigator.pop(context);
                  onLihat(t);
                },
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'nama') _ubahNama(context, t);
                    if (v == 'ekspor') lembarEkspor(context, titik: const [], keterangan: const [], trase: [t], judul: 'Ekspor trase');
                    if (v == 'hapus') _hapus(context, t);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'nama', child: Text('Ubah nama')),
                    PopupMenuItem(value: 'ekspor', child: Text('Ekspor')),
                    PopupMenuItem(value: 'hapus', child: Text('Hapus')),
                  ],
                ),
              ),
          ]);
        },
      ),
    );
  }
}

/// Jarak dengan satu desimal untuk km.
String teksJarak2(double m) => m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(2)} km';
