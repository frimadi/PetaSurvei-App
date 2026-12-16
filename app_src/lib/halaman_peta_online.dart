import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'gudang.dart';
import 'tautan.dart';

/// Peta online: website survei di dalam aplikasi (butuh internet). Dibuka sebagai halaman terpisah dari
/// tab Peta dan dibuang saat ditutup (WebView yang disembunyikan di bawah tab lain membuat layar blank).
/// [fotoAwal] membuka website langsung pada foto yang dimaksud.
class HalamanPetaOnline extends StatefulWidget {
  final Gudang gudang;
  final String? fotoAwal;
  const HalamanPetaOnline({super.key, required this.gudang, this.fotoAwal});

  @override
  State<HalamanPetaOnline> createState() => _HalamanPetaOnlineState();
}

class _HalamanPetaOnlineState extends State<HalamanPetaOnline> {
  late final WebViewController _c;
  bool _memuat = true;
  bool _galat = false;

  String get _dasar => dasarWebsite(widget.gudang.baca('website', alamatWebsiteBawaan));

  String _alamatAwal() {
    final id = widget.fotoAwal;
    return id == null ? _dasar : tautanFoto(_dasar, id, segarkan: true);
  }

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('Aplikasi', onMessageReceived: _dariWeb)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: _izinkan,
        onPageStarted: (_) {
          if (mounted) setState(() {
            _memuat = true;
            _galat = false;
          });
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _memuat = false);
        },
        onWebResourceError: (e) {
          if (e.isForMainFrame != false && mounted) {
            setState(() {
              _galat = true;
              _memuat = false;
            });
          }
        },
      ))
      ..loadRequest(Uri.parse(_alamatAwal()));
  }

  NavigationDecision _izinkan(NavigationRequest r) {
    final u = Uri.tryParse(r.url);
    if (u == null) return NavigationDecision.prevent;
    if (!r.isMainFrame) return NavigationDecision.navigate;
    if (u.scheme == 'about' || u.scheme == 'data' || u.scheme == 'blob') return NavigationDecision.navigate;
    if (u.host == Uri.parse(_dasar).host) return NavigationDecision.navigate;
    _luar(u); // Google Maps, Drive, dll dibuka di aplikasi lain
    return NavigationDecision.prevent;
  }

  Future<void> _luar(Uri u) async {
    try {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  /// Pesan dari website (saluran JavaScript "Aplikasi").
  void _dariWeb(JavaScriptMessage m) {
    try {
      final j = jsonDecode(m.message) as Map<String, dynamic>;
      if (j['aksi'] == 'bagikan') {
        Share.share(j['teks'] as String);
      } else if (j['aksi'] == 'buka') {
        _luar(Uri.parse(j['url'] as String));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Peta online'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
            onPressed: () => _c.reload(),
          ),
          IconButton(
            tooltip: 'Buka di browser',
            icon: const Icon(Icons.open_in_browser),
            onPressed: () => _luar(Uri.parse(_dasar)),
          ),
        ],
      ),
      body: Stack(children: [
        WebViewWidget(controller: _c),
        if (_memuat) const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator()),
        if (_galat)
          Positioned.fill(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.wifi_off, size: 48, color: Colors.black45),
                const SizedBox(height: 12),
                const Text('Peta survei butuh internet.', style: TextStyle(fontSize: 16)),
                const SizedBox(height: 6),
                const Text(
                    'Tanpa sinyal, gunakan tab Peta (data tersimpan di HP) dan tombol Rute di detail titik.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => _c.loadRequest(Uri.parse(_alamatAwal())), child: const Text('Coba lagi')),
              ]),
            ),
          ),
      ]),
    );
  }
}
