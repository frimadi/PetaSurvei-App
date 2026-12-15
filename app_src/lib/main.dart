import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'gudang.dart';
import 'halaman_antrean.dart';
import 'halaman_pengaturan.dart';
import 'halaman_peta.dart';
import 'tautan.dart';
import 'daftar_ruas.dart';
import 'halaman_survei.dart';
import 'pengunggah.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final gudang = Gudang();
  await gudang.muat();
  final daftarRuas = DaftarRuas(gudang);
  await daftarRuas.muat();
  runApp(SurveiJalanApp(gudang: gudang, pengunggah: Pengunggah(gudang), daftarRuas: daftarRuas));
}

class SurveiJalanApp extends StatelessWidget {
  final Gudang gudang;
  final Pengunggah pengunggah;
  final DaftarRuas daftarRuas;
  const SurveiJalanApp({super.key, required this.gudang, required this.pengunggah, required this.daftarRuas});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Survei Jalan',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF2F6F6A)),
        home: Beranda(gudang: gudang, pengunggah: pengunggah, daftarRuas: daftarRuas),
      );
}

class Beranda extends StatefulWidget {
  final Gudang gudang;
  final Pengunggah pengunggah;
  final DaftarRuas daftarRuas;
  const Beranda({super.key, required this.gudang, required this.pengunggah, required this.daftarRuas});

  @override
  State<Beranda> createState() => _BerandaState();
}

class _BerandaState extends State<Beranda> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _timer;
  final ValueNotifier<String?> _fotoMasuk = ValueNotifier<String?>(null);
  bool _petaDibuka = false; // WebView baru dibuat saat tab Peta pertama kali dibuka
  StreamSubscription<Uri>? _langganan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.gudang.addListener(_cek);
    // Coba ulang berkala selama aplikasi terbuka (foto gagal/belum terkirim).
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => widget.pengunggah.kirimSemua());
    widget.pengunggah.kirimSemua();
    widget.daftarRuas.perbaruiOtomatis();
    WidgetsBinding.instance.addPostFrameCallback((_) => _infoGaleri());
    // Tautan surveijalan://foto/ID (dari tombol "Buka di aplikasi" di website).
    final al = AppLinks();
    al.getInitialLink().then(_tautanMasuk).catchError((_) {});
    _langganan = al.uriLinkStream.listen(_tautanMasuk, onError: (_) {});
  }

  void _tautanMasuk(Uri? u) {
    final id = idFotoDariTautan(u);
    if (id == null || !mounted) return;
    setState(() {
      _petaDibuka = true;
      _tab = 2;
    });
    _fotoMasuk.value = id;
  }

  /// Pemberitahuan sekali: foto disalin ke galeri HP.
  Future<void> _infoGaleri() async {
    final g = widget.gudang;
    if (g.baca('infoGaleri') == '1' || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Salinan foto di galeri'),
        content: const Text(
            'Mulai versi 0.7, foto survei juga disalin ke album "Survei Jalan" di galeri HP sebagai cadangan Anda. '
            'Bila Google Foto aktif di HP ini, foto dapat ikut tercadang ke akun Google di HP tersebut.\n\n'
            'Anda bisa mematikannya di Pengaturan > Simpan juga ke galeri.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Mengerti'))],
      ),
    );
    await g.tulis('infoGaleri', '1');
  }

  // Foto baru (status menunggu) langsung dikirim.
  void _cek() {
    if (widget.gudang.daftar.any((t) => t.status == 'menunggu' || (t.ubahTertunda && t.galat.isEmpty))) {
      widget.pengunggah.kirimSemua();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.pengunggah.kirimSemua();
      widget.daftarRuas.perbaruiOtomatis();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _langganan?.cancel();
    _fotoMasuk.dispose();
    widget.gudang.removeListener(_cek);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Halaman dibangun ulang saat berpindah tab, sehingga kamera dan GPS mati saat tidak dipakai.
    // Tab Peta (WebView) dipertahankan agar tidak memuat ulang tiap kali berpindah.
    Widget? halaman;
    switch (_tab) {
      case 0:
        halaman = HalamanSurvei(gudang: widget.gudang, daftarRuas: widget.daftarRuas);
        break;
      case 1:
        halaman = HalamanAntrean(gudang: widget.gudang, pengunggah: widget.pengunggah, daftarRuas: widget.daftarRuas);
        break;
      case 3:
        halaman = HalamanPengaturan(gudang: widget.gudang, daftarRuas: widget.daftarRuas);
        break;
    }
    return Scaffold(
      body: Stack(children: [
        if (_petaDibuka)
          Offstage(
            offstage: _tab != 2,
            child: TickerMode(
              enabled: _tab == 2,
              child: HalamanPeta(key: const ValueKey('peta'), gudang: widget.gudang, fotoMasuk: _fotoMasuk),
            ),
          ),
        if (halaman != null) Positioned.fill(child: KeyedSubtree(key: ValueKey('tab$_tab'), child: halaman)),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() {
          _tab = i;
          if (i == 2) _petaDibuka = true;
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.camera_alt_outlined), label: 'Survei'),
          NavigationDestination(icon: Icon(Icons.photo_library_outlined), label: 'Antrean'),
          NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Peta'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Pengaturan'),
        ],
      ),
    );
  }
}
