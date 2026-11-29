import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';
import '../../models/absensi_model.dart';

class RiwayatScreen extends StatefulWidget {
  final VoidCallback? onGoHome;

  const RiwayatScreen({super.key, this.onGoHome});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  List<RiwayatAbsensiItem> _items = [];
  bool _loading = true;
  String? _error;
  late String _selectedMonth;
  late List<String> _monthOptions;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _monthOptions = List.generate(6, (idx) {
      final dt = DateTime(now.year, now.month - idx, 1);
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
    });
    _selectedMonth = _monthOptions.first;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await ApiClient.instance.get(
        '/absensi/riwayat',
        query: {'bulan': _selectedMonth},
      ) as List<dynamic>;
      if (mounted) {
        setState(() {
          _items = raw
              .map((e) => RiwayatAbsensiItem.fromJson(e as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _effectiveBadgeStatus(RiwayatAbsensiItem item) {
    if (item.status == 'BELUM_ABSEN' && item.fotoStatus == 'PENDING') {
      return 'PENDING';
    }
    if (item.status == 'BELUM_ABSEN' && item.fotoStatus == 'REJECTED') {
      return 'REJECTED';
    }
    return item.status;
  }

  String _subtitleForItem(RiwayatAbsensiItem item) {
    if (item.status == 'BELUM_ABSEN' && item.fotoStatus == 'PENDING') {
      return 'Foto alternatif • dikirim ${formatJamMenit(item.fotoWaktuPengajuan)}';
    }
    if (item.fotoStatus == 'REJECTED' && item.status != 'HADIR' && item.status != 'TELAT') {
      return 'Foto alternatif • ditolak ${formatJamMenit(item.fotoWaktuKeputusan)} WIB';
    }
    if (item.metode == 'FOTO_ALTERNATIF') {
      return 'Foto alternatif • ${formatJamMenit(item.jamAbsen)} WIB';
    }
    if (item.metode == 'GPS') {
      return 'GPS • ${formatJamMenit(item.jamAbsen)} WIB';
    }
    if (item.status == 'SAKIT' || item.status == 'IZIN') {
      return '${AppTheme.statusLabel(item.status)} • disetujui wali kelas';
    }
    return item.metode ?? 'Catatan sekolah';
  }

  Future<void> _openDetail(RiwayatAbsensiItem item) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _RiwayatDetailScreen(item: item),
      ),
    );
    if (result == true && widget.onGoHome != null) {
      widget.onGoHome!();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FigmaPageHeader(
          title: 'Riwayat absensi',
          subtitle: 'Data kehadiran Anda',
          onBack: widget.onGoHome,
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppTheme.emeraldPrimary,
            onRefresh: _load,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Pemilih bulan sesuai 11 Riwayat.png
                        DropdownButtonFormField<String>(
                          value: _selectedMonth,
                          decoration: const InputDecoration(),
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.textPrimary),
                          items: _monthOptions
                              .map(
                                (m) => DropdownMenuItem<String>(
                                  value: m,
                                  child: Text(
                                    formatBulanTahun(m),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null && v != _selectedMonth) {
                              setState(() => _selectedMonth = v);
                              _load();
                            }
                          },
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Riwayat terbaru',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: CircularProgressIndicator(color: AppTheme.emeraldPrimary),
                            ),
                          )
                        else if (_error != null) ...[
                          const SizedBox(height: 12),
                          SmpnCard(
                            color: AppTheme.roseSoft,
                            borderColor: AppTheme.roseSoft,
                            child: Text(_error!, style: const TextStyle(color: AppTheme.roseText)),
                          ),
                        ] else if (_items.isEmpty) ...[
                          const SizedBox(height: 12),
                          const SmpnCard(
                            child: Text(
                              'Belum ada riwayat absensi pada bulan ini.',
                              style: TextStyle(color: AppTheme.textMuted),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (!_loading && _error == null && _items.isNotEmpty) ...[
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.builder(
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        final badgeStatus = _effectiveBadgeStatus(item);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SmpnCard(
                            padding: const EdgeInsets.all(16),
                            onTap: () => _openDetail(item),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      formatTanggalSingkat(item.tanggal),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    StatusPill.fromStatus(badgeStatus),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _subtitleForItem(item),
                                  style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Lihat detail  →',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.emeraldPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SliverPadding(
                    padding: EdgeInsets.fromLTRB(20, 6, 20, 24),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Pengajuan menunggu belum dihitung hadir.',
                        style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Layar Detail sesuai 08 Menunggu keputusan.png, 09 Foto disetujui.png, 10 Foto ditolak.png
class _RiwayatDetailScreen extends StatelessWidget {
  final RiwayatAbsensiItem item;

  const _RiwayatDetailScreen({required this.item});

  @override
  Widget build(BuildContext context) {
    final isPendingFoto = item.status == 'BELUM_ABSEN' && item.fotoStatus == 'PENDING';
    final isRejectedFoto =
        item.fotoStatus == 'REJECTED' && item.status != 'HADIR' && item.status != 'TELAT';

    if (isPendingFoto) {
      return MobileFrameWrapper(
        child: Scaffold(
          backgroundColor: AppTheme.pageBg,
          body: SafeArea(
            child: Column(
              children: [
                FigmaPageHeader(
                  title: 'Status pengajuan',
                  subtitle: formatTanggalLengkapStr(item.tanggal),
                  onBack: () => Navigator.of(context).pop(false),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                    children: [
                      Center(
                        child: Container(
                          width: 88,
                          height: 88,
                          decoration: const BoxDecoration(
                            color: AppTheme.amberSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.access_time_rounded,
                            color: AppTheme.amberText,
                            size: 38,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Center(
                        child: Text(
                          'Menunggu persetujuan',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'Pengajuan sudah terkirim. Admin/guru akan memeriksa foto dan alasan Anda.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 22),
                      SmpnCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const StatusPill(
                              label: 'MENUNGGU',
                              bg: AppTheme.amberSoft,
                              fg: AppTheme.amberText,
                            ),
                            const SizedBox(height: 14),
                            _kv('Metode', 'Foto alternatif'),
                            const SizedBox(height: 10),
                            _kv('Dikirim', '${formatJamMenit(item.fotoWaktuPengajuan)} WIB'),
                            const SizedBox(height: 10),
                            _kv('Kehadiran', 'Belum disahkan'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.mutedSurface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          'Tidak perlu mengirim ulang.\nHasil keputusan akan muncul di riwayat.',
                          style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 22),
                      PrimaryActionButton(
                        label: 'Kembali ke riwayat',
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (isRejectedFoto) {
      return MobileFrameWrapper(
        child: Scaffold(
          backgroundColor: AppTheme.pageBg,
          body: SafeArea(
            child: Column(
              children: [
                FigmaPageHeader(
                  title: 'Status pengajuan',
                  subtitle: 'Absensi harian',
                  onBack: () => Navigator.of(context).pop(false),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                    children: [
                      Center(
                        child: Container(
                          width: 88,
                          height: 88,
                          decoration: const BoxDecoration(
                            color: AppTheme.roseSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: Text(
                              '!',
                              style: TextStyle(
                                color: AppTheme.roseText,
                                fontSize: 36,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Center(
                        child: Text(
                          'Pengajuan ditolak',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          'Pengajuan ini belum menjadi kehadiran.\nPeriksa alasan dari petugas di bawah.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SmpnCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const StatusPill(
                              label: 'DITOLAK',
                              bg: AppTheme.roseSoft,
                              fg: AppTheme.roseText,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              item.fotoCatatanKeputusan ?? 'Pengajuan ditolak oleh pemeriksa.',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Diperiksa ${item.fotoPemeriksa ?? 'Admin/Wali Kelas'} • ${formatJamMenit(item.fotoWaktuKeputusan)} WIB',
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 24),
                      PrimaryActionButton(
                        label: 'Ajukan ulang foto',
                        onPressed: () => context.push('/siswa/foto'),
                      ),
                      const SizedBox(height: 10),
                      SecondaryActionButton(
                        label: 'Laporkan kendala',
                        onPressed: () => context.push('/siswa/kendala'),
                      ),
                      const SizedBox(height: 10),
                      const Center(
                        child: Text(
                          'Pengajuan ulang tersedia selama batas waktu berlaku.',
                          style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // 09 Foto disetujui / Detail kehadiran tercatat
    final isSuccessStatus = item.status == 'HADIR' || item.status == 'TELAT';
    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: AppTheme.pageBg,
        body: SafeArea(
          child: Column(
            children: [
              FigmaPageHeader(
                title: 'Detail kehadiran',
                subtitle: 'Absensi harian',
                onBack: () => Navigator.of(context).pop(false),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                  children: [
                    Center(
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          color: isSuccessStatus ? AppTheme.sageSoft : AppTheme.statusBgColor(item.status),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isSuccessStatus ? Icons.check_rounded : Icons.info_outline_rounded,
                          color: AppTheme.statusColor(item.status),
                          size: 38,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: Text(
                        isSuccessStatus ? 'Kehadiran tercatat' : 'Ringkasan status',
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        item.metode == 'FOTO_ALTERNATIF'
                            ? 'Pengajuan foto Anda telah disetujui oleh guru yang bertugas.'
                            : 'Data kehadiran tercatat otomatis pada server sekolah.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.45),
                      ),
                    ),
                    const SizedBox(height: 22),
                    SmpnCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusPill.fromStatus(item.status, uppercase: true),
                          const SizedBox(height: 16),
                          _kv('Tanggal', formatTanggalSingkat(item.tanggal)),
                          const SizedBox(height: 10),
                          _kv(
                            'Metode',
                            item.metode == 'FOTO_ALTERNATIF'
                                ? 'Foto alternatif'
                                : (item.metode ?? '-'),
                          ),
                          if (item.jamAbsen != null) ...[
                            const SizedBox(height: 10),
                            _kv('Jam absen', '${formatJamMenit(item.jamAbsen)} WIB'),
                          ],
                          if (item.fotoWaktuKeputusan != null) ...[
                            const SizedBox(height: 10),
                            _kv('Disetujui', '${formatJamMenit(item.fotoWaktuKeputusan)} WIB'),
                          ],
                          if (item.fotoPemeriksa != null) ...[
                            const SizedBox(height: 10),
                            _kv('Pemeriksa', item.fotoPemeriksa!),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (item.metode == 'FOTO_ALTERNATIF')
                      const Text(
                        'Jam absen mengikuti waktu pengajuan diterima, bukan waktu persetujuan.',
                        style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted, height: 1.45),
                      ),
                    const SizedBox(height: 22),
                    PrimaryActionButton(
                      label: 'Kembali ke beranda',
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kv(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.textMuted)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
