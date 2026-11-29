import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';
import '../../models/pengajuan_model.dart';

class VerifikasiFotoScreen extends ConsumerStatefulWidget {
  final String headerTitle;
  final String headerSubtitle;
  final bool showBottomLogout;

  const VerifikasiFotoScreen({
    super.key,
    this.headerTitle = 'Pengajuan foto',
    this.headerSubtitle = 'Antrean pemeriksaan',
    this.showBottomLogout = false,
  });

  @override
  ConsumerState<VerifikasiFotoScreen> createState() => _VerifikasiFotoScreenState();
}

class _VerifikasiFotoScreenState extends ConsumerState<VerifikasiFotoScreen> {
  List<PengajuanFotoQueueItem> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await ApiClient.instance.get('/pengajuan-foto') as List<dynamic>;
      if (mounted) {
        setState(() {
          _items = raw
              .map((e) => PengajuanFotoQueueItem.fromJson(e as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openDetailScreen(PengajuanFotoQueueItem queueItem) async {
    try {
      final detailJson =
          await ApiClient.instance.get('/pengajuan-foto/${queueItem.id}') as Map<String, dynamic>;
      final detail = PengajuanFotoQueueItem.fromJson(detailJson);
      if (!mounted) return;

      final reviewerName = ref.read(authProvider).user?.nama ?? 'Pemeriksa';
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => _DetailPengajuanFotoScreen(
            detail: detail,
            reviewerName: reviewerName,
          ),
        ),
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingItems = _items.where((e) => e.status == 'PENDING').toList();
    final historyItems = _items.where((e) => e.status != 'PENDING').toList();

    return Column(
      children: [
        FigmaPageHeader(
          title: widget.headerTitle,
          subtitle: widget.headerSubtitle,
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppTheme.emeraldPrimary,
            onRefresh: _load,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 64),
                            child: Center(
                              child: CircularProgressIndicator(color: AppTheme.emeraldPrimary),
                            ),
                          )
                        else if (_error != null)
                          SmpnCard(
                            color: AppTheme.roseSoft,
                            borderColor: AppTheme.roseSoft,
                            child: Text(_error!, style: const TextStyle(color: AppTheme.roseText)),
                          )
                        else if (pendingItems.isEmpty) ...[
                          // Layar 07 Antrean selesai.png
                          const SizedBox(height: 24),
                          const Text(
                            'Antrean sudah diperiksa',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Keputusan disimpan dalam riwayat.',
                            style: TextStyle(fontSize: 14, color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 28),
                          SecondaryActionButton(
                            label: 'Muat ulang antrean',
                            onPressed: _load,
                          ),
                        ] else ...[
                          const Text(
                            'Antrean pemeriksaan',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: StatusPill(
                              label: '${pendingItems.length} menunggu',
                              bg: AppTheme.amberSoft,
                              fg: AppTheme.amberText,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ],
                    ),
                  ),
                ),
                if (!_loading && _error == null && pendingItems.isNotEmpty) ...[
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.builder(
                      itemCount: pendingItems.length,
                      itemBuilder: (context, index) {
                        final item = pendingItems[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: SmpnCard(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.namaSiswa,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'NIS ${item.nis} • ${item.namaKelas}',
                                  style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Diterima pukul ${formatJamMenit(item.waktuPengajuan)} WIB',
                                  style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                                ),
                                const SizedBox(height: 16),
                                PrimaryActionButton(
                                  label: 'Periksa pengajuan',
                                  height: 48,
                                  onPressed: () => _openDetailScreen(item),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SliverPadding(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Pengajuan menunggu dicatat terpisah dari rekap kehadiran kelas.',
                        style: TextStyle(fontSize: 13, color: AppTheme.textMuted, height: 1.45),
                      ),
                    ),
                  ),
                ],
                if (!_loading && historyItems.isNotEmpty) ...[
                  const SliverPadding(
                    padding: EdgeInsets.fromLTRB(20, 28, 20, 10),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Sudah diputuskan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList.builder(
                      itemCount: historyItems.length > 8 ? 8 : historyItems.length,
                      itemBuilder: (context, index) {
                        final item = historyItems[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SmpnCard(
                            padding: const EdgeInsets.all(14),
                            onTap: () => _openDetailScreen(item),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${item.namaSiswa} • ${item.namaKelas}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${formatTanggalSingkat(item.tanggal)} • ${formatJamMenit(item.waktuPengajuan)} WIB',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusPill.fromStatus(item.status),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                if (widget.showBottomLogout)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
                    sliver: SliverToBoxAdapter(
                      child: SecondaryActionButton(
                        label: 'Keluar',
                        onPressed: () => ref.read(authProvider.notifier).logout(),
                      ),
                    ),
                  )
                else
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Layar Wali Kelas • 03 Detail foto.png
class _DetailPengajuanFotoScreen extends StatefulWidget {
  final PengajuanFotoQueueItem detail;
  final String reviewerName;

  const _DetailPengajuanFotoScreen({
    required this.detail,
    required this.reviewerName,
  });

  @override
  State<_DetailPengajuanFotoScreen> createState() => _DetailPengajuanFotoScreenState();
}

class _DetailPengajuanFotoScreenState extends State<_DetailPengajuanFotoScreen> {
  bool _processing = false;

  Future<void> _approve() async {
    setState(() => _processing = true);
    try {
      final res = await ApiClient.instance.patch(
        '/pengajuan-foto/${widget.detail.id}/keputusan',
        data: {
          'keputusan': 'APPROVED',
          'catatanKeputusan': 'Disetujui sesuai foto wajah dan alasan.',
        },
      ) as Map<String, dynamic>;

      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => _HasilPemeriksaanScreen(
            approved: true,
            namaSiswa: widget.detail.namaSiswa,
            namaKelas: widget.detail.namaKelas,
            reviewerName: widget.reviewerName,
            tanggal: widget.detail.tanggal,
            jamAbsen: formatJamMenit(res['jamAbsen']?.toString()),
            absensiStatus: res['absensiStatus']?.toString() ?? 'HADIR',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        setState(() => _processing = false);
      }
    }
  }

  Future<void> _goReject() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _KonfirmasiPenolakanScreen(
          detail: widget.detail,
          reviewerName: widget.reviewerName,
        ),
      ),
    );
    if (mounted && context.mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final isPending = detail.status == 'PENDING';

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: AppTheme.pageBg,
        body: SafeArea(
          child: Column(
            children: [
              FigmaPageHeader(
                title: 'Periksa pengajuan',
                subtitle: 'Kelas ${detail.namaKelas} • ${detail.namaSiswa}',
                onBack: () => Navigator.of(context).pop(false),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    // Kartu Foto Privat (Signed URL atau placeholder jika demo path)
                    Container(
                      height: 215,
                      decoration: BoxDecoration(
                        color: AppTheme.mutedSurface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (detail.fotoSignedUrl != null && detail.fotoSignedUrl!.isNotEmpty)
                            Image.network(
                              detail.fotoSignedUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _photoPlaceholder(),
                            )
                          else
                            _photoPlaceholder(),
                          Positioned(
                            top: 12,
                            left: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Foto siswa',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      detail.namaSiswa,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'NIS ${detail.nis} • Diterima ${formatJamMenit(detail.waktuPengajuan)} WIB',
                      style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: StatusPill.fromStatus(detail.status),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Alasan siswa',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      detail.alasan,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.textMuted,
                        height: 1.45,
                      ),
                    ),
                    if (detail.catatanKeputusan != null && !isPending) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Catatan keputusan',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        detail.catatanKeputusan!,
                        style: const TextStyle(fontSize: 13.5, color: AppTheme.textPrimary),
                      ),
                    ],
                    if (isPending) ...[
                      const SizedBox(height: 28),
                      PrimaryActionButton(
                        label: 'Setujui pengajuan',
                        loading: _processing,
                        onPressed: _approve,
                      ),
                      const SizedBox(height: 10),
                      SecondaryActionButton(
                        label: 'Tolak pengajuan',
                        onPressed: _processing ? null : _goReject,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoPlaceholder() {
    return Container(
      color: AppTheme.mutedSurface,
      alignment: Alignment.center,
      child: Icon(
        Icons.person_rounded,
        size: 92,
        color: AppTheme.textMuted.withValues(alpha: 0.4),
      ),
    );
  }
}

/// Layar Wali Kelas • 04 Konfirmasi penolakan.png
class _KonfirmasiPenolakanScreen extends StatefulWidget {
  final PengajuanFotoQueueItem detail;
  final String reviewerName;

  const _KonfirmasiPenolakanScreen({
    required this.detail,
    required this.reviewerName,
  });

  @override
  State<_KonfirmasiPenolakanScreen> createState() => _KonfirmasiPenolakanScreenState();
}

class _KonfirmasiPenolakanScreenState extends State<_KonfirmasiPenolakanScreen> {
  final _reasonCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  Future<void> _confirmReject() async {
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Alasan penolakan wajib diisi.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ApiClient.instance.patch(
        '/pengajuan-foto/${widget.detail.id}/keputusan',
        data: {
          'keputusan': 'REJECTED',
          'catatanKeputusan': reason,
        },
      );

      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => _HasilPemeriksaanScreen(
            approved: false,
            namaSiswa: widget.detail.namaSiswa,
            namaKelas: widget.detail.namaKelas,
            reviewerName: widget.reviewerName,
            tanggal: widget.detail.tanggal,
            rejectionReason: reason,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _submitting = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: AppTheme.pageBg,
        body: SafeArea(
          child: Column(
            children: [
              FigmaPageHeader(
                title: 'Tolak pengajuan',
                subtitle: '${widget.detail.namaSiswa} • ${widget.detail.namaKelas}',
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Alasan penolakan',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Alasan wajib diisi dan akan ditampilkan pada riwayat siswa.',
                        style: TextStyle(fontSize: 13.5, color: AppTheme.textMuted, height: 1.45),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _reasonCtrl,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText:
                              'Foto wajah kurang jelas. Silakan ambil ulang dengan cahaya yang cukup.',
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(color: AppTheme.roseText, fontSize: 13),
                        ),
                      ],
                      const Spacer(),
                      PrimaryActionButton(
                        label: 'Konfirmasi penolakan',
                        loading: _submitting,
                        onPressed: _confirmReject,
                      ),
                      const SizedBox(height: 10),
                      SecondaryActionButton(
                        label: 'Batal',
                        onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Layar Wali Kelas • Disetujui.png & Ditolak.png
class _HasilPemeriksaanScreen extends StatelessWidget {
  final bool approved;
  final String namaSiswa;
  final String namaKelas;
  final String reviewerName;
  final String tanggal;
  final String? jamAbsen;
  final String? absensiStatus;
  final String? rejectionReason;

  const _HasilPemeriksaanScreen({
    required this.approved,
    required this.namaSiswa,
    required this.namaKelas,
    required this.reviewerName,
    required this.tanggal,
    this.jamAbsen,
    this.absensiStatus,
    this.rejectionReason,
  });

  @override
  Widget build(BuildContext context) {
    final resultText = approved
        ? '${AppTheme.statusLabel(absensiStatus ?? 'HADIR')} pada ${jamAbsen ?? '-'} WIB.'
        : 'Alasan: $rejectionReason';

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: AppTheme.pageBg,
        body: SafeArea(
          child: Column(
            children: [
              FigmaPageHeader(
                title: 'Keputusan tersimpan',
                subtitle: '$namaSiswa • $namaKelas',
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusPill(
                        label: approved ? 'Disetujui' : 'Ditolak',
                        bg: approved ? AppTheme.sageSoft : AppTheme.roseSoft,
                        fg: approved ? AppTheme.emeraldPrimary : AppTheme.roseText,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Hasil pemeriksaan',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '$reviewerName • ${formatTanggalBulan(tanggal)}',
                        style: const TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        resultText,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.textMuted,
                          height: 1.45,
                        ),
                      ),
                      const Spacer(),
                      PrimaryActionButton(
                        label: 'Kembali ke antrean',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
