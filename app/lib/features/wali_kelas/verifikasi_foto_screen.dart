import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/network/api_client.dart';
import '../../core/security/security_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/smpn_widgets.dart';
import '../../models/pengajuan_model.dart';
import '../auth/change_password_screen.dart';

class VerifikasiFotoScreen extends ConsumerStatefulWidget {
  final String headerTitle;
  final String headerSubtitle;
  final bool showBottomLogout;
  final bool showHeaderThemeSwitcher;
  final bool showHeaderLogo;

  const VerifikasiFotoScreen({
    super.key,
    this.headerTitle = 'Pengajuan foto',
    this.headerSubtitle = 'Antrean pemeriksaan',
    this.showBottomLogout = false,
    this.showHeaderThemeSwitcher = true,
    this.showHeaderLogo = true,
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
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pendingItems = _items.where((e) => e.status == 'PENDING').toList();
    final historyItems = _items.where((e) => e.status != 'PENDING').toList();

    return Column(
      children: [
        FigmaPageHeader(
          title: widget.headerTitle,
          subtitle: widget.headerSubtitle,
          showBrandLogo: widget.showHeaderLogo,
          showThemeSwitcher: widget.showHeaderThemeSwitcher,
        ),
        Expanded(
          child: RefreshIndicator(
            color: p.primary,
            onRefresh: _load,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_loading)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 64),
                            child: Center(
                              child: CircularProgressIndicator(color: p.primary),
                            ),
                          )
                        else if (_error != null)
                          SmpnCard(
                            color: p.errorContainer,
                            borderColor: p.error.withValues(alpha: 0.35),
                            child: Text(_error!, style: TextStyle(color: p.onErrorContainer)),
                          )
                        else if (pendingItems.isEmpty) ...[
                          const SizedBox(height: 20),
                          SmpnCard(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: p.successContainer,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.task_alt_rounded,
                                    size: 28,
                                    color: p.onSuccessContainer,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'Antrean sudah diperiksa',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w400,
                                    color: p.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Keputusan disimpan dalam riwayat.',
                                  style: TextStyle(fontSize: 13.5, color: p.onSurfaceVariant),
                                ),
                                const SizedBox(height: 18),
                                SecondaryActionButton(
                                  label: 'Muat ulang antrean',
                                  icon: Icons.refresh_rounded,
                                  height: 44,
                                  onPressed: _load,
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Antrean pemeriksaan',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w400,
                                    color: p.onSurface,
                                  ),
                                ),
                              ),
                              StatusPill.fromStatus(
                                'PENDING',
                                labelOverride: '${pendingItems.length} menunggu',
                                showDot: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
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
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.namaSiswa,
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                          color: p.onSurface,
                                        ),
                                      ),
                                    ),
                                    StatusPill.brand(item.namaKelas),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Diterima pukul ${formatJamMenit(item.waktuPengajuan)} WIB',
                                  style: AppTheme.monoStyle(context, fontSize: 12),
                                ),
                                const SizedBox(height: 14),
                                PrimaryActionButton(
                                  label: 'Periksa pengajuan',
                                  icon: Icons.visibility_outlined,
                                  height: 46,
                                  glow: false,
                                  onPressed: () => _openDetailScreen(item),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Pengajuan menunggu dicatat terpisah dari rekap kehadiran kelas.',
                        style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant, height: 1.45),
                      ),
                    ),
                  ),
                ],
                if (!_loading && historyItems.isNotEmpty) ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Sudah diputuskan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: p.onSurface,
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
                            radius: AppRadius.md,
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
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: p.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${formatTanggalSingkat(item.tanggal)} • ${formatJamMenit(item.waktuPengajuan)} WIB',
                                        style: AppTheme.monoStyle(context, fontSize: 11.5),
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
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SecondaryActionButton(
                            label: 'Ubah kata sandi',
                            icon: Icons.lock_reset_rounded,
                            onPressed: () => showChangePasswordDialog(context),
                          ),
                          const SizedBox(height: 10),
                          SecondaryActionButton(
                            label: 'Keluar',
                            icon: Icons.logout_rounded,
                            isDestructive: true,
                            onPressed: () => ref.read(authProvider.notifier).logout(),
                          ),
                        ],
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
        showAppSnackBar(context, e.toString(), isError: true);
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
    final p = context.palette;
    final detail = widget.detail;
    final isPending = detail.status == 'PENDING';

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                    Container(
                      height: 215,
                      decoration: BoxDecoration(
                        color: p.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: p.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (detail.fotoSignedUrl != null &&
                              SecurityUtils.isSafeExternalUrl(detail.fotoSignedUrl!))
                            Image.network(
                              detail.fotoSignedUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _photoPlaceholder(p),
                            )
                          else
                            _photoPlaceholder(p),
                          Positioned(
                            top: 12,
                            left: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(AppRadius.full),
                              ),
                              child: const Text(
                                'Foto siswa',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            detail.namaSiswa,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                              color: p.onSurface,
                            ),
                          ),
                        ),
                        StatusPill.fromStatus(detail.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Diterima ${formatJamMenit(detail.waktuPengajuan)} WIB',
                      style: AppTheme.monoStyle(context, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    SmpnCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alasan siswa',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: p.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            detail.alasan,
                            style: TextStyle(
                              fontSize: 14,
                              color: p.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                          if (detail.catatanKeputusan != null && !isPending) ...[
                            const SizedBox(height: 14),
                            Divider(color: p.outlineVariant.withValues(alpha: 0.5)),
                            const SizedBox(height: 10),
                            Text(
                              'Catatan keputusan',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: p.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              detail.catatanKeputusan!,
                              style: TextStyle(fontSize: 13.5, color: p.onSurface),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (isPending) ...[
                      const SizedBox(height: 24),
                      PrimaryActionButton(
                        label: 'Setujui pengajuan',
                        icon: Icons.check_circle_outline_rounded,
                        loading: _processing,
                        onPressed: _approve,
                      ),
                      const SizedBox(height: 10),
                      SecondaryActionButton(
                        label: 'Tolak pengajuan',
                        icon: Icons.cancel_outlined,
                        isDestructive: true,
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

  Widget _photoPlaceholder(AppPalette p) {
    return Container(
      color: p.surfaceContainerHigh,
      alignment: Alignment.center,
      child: Icon(
        Icons.person_rounded,
        size: 92,
        color: p.onSurfaceVariant.withValues(alpha: 0.4),
      ),
    );
  }
}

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
    final p = context.palette;

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                      Text(
                        'Alasan penolakan',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w400,
                          color: p.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Alasan wajib diisi dan akan ditampilkan pada riwayat siswa.',
                        style: TextStyle(fontSize: 13.5, color: p.onSurfaceVariant, height: 1.45),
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
                          style: TextStyle(color: p.error, fontSize: 13),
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
    final p = context.palette;
    final resultText = approved
        ? '${AppTheme.statusLabel(absensiStatus ?? 'HADIR')} pada ${jamAbsen ?? '-'} WIB.'
        : 'Alasan: $rejectionReason';

    return MobileFrameWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                      StatusPill.fromStatus(approved ? 'APPROVED' : 'REJECTED'),
                      const SizedBox(height: 16),
                      Text(
                        'Hasil pemeriksaan',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w400,
                          color: p.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$reviewerName • ${formatTanggalBulan(tanggal)}',
                        style: TextStyle(fontSize: 13.5, color: p.onSurfaceVariant),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        resultText,
                        style: TextStyle(
                          fontSize: 14,
                          color: p.onSurface,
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
