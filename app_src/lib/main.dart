import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'cache_foto.dart';
import 'gudang.dart';
import 'halaman_antrean.dart';
import 'halaman_pengaturan.dart';
import 'halaman_peta.dart';
import 'tautan.dart';
import 'titik_server.dart';
import 'daftar_ruas.dart';
import 'halaman_survei.dart';
import 'layanan.dart';
import 'penyimpanan_lokal.dart';
import 'pengunggah.dart';
import 'perekam.dart';
import 'filter_titik.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final gudang = Gudang();
  await gudang.muat();
  final daftarRuas = DaftarRuas(gudang);
  await daftarRuas.muat();
  final titikServer = TitikServer(gudang);
  await titikServer.muat();
  // Layanan v0.10. Tiap pemuatan dibungkus agar satu berkas rusak tidak menghalangi aplikasi terbuka.
  final keterangan = StoreKeterangan();
  final impor = StoreImpor();
  final perekam = Perekam(gudang);
  final cacheFoto = CacheFoto(gudang);
  try {
    await keterangan.muat();
  } catch (_) {}
  try {
    await impor.muat();
  } catch (_) {}
  try {
    await perekam.muat();
  } catch (_) {}
  try {
    await cacheFoto.muat();
  } catch (_) {}
  final layanan = Layanan(
      keterangan: keterangan,
      impor: impor,
      perekam: perekam,
      cacheFoto: cacheFoto,
      filterPeta: StatusFilter(FilterTitik.bulanIni(DateTime.now())));
  runApp(SurveiJalanApp(
      gudang: gudang,
      pengunggah: Pengunggah(gudang),
      daftarRuas: daftarRuas,
      titikServer: titikServer,
      layanan: layanan));
}

class SurveiJalanApp extends StatelessWidget {
  final Gudang gudang;
  final Pengunggah pengunggah;
  final DaftarRuas daftarRuas;
  final TitikServer titikServer;
  final Layanan layanan;
  const SurveiJalanApp(
      {super.key,
      required this.gudang,
      required this.pengunggah,
      required this.daftarRuas,
      required this.titikServer,
      required this.layanan});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'InfraSPECT',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF5D50CC)),
        home: Beranda(
            gudang: gudang, pengunggah: pengunggah, daftarRuas: daftarRuas, titikServer: titikServer, layanan: layanan),
      );
}

class Beranda extends StatefulWidget {
  final Gudang gudang;
  final Pengunggah pengunggah;
  final DaftarRuas daftarRuas;
  final TitikServer titikServer;
  final Layanan layanan;
  const Beranda(
      {super.key,
      required this.gudang,
      required this.pengunggah,
      required this.daftarRuas,
      required this.titikServer,
      required this.layanan});

  @override
  State<Beranda> createState() => _BerandaState();
}

class _BerandaState extends State<Beranda> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _timer;
  final ValueNotifier<String?> _fotoMasuk = ValueNotifier<String?>(null);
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
    setState(() => _tab = 2);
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
            'Mulai versi 0.7, foto survei juga disalin ke album "InfraSPECT" di galeri HP sebagai cadangan Anda. '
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
    // Tidak ada WebView yang disembunyikan di bawah tab lain (itu penyebab layar blank di v0.8).
    Widget halaman;
    switch (_tab) {
      case 0:
        halaman = HalamanSurvei(gudang: widget.gudang, daftarRuas: widget.daftarRuas);
        break;
      case 1:
        halaman = HalamanAntrean(gudang: widget.gudang, pengunggah: widget.pengunggah, daftarRuas: widget.daftarRuas);
        break;
      case 2:
        halaman = HalamanPeta(
            gudang: widget.gudang,
            daftarRuas: widget.daftarRuas,
            titikServer: widget.titikServer,
            fotoMasuk: _fotoMasuk,
            layanan: widget.layanan);
        break;
      default:
        halaman = HalamanPengaturan(
            gudang: widget.gudang,
            daftarRuas: widget.daftarRuas,
            titikServer: widget.titikServer,
            layanan: widget.layanan);
        break;
    }
    return Scaffold(
      body: KeyedSubtree(key: ValueKey('tab$_tab'), child: halaman),
      // Saat survei dalam posisi lanskap, bilah navigasi disembunyikan agar pratinjau lega.
      bottomNavigationBar: (_tab == 0 && MediaQuery.of(context).orientation == Orientation.landscape)
          ? null
          : NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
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
