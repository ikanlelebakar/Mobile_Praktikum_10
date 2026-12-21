import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';
import '../widgets/empty_state.dart';
import '../widgets/foto_card.dart';
import 'detail_foto_screen.dart';
import 'kamera_preview_screen.dart';

/// Pilihan pengurutan galeri foto.
enum UrutanGaleri { terbaru, terlama, judulAZ, judulZA }

/// Layar utama: galeri foto dokumentasi lapangan.
class GaleriScreen extends StatefulWidget {
  const GaleriScreen({super.key});

  @override
  State<GaleriScreen> createState() => _GaleriScreenState();
}

class _GaleriScreenState extends State<GaleriScreen> {
  final Set<String> _terpilih = {};
  final TextEditingController _pencarianController = TextEditingController();
  String _kataKunci = '';
  UrutanGaleri _urutan = UrutanGaleri.terbaru;

  bool get _modeSeleksi => _terpilih.isNotEmpty;

  @override
  void dispose() {
    _pencarianController.dispose();
    super.dispose();
  }

  List<FotoDokumentasi> _filterDanUrutkan(List<FotoDokumentasi> sumber) {
    final query = _kataKunci.trim().toLowerCase();
    final salinan = sumber
        .where(
          (foto) => query.isEmpty || foto.judul.toLowerCase().contains(query),
        )
        .toList();

    salinan.sort((a, b) {
      switch (_urutan) {
        case UrutanGaleri.terbaru:
          return b.waktuAmbil.compareTo(a.waktuAmbil);
        case UrutanGaleri.terlama:
          return a.waktuAmbil.compareTo(b.waktuAmbil);
        case UrutanGaleri.judulAZ:
          return a.judul.toLowerCase().compareTo(b.judul.toLowerCase());
        case UrutanGaleri.judulZA:
          return b.judul.toLowerCase().compareTo(a.judul.toLowerCase());
      }
    });

    return salinan;
  }

  String _labelUrutan(UrutanGaleri urutan) {
    switch (urutan) {
      case UrutanGaleri.terbaru:
        return 'Terbaru';
      case UrutanGaleri.terlama:
        return 'Terlama';
      case UrutanGaleri.judulAZ:
        return 'Judul A–Z';
      case UrutanGaleri.judulZA:
        return 'Judul Z–A';
    }
  }

  void _mulaiSeleksi(String id) {
    setState(() {
      _terpilih.add(id);
    });
  }

  void _alihSeleksi(String id) {
    setState(() {
      if (!_terpilih.remove(id)) {
        _terpilih.add(id);
      }
    });
  }

  void _batalSeleksi() {
    setState(() {
      _terpilih.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DokumentasiProvider>();
    final sedangMemuat = provider.sedangMemuat;
    return Scaffold(
      appBar: AppBar(
        leading: _modeSeleksi
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Batal seleksi',
                onPressed: _batalSeleksi,
              )
            : null,
        title: Text(
          _modeSeleksi
              ? '${_terpilih.length} terpilih'
              : 'Dokumentasi Lapangan',
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: _modeSeleksi
            ? [
                if (_terpilih.length == 1)
                  IconButton(
                    icon: const Icon(Icons.edit),
                    tooltip: 'Ubah Judul',
                    onPressed: () {
                      final idTerpilih = _terpilih.first;
                      final cocok = provider.daftarFoto.where(
                        (f) => f.id == idTerpilih,
                      );
                      if (cocok.isEmpty) return;
                      _batalSeleksi();
                      _tampilkanDialogUbahJudul(context, cocok.first);
                    },
                  ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  tooltip: 'Hapus terpilih',
                  onPressed: () => _hapusTerpilih(context, provider),
                ),
              ]
            : [
                PopupMenuButton<UrutanGaleri>(
                  icon: const Icon(Icons.sort),
                  tooltip: 'Urutkan foto',
                  initialValue: _urutan,
                  onSelected: (pilihan) {
                    setState(() => _urutan = pilihan);
                  },
                  itemBuilder: (context) => UrutanGaleri.values
                      .map(
                        (opsi) => CheckedPopupMenuItem<UrutanGaleri>(
                          value: opsi,
                          checked: _urutan == opsi,
                          child: Text(_labelUrutan(opsi)),
                        ),
                      )
                      .toList(),
                ),
              ],
      ),
      body: Consumer<DokumentasiProvider>(
        builder: (context, provider, child) {
          if (provider.kosong) return const EmptyState();
          final daftarTampil = _filterDanUrutkan(provider.daftarFoto);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _pencarianController,
                  decoration: InputDecoration(
                    hintText: 'Cari foto berdasarkan judul...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _kataKunci.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _pencarianController.clear();
                              setState(() => _kataKunci = '');
                            },
                          )
                        : null,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (nilai) {
                    setState(() => _kataKunci = nilai);
                  },
                ),
              ),
              Expanded(
                child: daftarTampil.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Tidak ada foto yang cocok dengan pencarian.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 0.85,
                            ),
                        itemCount: daftarTampil.length,
                        itemBuilder: (context, indeks) {
                          final foto = daftarTampil[indeks];
                          return _itemGaleri(context, provider, foto);
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: _modeSeleksi
          ? null
          : FloatingActionButton(
              onPressed: sedangMemuat
                  ? null
                  : () => _tampilkanPilihanSumber(context),
              tooltip: 'Tambah foto',
              child: sedangMemuat
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.add_a_photo),
            ),
    );
  }

  Widget _itemGaleri(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) {
    final terpilih = _terpilih.contains(foto.id);
    return Dismissible(
      key: ValueKey(foto.id),
      direction: _modeSeleksi
          ? DismissDirection.none
          : DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) => _konfirmasiHapus(context, foto),
      onDismissed: (_) {
        provider.hapusFoto(foto.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Foto "${foto.judul}" dihapus')),
        );
      },
      child: FotoCard(
        foto: foto,
        terpilih: terpilih,
        modeSeleksi: _modeSeleksi,
        onTap: () {
          if (_modeSeleksi) {
            _alihSeleksi(foto.id);
          } else {
            _bukaDetail(context, foto);
          }
        },
        onLongPress: () => _mulaiSeleksi(foto.id),
      ),
    );
  }

