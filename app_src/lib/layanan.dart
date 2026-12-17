// [FITUR: Inti aplikasi]  Kumpulan layanan v0.11 yang dibuat sekali di main dan dibagikan ke halaman.
import 'cache_foto.dart';
import 'penyimpanan_lokal.dart';
import 'perekam.dart';
import 'filter_titik.dart';

class Layanan {
  final StoreKeterangan keterangan;
  final StoreImpor impor;
  final Perekam perekam;
  final CacheFoto cacheFoto;
  final StatusFilter filterPeta; // filter foto di peta, bertahan selama aplikasi terbuka
  const Layanan({required this.keterangan, required this.impor, required this.perekam, required this.cacheFoto, required this.filterPeta});
}
