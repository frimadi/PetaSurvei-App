// [FITUR: Inti aplikasi]  Kumpulan layanan v0.10 yang dibuat sekali di main dan dibagikan ke halaman.
import 'cache_foto.dart';
import 'penyimpanan_lokal.dart';
import 'perekam.dart';

class Layanan {
  final StoreKeterangan keterangan;
  final StoreImpor impor;
  final Perekam perekam;
  final CacheFoto cacheFoto;
  const Layanan({required this.keterangan, required this.impor, required this.perekam, required this.cacheFoto});
}
