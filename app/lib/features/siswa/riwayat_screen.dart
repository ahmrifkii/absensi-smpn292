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
      return 'Foto alternatif • dikirim ${formatJamMenit(item.fotoWaktuPengajuan)} WIB';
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
    final p = context.palette;

    return Column(
      children: [
        FigmaPageHeader(
          title: 'Riwayat absensi',
          subtitle: 'Data kehadiran Anda',
          onBack: widget.onGoHome,
        ),
        Expanded(
          child: RefreshIndicator(
            color: p.primary,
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
                        DropdownButtonFormField<String>(
                          // ignore: deprecated_member_use
                          value: _selectedMonth,
                          decoration: const InputDecoration(),
                          icon: Icon(Icons.keyboard_arrow_down_rounded, color: p.onSurface),
                          items: _monthOptions
                              .map(
                                (m) => DropdownMenuItem<String>(
                                  value: m,
                                  child: Text(
                                    formatBulanTahun(m),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: p.onSurface,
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
                        const SizedBox(height: 18),
                        Text(
                          'Riwayat terbaru',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: p.onSurface,
                          ),
                        ),
                        if (_loading)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Center(
                              child: CircularProgressIndicator(color: p.primary),
                            ),
                          )
                        else if (_error != null) ...[
                          const SizedBox(height: 12),
                          SmpnCard(
                            color: p.errorContainer,
                            borderColor: p.error.withValues(alpha: 0.35),
                            child: Text(_error!, style: TextStyle(color: p.onErrorContainer)),
                          ),
                        ] else if (_items.isEmpty) ...[
                          const SizedBox(height: 12),
                          SmpnCard(
                            child: Text(
                              'Belum ada riwayat absensi pada bulan ini.',
                              style: TextStyle(color: p.onSurfaceVariant),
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
                            radius: AppRadius.md,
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
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: p.onSurface,
                                      ),
                                    ),
                                    StatusPill.fromStatus(badgeStatus, showDot: true),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _subtitleForItem(item),
                                  style: AppTheme.monoStyle(context, fontSize: 11.5),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Text(
                                      'Lihat detail',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: p.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(Icons.arrow_forward_rounded, size: 15, color: p.primary),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Pengajuan menunggu belum dihitung hadir.',
                        style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant),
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

class _RiwayatDetailScreen extends StatelessWidget {
  final RiwayatAbsensiItem item;

  const _RiwayatDetailScreen({required this.item});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isPendingFoto = item.status == 'BELUM_ABSEN' && item.fotoStatus == 'PENDING';
    final isRejectedFoto =
        item.fotoStatus == 'REJECTED' && item.status != 'HADIR' && item.status != 'TELAT';

    if (isPendingFoto) {
      return MobileFrameWrapper(
        child: Scaffold(
          backgroundColor: Colors.transparent,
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
                          decoration: BoxDecoration(
                            color: p.warningContainer,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.warning.withValues(alpha: 0.45)),
                          ),
                          child: Icon(
                            Icons.access_time_rounded,
                            color: p.onWarningContainer,
                            size: 38,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Text(
                          'Menunggu persetujuan',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w400,
                            color: p.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'Pengajuan sudah terkirim. Admin/guru akan memeriksa foto dan alasan Anda.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: p.onSurfaceVariant, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SmpnCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const StatusPill.fromStatus('PENDING', uppercase: true, showDot: true),
                            const SizedBox(height: 14),
                            _kv(context, 'Metode', 'Foto alternatif', isMono: false),
                            const SizedBox(height: 10),
                            _kv(context, 'Dikirim', '${formatJamMenit(item.fotoWaktuPengajuan)} WIB', isMono: true),
                            const SizedBox(height: 10),
                            _kv(context, 'Kehadiran', 'Belum disahkan', isMono: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Text(
                          'Tidak perlu mengirim ulang.\nHasil keputusan akan muncul di riwayat.',
                          style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 20),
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
          backgroundColor: Colors.transparent,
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
                          decoration: BoxDecoration(
                            color: p.errorContainer,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.error.withValues(alpha: 0.45)),
                          ),
                          child: Icon(
                            Icons.error_outline_rounded,
                            color: p.onErrorContainer,
                            size: 40,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Text(
                          'Pengajuan ditolak',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w400,
                            color: p.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'Pengajuan ini belum menjadi kehadiran.\nPeriksa alasan dari petugas di bawah.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: p.onSurfaceVariant, height: 1.45),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SmpnCard(
                        borderColor: p.error.withValues(alpha: 0.35),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const StatusPill.fromStatus('REJECTED', uppercase: true, showDot: true),
                            const SizedBox(height: 12),
                            Text(
                              item.fotoCatatanKeputusan ?? 'Pengajuan ditolak oleh pemeriksa.',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: p.onSurface,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Diperiksa ${item.fotoPemeriksa ?? 'Admin/Wali Kelas'} • ${formatJamMenit(item.fotoWaktuKeputusan)} WIB',
                        style: AppTheme.monoStyle(context, fontSize: 11.5),
                      ),
                      const SizedBox(height: 22),
                      PrimaryActionButton(
                        label: 'Ajukan ulang foto',
                        onPressed: () => context.push('/siswa/foto'),
                      ),
                      const SizedBox(height: 10),
                      SecondaryActionButton(
                        label: 'Laporkan kendala',
                        onPressed: () => context.push('/siswa/kendala'),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'Pengajuan ulang tersedia selama batas waktu berlaku.',
                          style: TextStyle(fontSize: 12, color: p.onSurfaceVariant),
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

    final isSuccessStatus = item.status == 'HADIR' || item.status == 'TELAT';
    final stStyle = AppTheme.statusStyle(context, item.status);
    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                          color: stStyle.bg,
                          shape: BoxShape.circle,
                          border: Border.all(color: stStyle.border),
                        ),
                        child: Icon(
                          isSuccessStatus ? Icons.check_rounded : Icons.info_outline_rounded,
                          color: stStyle.fg,
                          size: 38,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: Text(
                        isSuccessStatus ? 'Kehadiran tercatat' : 'Ringkasan status',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w400,
                          color: p.onSurface,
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
                        style: TextStyle(fontSize: 13, color: p.onSurfaceVariant, height: 1.45),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SmpnCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusPill.fromStatus(item.status, uppercase: true, showDot: true),
                          const SizedBox(height: 16),
                          _kv(context, 'Tanggal', formatTanggalSingkat(item.tanggal), isMono: false),
                          const SizedBox(height: 10),
                          _kv(
                            context,
                            'Metode',
                            item.metode == 'FOTO_ALTERNATIF'
                                ? 'Foto alternatif'
                                : (item.metode ?? '-'),
                            isMono: false,
                          ),
                          if (item.jamAbsen != null) ...[
                            const SizedBox(height: 10),
                            _kv(context, 'Jam absen', '${formatJamMenit(item.jamAbsen)} WIB', isMono: true),
                          ],
                          if (item.fotoWaktuKeputusan != null) ...[
                            const SizedBox(height: 10),
                            _kv(
                              context,
                              'Disetujui',
                              '${formatJamMenit(item.fotoWaktuKeputusan)} WIB',
                              isMono: true,
                            ),
                          ],
                          if (item.fotoPemeriksa != null) ...[
                            const SizedBox(height: 10),
                            _kv(context, 'Pemeriksa', item.fotoPemeriksa!, isMono: false),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (item.metode == 'FOTO_ALTERNATIF')
                      Text(
                        'Jam absen mengikuti waktu pengajuan diterima, bukan waktu persetujuan.',
                        style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant, height: 1.45),
                      ),
                    const SizedBox(height: 20),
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

  Widget _kv(BuildContext context, String label, String value, {bool isMono = false}) {
    final p = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: p.onSurfaceVariant)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: isMono
                ? AppTheme.monoStyle(
                    context,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: p.onSurface,
                  )
                : TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.onSurface,
                  ),
          ),
        ),
      ],
    );
  }
}
