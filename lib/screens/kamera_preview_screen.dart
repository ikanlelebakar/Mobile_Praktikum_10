import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';

/// Layar pratinjau kamera langsung menggunakan package [camera].
class KameraPreviewScreen extends StatefulWidget {
  const KameraPreviewScreen({super.key});

  @override
  State<KameraPreviewScreen> createState() => _KameraPreviewScreenState();
}

class _KameraPreviewScreenState extends State<KameraPreviewScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  CameraDescription? _kameraAktif;
  StatusIzin? _statusIzin;
  String? _pesanError;
  bool _sedangInisialisasi = true;
  bool _sedangMengambil = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _inisialisasiKamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      _controller = null;
      controller.dispose();
    } else if (state == AppLifecycleState.resumed && _kameraAktif != null) {
      _siapkanController(_kameraAktif!);
    }
  }

  Future<void> _inisialisasiKamera() async {
    setState(() {
      _sedangInisialisasi = true;
      _pesanError = null;
    });

    final status = await mintaIzinKamera();
    if (!mounted) return;

    if (status != StatusIzin.diizinkan) {
      setState(() {
        _statusIzin = status;
        _sedangInisialisasi = false;
      });
      return;
    }

    setState(() => _statusIzin = status);

    try {
      final daftarKamera = await availableCameras();
      if (!mounted) return;

      if (daftarKamera.isEmpty) {
        setState(() {
          _pesanError = 'Tidak ada kamera yang tersedia pada perangkat ini.';
          _sedangInisialisasi = false;
        });
        return;
      }

      final kameraBelakang = daftarKamera.where(
        (kamera) => kamera.lensDirection == CameraLensDirection.back,
      );
      _kameraAktif = kameraBelakang.isNotEmpty
          ? kameraBelakang.first
          : daftarKamera.first;

      await _siapkanController(_kameraAktif!);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError = 'Gagal membuka kamera: ${e.description ?? e.code}';
        _sedangInisialisasi = false;
      });
    }
  }

  Future<void> _siapkanController(CameraDescription kamera) async {
    final controllerBaru = CameraController(
      kamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    final controllerLama = _controller;
    _controller = controllerBaru;
    await controllerLama?.dispose();

    try {
      await controllerBaru.initialize();
      if (!mounted) return;
      setState(() {
        _sedangInisialisasi = false;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError = 'Gagal menginisialisasi kamera: ${e.description ?? e.code}';
        _sedangInisialisasi = false;
      });
    }
  }

  Future<void> _ambilFoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _sedangMengambil ||
        controller.value.isTakingPicture) {
      return;
    }

    setState(() => _sedangMengambil = true);
    try {
      final XFile hasil = await controller.takePicture();
      if (!mounted) return;
      context.read<DokumentasiProvider>().tambahFoto(
        FotoDokumentasi.dariPath(hasil.path),
      );
      Navigator.of(context).pop(true);
    } on CameraException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: ${e.description ?? e.code}'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sedangMengambil = false);
      }
    }
  }

  Widget _bangunPesanIzin() {
    final ditolakPermanen = _statusIzin == StatusIzin.ditolakPermanen;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.no_photography_outlined, size: 64),
            const SizedBox(height: 16),
            Text(
              ditolakPermanen
                  ? 'Izin kamera ditolak permanen. '
                        'Aktifkan izin kamera melalui Pengaturan aplikasi.'
                  : 'Izin kamera ditolak. '
                        'Aplikasi memerlukan izin kamera untuk pratinjau langsung.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: ditolakPermanen
                  ? () async {
                      await bukaPengaturanAplikasi();
                    }
                  : _inisialisasiKamera,
              child: Text(ditolakPermanen ? 'Buka Pengaturan' : 'Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final siapTampil =
        !_sedangInisialisasi &&
        _statusIzin == StatusIzin.diizinkan &&
        _pesanError == null &&
        controller != null &&
        controller.value.isInitialized;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kamera Langsung'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: _sedangInisialisasi
          ? const Center(child: CircularProgressIndicator())
          : _statusIzin != StatusIzin.diizinkan
          ? _bangunPesanIzin()
          : _pesanError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, size: 64),
                    const SizedBox(height: 16),
                    Text(_pesanError!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _inisialisasiKamera,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            )
          : Center(child: CameraPreview(controller!)),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: siapTampil
          ? FloatingActionButton.large(
              onPressed: _sedangMengambil ? null : _ambilFoto,
              tooltip: 'Ambil foto',
              child: _sedangMengambil
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.camera_alt),
            )
          : null,
    );
  }
}