  Future<void> _hapusTerpilih(
    BuildContext context,
    DokumentasiProvider provider,
  ) async {
    final jumlah = _terpilih.length;
    final yakin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto Terpilih'),
        content: Text('Hapus $jumlah foto terpilih dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (!(yakin ?? false) || !context.mounted) return;
    final ids = Set<String>.from(_terpilih);
    provider.hapusBanyak(ids);
    _batalSeleksi();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$jumlah foto dihapus')),
    );
  }

  void _bukaDetail(BuildContext context, FotoDokumentasi foto) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailFotoScreen(foto: foto, pathFoto: foto.pathFoto),
      ),
    );
  }

  Future<bool> _konfirmasiHapus(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto'),
        content: Text('Hapus foto "${foto.judul}" dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return hasil ?? false;
  }

  Future<void> _tampilkanDialogUbahJudul(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final controller = TextEditingController(text: foto.judul);
    String? pesanError;

    final judulBaru = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Ubah Judul Foto'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Judul foto',
              errorText: pesanError,
            ),
            onChanged: (_) {
              if (pesanError != null) {
                setDialogState(() => pesanError = null);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () {
                final hasil = controller.text.trim();
                if (hasil.isEmpty) {
                  setDialogState(() => pesanError = 'Judul tidak boleh kosong');
                  return;
                }
                Navigator.of(dialogContext).pop(hasil);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    controller.dispose();

    if (judulBaru == null || !context.mounted) return;
    context.read<DokumentasiProvider>().ubahJudul(foto.id, judulBaru);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Judul foto diubah menjadi "$judulBaru"')),
    );
  }

  void _tampilkanPilihanSumber(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Ambil dari Kamera'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera),
              title: const Text('Kamera Langsung (Live Preview)'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _bukaKameraLangsung(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _bukaKameraLangsung(BuildContext context) async {
    final berhasil = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const KameraPreviewScreen()),
    );
    if ((berhasil ?? false) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto dari kamera langsung ditambahkan')),
      );
    }
  }

  Future<void> _tambahFoto(
    BuildContext context, {
    required bool dariKamera,
  }) async {
    final status = dariKamera
        ? await mintaIzinKamera()
        : await mintaIzinGaleri();
    if (!context.mounted) return;
    if (status == StatusIzin.ditolak) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Izin ditolak. Aktifkan izin untuk melanjutkan.'),
        ),
      );
      return;
    }
    if (status == StatusIzin.ditolakPermanen) {
      await _tampilkanDialogPengaturan(context);
      return;
    }
    final provider = context.read<DokumentasiProvider>();
    if (dariKamera) {
      await provider.tambahDariKamera();
    } else {
      await provider.tambahDariGaleri();
    }
  }

  Future<void> _tampilkanDialogPengaturan(BuildContext context) async {
    final buka = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Izin Diperlukan'),
        content: const Text(
          'Izin kamera/galeri ditolak permanen. '
          'Aktifkan izin melalui Pengaturan aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Nanti'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );
    if (buka ?? false) await bukaPengaturanAplikasi();
  }
}
