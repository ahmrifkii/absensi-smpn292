import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/network/api_client.dart';
import '../../core/security/security_utils.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/school_map_tile_provider.dart';
import '../../core/widgets/smpn_widgets.dart';

class MasterDataScreen extends StatefulWidget {
  const MasterDataScreen({super.key});

  @override
  State<MasterDataScreen> createState() => _MasterDataScreenState();
}

class _MasterDataScreenState extends State<MasterDataScreen> {
  List<dynamic> _pengguna = [];
  List<dynamic> _kelas = [];
  List<dynamic> _siswa = [];
  List<dynamic> _hariLibur = [];
  List<dynamic> _auditLogs = [];
  Map<String, dynamic>? _config;
  String? _roleFilter;
  AccountSortBy _userSortBy = AccountSortBy.nama;
  bool _userSortAsc = true;
  SiswaSortBy _siswaSortBy = SiswaSortBy.nama;
  bool _siswaSortAsc = true;
  bool _loading = true;
  bool _satelliteMap = false;
  String? _error;

  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  final _radiusCtrl = TextEditingController();
  final _akurasiCtrl = TextEditingController();
  final _batasHadirCtrl = TextEditingController();
  final _batasAlpaCtrl = TextEditingController();
  final _batasPengajuanCtrl = TextEditingController();
  final _userSearchCtrl = TextEditingController();
  final _siswaSearchCtrl = TextEditingController();
  final _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiClient.instance.get('/master/pengguna'),
        ApiClient.instance.get('/master/kelas'),
        ApiClient.instance.get('/master/siswa'),
        ApiClient.instance.get('/master/hari-libur'),
        ApiClient.instance.get('/master/konfigurasi'),
        ApiClient.instance.get('/master/audit-log'),
      ]);
      final cfg = results[4] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _pengguna = results[0] as List<dynamic>;
          _kelas = results[1] as List<dynamic>;
          _siswa = results[2] as List<dynamic>;
          _hariLibur = results[3] as List<dynamic>;
          _config = cfg;
          _auditLogs = results[5] as List<dynamic>;
          _latCtrl.text = cfg['latSekolah'].toString();
          _lngCtrl.text = cfg['lngSekolah'].toString();
          _radiusCtrl.text = cfg['radiusMeter'].toString();
          _akurasiCtrl.text = cfg['ambangAkurasiGPS'].toString();
          _batasHadirCtrl.text = cfg['batasHadir'].toString();
          _batasAlpaCtrl.text = cfg['batasAlpa'].toString();
          _batasPengajuanCtrl.text = cfg['batasPengajuan'].toString();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addUserDialog() async {
    String role = 'SISWA';
    final namaCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    bool obscurePass = true;
    int? selectedKelasId =
        _kelas.isNotEmpty ? ((_kelas.first as Map<String, dynamic>)['id'] as num).toInt() : null;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Tambah akun stakeholder baru'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    // ignore: deprecated_member_use
                    value: role,
                    decoration: const InputDecoration(labelText: 'Peran (Role)'),
                    items: const [
                      DropdownMenuItem(value: 'SISWA', child: Text('Siswa / Murid')),
                      DropdownMenuItem(value: 'WALI_KELAS', child: Text('Wali Kelas')),
                      DropdownMenuItem(value: 'ADMIN', child: Text('Admin Verifikator')),
                      DropdownMenuItem(value: 'OPERATOR', child: Text('Operator Sekolah')),
                      DropdownMenuItem(value: 'KEPALA_SEKOLAH', child: Text('Kepala Sekolah')),
                      DropdownMenuItem(
                        value: 'WAKIL_KEPALA_SEKOLAH',
                        child: Text('Wakil Kepala Sekolah'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialog(() => role = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: namaCtrl,
                    decoration: const InputDecoration(labelText: 'Nama lengkap'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: userCtrl,
                    decoration: const InputDecoration(labelText: 'Username login'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: obscurePass,
                    decoration: InputDecoration(
                      labelText: 'Kata sandi sementara (min. 8, huruf + angka)',
                      helperText: 'Pengguna wajib menggantinya saat login pertama.',
                      suffixIcon: IconButton(
                        tooltip: obscurePass ? 'Tampilkan' : 'Sembunyikan',
                        onPressed: () => setDialog(() => obscurePass = !obscurePass),
                        icon: Icon(
                          obscurePass ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  if ((role == 'SISWA' || role == 'WALI_KELAS' || role == 'ADMIN') &&
                      _kelas.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int?>(
                      // ignore: deprecated_member_use
                      value: selectedKelasId,
                      decoration: InputDecoration(
                        labelText: role == 'ADMIN' ? 'Penugasan kelas awal' : 'Kelas',
                      ),
                      items: _kelas.map((k) {
                        final m = k as Map<String, dynamic>;
                        return DropdownMenuItem<int?>(
                          value: (m['id'] as num).toInt(),
                          child: Text(m['namaKelas'].toString()),
                        );
                      }).toList(),
                      onChanged: (v) => setDialog(() => selectedKelasId = v),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                final nama = namaCtrl.text.trim();
                final uname = userCtrl.text.trim().toLowerCase();
                final pass = passCtrl.text;
                if (nama.length < 2) {
                  if (mounted) {
                    showAppSnackBar(context, 'Nama lengkap minimal 2 karakter.', isError: true);
                  }
                  return;
                }
                if (uname.length < 3 || uname.contains(' ')) {
                  if (mounted) {
                    showAppSnackBar(
                      context,
                      'Username minimal 3 karakter dan tidak boleh mengandung spasi.',
                      isError: true,
                    );
                  }
                  return;
                }
                final passErr = SecurityUtils.validatePasswordStrength(pass);
                if (passErr != null) {
                  if (mounted) {
                    showAppSnackBar(context, passErr, isError: true);
                  }
                  return;
                }
                try {
                  await ApiClient.instance.post('/master/pengguna', data: {
                    'nama': nama,
                    'username': uname,
                    'password': pass,
                    'role': role,
                    if ((role == 'SISWA' || role == 'WALI_KELAS') && selectedKelasId != null)
                      'kelasId': selectedKelasId,
                    if (role == 'ADMIN' && selectedKelasId != null) 'kelasIds': [selectedKelasId],
                  });
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  await _loadAll();
                } catch (e) {
                  if (mounted) {
                    showAppSnackBar(context, e.toString(), isError: true);
                  }
                }
              },
              child: const Text('Simpan akun'),
            ),
          ],
        ),
      ),
    );
    namaCtrl.dispose();
    userCtrl.dispose();
    passCtrl.dispose();
  }

  Future<String?> _askReason(String title) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Alasan (wajib, tercatat di Audit Log)',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null || result.length < 3) return null;
    return result;
  }

  Future<void> _resetPassword(int penggunaId, String nama) async {
    final alasan = await _askReason('Reset kata sandi $nama');
    if (alasan == null) return;
    try {
      final res = await ApiClient.instance.post(
        '/master/pengguna/$penggunaId/reset-password',
        data: {'alasan': alasan},
      ) as Map<String, dynamic>;
      if (!mounted) return;
      final tempPassword = res['temporaryPassword']?.toString() ?? '';
      bool reveal = false;
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialog) => AlertDialog(
            title: const Text('Kata sandi sementara'),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Username: ${res['username']}'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: ctx.palette.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: ctx.palette.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            reveal ? tempPassword : '••••••••••••',
                            style: AppTheme.monoStyle(
                              ctx,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: ctx.palette.onSurface,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: reveal ? 'Sembunyikan' : 'Tampilkan',
                          onPressed: () => setDialog(() => reveal = !reveal),
                          icon: Icon(
                            reveal ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 18,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Salin',
                          onPressed: tempPassword.isEmpty
                              ? null
                              : () async {
                                  await Clipboard.setData(ClipboardData(text: tempPassword));
                                  if (mounted) {
                                    showAppSnackBar(context, 'Kata sandi sementara disalin.');
                                  }
                                },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Berikan sekarang. Kata sandi ini tidak ditampilkan lagi dan wajib diganti saat login.',
                    style: TextStyle(fontSize: 12.5, color: ctx.palette.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            actions: [
              FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Selesai')),
            ],
          ),
        ),
      );
      await _loadAll();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _setAktif(int penggunaId, String nama, bool aktif) async {
    final alasan = await _askReason(aktif ? 'Aktifkan akun $nama' : 'Nonaktifkan akun $nama');
    if (alasan == null) return;
    try {
      await ApiClient.instance.patch(
        '/master/pengguna/$penggunaId/status',
        data: {'isActive': aktif, 'alasan': alasan},
      );
      if (mounted) {
        showAppSnackBar(
          context,
          aktif ? 'Akun $nama diaktifkan.' : 'Akun $nama dinonaktifkan.',
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _editAkunDialog(Map<String, dynamic> u) async {
    final target = resolveAccountEditTarget(
      user: u,
      kelasList: _kelas,
      siswaList: _siswa,
    );
    final kelasMaps = _kelas.map((e) => Map<String, dynamic>.from(e as Map)).toList();

    final warnings = await showDialog<List<String>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => EditAkunDialog(
        target: target,
        kelasList: kelasMaps,
        onSubmit: (requests) async {
          final collectedWarnings = <String>[];
          for (final req in requests) {
            final dynamic res;
            if (req.method == 'PUT') {
              res = await ApiClient.instance.put(req.path, data: req.data);
            } else {
              res = await ApiClient.instance.patch(req.path, data: req.data);
            }
            if (res is Map) {
              final warning = res['peringatan']?.toString();
              if (warning != null && warning.isNotEmpty) {
                collectedWarnings.add(warning);
              }
            }
          }
          return collectedWarnings;
        },
      ),
    );

    if (warnings == null || !mounted) return;
    final msg = warnings.isNotEmpty
        ? 'Perubahan akun ${target.nama} disimpan. Peringatan: ${warnings.join(' ')}'
        : 'Perubahan akun ${target.nama} berhasil disimpan.';
    showAppSnackBar(context, msg);
    await _loadAll();
  }

  Future<void> _resetDevice(int siswaId, String nama) async {
    try {
      await ApiClient.instance.post('/master/siswa/$siswaId/reset-device');
      if (mounted) {
        showAppSnackBar(context, 'Device untuk $nama berhasil direset.');
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _pindahKelasDialog(int siswaId, String nama, int currentKelasId) async {
    final otherClasses = _kelas
        .map((e) => e as Map<String, dynamic>)
        .where((k) => (k['id'] as num).toInt() != currentKelasId)
        .toList();
    if (otherClasses.isEmpty) {
      showAppSnackBar(context, 'Tidak ada kelas tujuan lain.', isError: true);
      return;
    }

    int selectedKelasId = (otherClasses.first['id'] as num).toInt();
    final alasanCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text('Pindah kelas: $nama'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  // ignore: deprecated_member_use
                  value: selectedKelasId,
                  decoration: const InputDecoration(labelText: 'Kelas tujuan'),
                  items: otherClasses.map((k) {
                    return DropdownMenuItem<int>(
                      value: (k['id'] as num).toInt(),
                      child: Text(k['namaKelas'].toString()),
                    );
                  }).toList(),
                  onChanged: (v) {
                    if (v != null) setDialog(() => selectedKelasId = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: alasanCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Alasan (wajib, tercatat di Audit Log)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Pindahkan'),
            ),
          ],
        ),
      ),
    );
    final alasan = alasanCtrl.text.trim();
    alasanCtrl.dispose();
    if (confirmed != true) return;
    if (alasan.length < 3) {
      if (mounted) {
        showAppSnackBar(context, 'Alasan wajib diisi minimal 3 karakter.', isError: true);
      }
      return;
    }

    try {
      await ApiClient.instance.patch(
        '/master/siswa/$siswaId/kelas',
        data: {'kelasId': selectedKelasId, 'alasan': alasan},
      );
      if (mounted) {
        showAppSnackBar(context, 'Kelas siswa $nama berhasil diperbarui.');
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _tetapkanWaliDialog(int kelasId, String namaKelas, int? currentWaliId) async {
    final p = context.palette;
    final activeWali = _pengguna
        .map((e) => e as Map<String, dynamic>)
        .where((u) => u['role'] == 'WALI_KELAS' && u['isActive'] == true && u['waliKelasId'] != null)
        .toList();

    int? selectedWaliId = currentWaliId;
    final alasanCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text('Tetapkan wali kelas $namaKelas'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Jika wali yang dipilih sedang mengampu kelas lain, kelas lamanya akan dilepas otomatis.',
                  style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  // ignore: deprecated_member_use
                  value: selectedWaliId,
                  decoration: const InputDecoration(labelText: 'Wali kelas'),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Tanpa Wali Kelas (Lepas)'),
                    ),
                    ...activeWali.map((u) {
                      final wkId = (u['waliKelasId'] as num).toInt();
                      final curr = u['namaKelas']?.toString();
                      final label = curr != null ? '${u['nama']} (Saat ini: $curr)' : u['nama'].toString();
                      return DropdownMenuItem<int?>(
                        value: wkId,
                        child: Text(label, overflow: TextOverflow.ellipsis),
                      );
                    }),
                  ],
                  onChanged: (v) => setDialog(() => selectedWaliId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: alasanCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Alasan (wajib, tercatat di Audit Log)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Simpan wali'),
            ),
          ],
        ),
      ),
    );
    final alasan = alasanCtrl.text.trim();
    alasanCtrl.dispose();
    if (confirmed != true) return;
    if (alasan.length < 3) {
      if (mounted) {
        showAppSnackBar(context, 'Alasan wajib diisi minimal 3 karakter.', isError: true);
      }
      return;
    }

    try {
      final res = await ApiClient.instance.put(
        '/master/kelas/$kelasId/wali',
        data: {'waliKelasId': selectedWaliId, 'alasan': alasan},
      ) as Map<String, dynamic>;
      final peringatan = res['peringatan']?.toString();
      if (mounted) {
        showAppSnackBar(
          context,
          peringatan != null && peringatan.isNotEmpty
              ? 'Wali kelas $namaKelas diperbarui. Peringatan: $peringatan'
              : 'Wali kelas $namaKelas diperbarui.',
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _hapusAkunDialog(int penggunaId, String nama, String username) async {
    final p = context.palette;
    final confirmUserCtrl = TextEditingController();
    final alasanCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final match = confirmUserCtrl.text.trim().toLowerCase() == username.toLowerCase();
          final validAlasan = alasanCtrl.text.trim().length >= 3;
          return AlertDialog(
            title: Text(
              'Hapus akun $nama',
              style: TextStyle(color: p.error),
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tindakan ini tidak dapat dibatalkan. Nama dan username akan dianonimkan, '
                    'foto, koordinat GPS, dan notifikasi akun akan dihapus, sedangkan data absensi tetap disimpan (BR-18).',
                    style: TextStyle(fontSize: 13, color: p.onSurface),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmUserCtrl,
                    onChanged: (_) => setDialog(() {}),
                    decoration: InputDecoration(
                      labelText: 'Ketik ulang username "$username" untuk konfirmasi',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: alasanCtrl,
                    onChanged: (_) => setDialog(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Alasan (wajib, tercatat di Audit Log)',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: p.error,
                  foregroundColor: p.onError,
                ),
                onPressed: (match && validAlasan) ? () => Navigator.of(ctx).pop(true) : null,
                child: const Text('Hapus akun'),
              ),
            ],
          );
        },
      ),
    );
    final alasan = alasanCtrl.text.trim();
    confirmUserCtrl.dispose();
    alasanCtrl.dispose();
    if (confirmed != true) return;

    try {
      final res = await ApiClient.instance.post(
        '/master/pengguna/$penggunaId/hapus',
        data: {'alasan': alasan},
      ) as Map<String, dynamic>;
      final peringatan = res['peringatan']?.toString();
      if (mounted) {
        showAppSnackBar(
          context,
          peringatan != null && peringatan.isNotEmpty
              ? 'Akun dihapus (dianonimisasi). Peringatan: $peringatan'
              : 'Akun dihapus (dianonimisasi).',
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _useCurrentLocation() async {
    try {
      final loc = await LocationService.captureCurrentLocation();
      if (mounted) {
        setState(() {
          _latCtrl.text = loc.latitude.toStringAsFixed(6);
          _lngCtrl.text = loc.longitude.toStringAsFixed(6);
        });
        try {
          _mapController.move(LatLng(loc.latitude, loc.longitude), 17.5);
        } catch (_) {}
        showAppSnackBar(
          context,
          'Koordinat saat ini diisi (akurasi ±${loc.akurasi.toStringAsFixed(0)} m). Klik Simpan konfigurasi untuk menerapkan.',
        );
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _saveKonfigurasi() async {
    final validationErr = SecurityUtils.validateGeofenceConfig(
      lat: _latCtrl.text,
      lng: _lngCtrl.text,
      radius: _radiusCtrl.text,
      akurasi: _akurasiCtrl.text,
      batasHadir: _batasHadirCtrl.text,
      batasAlpa: _batasAlpaCtrl.text,
      batasPengajuan: _batasPengajuanCtrl.text,
    );
    if (validationErr != null) {
      if (mounted) {
        showAppSnackBar(context, validationErr, isError: true);
      }
      return;
    }

    try {
      await ApiClient.instance.put('/master/konfigurasi', data: {
        'latSekolah': double.parse(_latCtrl.text.trim()),
        'lngSekolah': double.parse(_lngCtrl.text.trim()),
        'radiusMeter': int.parse(_radiusCtrl.text.trim()),
        'ambangAkurasiGPS': double.parse(_akurasiCtrl.text.trim()),
        'batasHadir': _batasHadirCtrl.text.trim(),
        'batasAlpa': _batasAlpaCtrl.text.trim(),
        'batasPengajuan': _batasPengajuanCtrl.text.trim(),
      });
      if (mounted) {
        showAppSnackBar(context, 'Konfigurasi sekolah diperbarui.');
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  Future<void> _addHariLiburDialog() async {
    final tglCtrl = TextEditingController();
    final ketCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah hari libur'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tglCtrl,
                decoration: const InputDecoration(labelText: 'Tanggal (YYYY-MM-DD)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ketCtrl,
                decoration: const InputDecoration(labelText: 'Keterangan'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final tgl = tglCtrl.text.trim();
              final ket = ketCtrl.text.trim();
              if (!SecurityUtils.isValidIsoDate(tgl)) {
                if (mounted) {
                  showAppSnackBar(
                    context,
                    'Tanggal tidak valid. Gunakan format YYYY-MM-DD.',
                    isError: true,
                  );
                }
                return;
              }
              if (ket.length < 3) {
                if (mounted) {
                  showAppSnackBar(
                    context,
                    'Keterangan hari libur minimal 3 karakter.',
                    isError: true,
                  );
                }
                return;
              }
              try {
                await ApiClient.instance.post('/master/hari-libur', data: {
                  'tanggal': tgl,
                  'keterangan': ket,
                });
                if (ctx.mounted) Navigator.of(ctx).pop();
                await _loadAll();
              } catch (e) {
                if (mounted) {
                  showAppSnackBar(context, e.toString(), isError: true);
                }
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    tglCtrl.dispose();
    ketCtrl.dispose();
  }

  Future<void> _deleteHariLibur(int id, String tanggal, String keterangan) async {
    final p = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus hari libur?', style: TextStyle(color: p.error)),
        content: Text(
          'Hapus jadwal libur "$keterangan" (${formatTanggalBulan(tanggal)})? '
          'Tanggal ini akan kembali dihitung sebagai hari efektif sekolah.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: p.error,
              foregroundColor: p.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiClient.instance.delete('/master/hari-libur/$id');
      if (mounted) {
        showAppSnackBar(context, 'Hari libur berhasil dihapus.');
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _radiusCtrl.dispose();
    _akurasiCtrl.dispose();
    _batasHadirCtrl.dispose();
    _batasAlpaCtrl.dispose();
    _batasPengajuanCtrl.dispose();
    _userSearchCtrl.dispose();
    _siswaSearchCtrl.dispose();
    super.dispose();
  }

  Widget _buildGeofencePreviewMap() {
    final p = context.palette;
    final lat = double.tryParse(_latCtrl.text.trim()) ?? -6.1539;
    final lng = double.tryParse(_lngCtrl.text.trim()) ?? 106.7318;
    final radius = (double.tryParse(_radiusCtrl.text.trim()) ?? 70).clamp(10.0, 500.0);
    final center = LatLng(lat, lng);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ketuk peta untuk memindahkan titik pusat sekolah:',
          style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: SizedBox(
            height: 260,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 17.5,
                    onTap: (_, latLng) {
                      setState(() {
                        _latCtrl.text = latLng.latitude.toStringAsFixed(6);
                        _lngCtrl.text = latLng.longitude.toStringAsFixed(6);
                      });
                    },
                  ),
                  children: [
                    TileLayer(
                      key: ValueKey(_satelliteMap ? 'gmap-sat' : 'gmap-road'),
                      urlTemplate: _satelliteMap
                          ? 'https://mt{s}.google.com/vt/lyrs=y&hl=id&x={x}&y={y}&z={z}'
                          : 'https://mt{s}.google.com/vt/lyrs=m&hl=id&x={x}&y={y}&z={z}',
                      subdomains: const ['0', '1', '2', '3'],
                      userAgentPackageName: 'id.sch.smpn292.absensi',
                      tileProvider: WebSafeNetworkTileProvider(),
                      maxZoom: 20,
                    ),
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: center,
                          radius: radius,
                          useRadiusInMeter: true,
                          color: (_satelliteMap ? AppBrandColors.crestGold : AppBrandColors.crestNavy)
                              .withValues(alpha: 0.22),
                          borderColor:
                              _satelliteMap ? AppBrandColors.crestGold : AppBrandColors.crestNavy,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: center,
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.school_rounded,
                            color:
                                _satelliteMap ? AppBrandColors.crestGold : AppBrandColors.crestNavy,
                            size: 32,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Material(
                    color: p.surface.withValues(alpha: 0.92),
                    elevation: 2,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      onTap: () => setState(() => _satelliteMap = !_satelliteMap),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _satelliteMap ? Icons.map_rounded : Icons.satellite_alt_rounded,
                              size: 16,
                              color: p.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _satelliteMap ? 'Peta' : 'Satelit',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: p.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSortMenuButton({
    required Key key,
    required String tooltip,
    required bool hasActiveFilter,
    required VoidCallback onPressed,
  }) {
    final p = context.palette;
    return Material(
      color: hasActiveFilter
          ? p.primary.withValues(alpha: p.isDark ? 0.24 : 0.12)
          : p.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: hasActiveFilter ? p.primary.withValues(alpha: 0.6) : p.outlineVariant,
        ),
      ),
      child: SizedBox(
        width: 46,
        height: 46,
        child: IconButton(
          key: key,
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Badge(
            isLabelVisible: hasActiveFilter,
            backgroundColor: p.primary,
            smallSize: 8,
            child: Icon(
              Icons.more_vert_rounded,
              color: hasActiveFilter ? p.primary : p.onSurface,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryPill({
    required IconData icon,
    required String label,
    required bool highlighted,
    required VoidCallback onTap,
  }) {
    final p = context.palette;
    return Material(
      color: highlighted
          ? p.primary.withValues(alpha: p.isDark ? 0.22 : 0.10)
          : p.surfaceContainer,
      shape: StadiumBorder(
        side: BorderSide(
          color: highlighted ? p.primary.withValues(alpha: 0.45) : p.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: highlighted ? p.primary : p.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
                  color: highlighted ? p.primary : p.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAccountSortSheet() async {
    final counts = <String?, int>{null: _pengguna.length};
    for (final raw in _pengguna) {
      final role = (raw as Map<String, dynamic>)['role']?.toString();
      if (role != null) {
        counts[role] = (counts[role] ?? 0) + 1;
      }
    }

    final result = await _showResponsiveSortContainer<AccountSortFilterResult>(
      builder: (ctx) => AccountSortFilterPanel(
        initialRoleFilter: _roleFilter,
        initialSortBy: _userSortBy,
        initialAscending: _userSortAsc,
        roleCounts: counts,
        onApply: (value) => Navigator.of(ctx).pop(value),
        onClose: () => Navigator.of(ctx).pop(),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _roleFilter = result.roleFilter;
        _userSortBy = result.sortBy;
        _userSortAsc = result.ascending;
      });
    }
  }

  Future<void> _showSiswaSortSheet() async {
    final result = await _showResponsiveSortContainer<SiswaSortResult>(
      builder: (ctx) => SiswaSortPanel(
        initialSortBy: _siswaSortBy,
        initialAscending: _siswaSortAsc,
        onApply: (value) => Navigator.of(ctx).pop(value),
        onClose: () => Navigator.of(ctx).pop(),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _siswaSortBy = result.sortBy;
        _siswaSortAsc = result.ascending;
      });
    }
  }

  Future<T?> _showResponsiveSortContainer<T>({
    required WidgetBuilder builder,
  }) {
    final p = context.palette;
    final isMobile = MediaQuery.sizeOf(context).width < 700;
    if (isMobile) {
      return showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        backgroundColor: p.surfaceContainerHigh,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: builder(ctx),
          ),
        ),
      );
    }

    return showDialog<T>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: p.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
            child: builder(ctx),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: p.primary));
    }
    if (_error != null) {
      return Center(child: Text(_error!, style: TextStyle(color: p.error)));
    }

    final filteredUsers = filterAndSortAccounts(
      _pengguna,
      query: _userSearchCtrl.text,
      roleFilter: _roleFilter,
      sortBy: _userSortBy,
      ascending: _userSortAsc,
    );

    final filteredSiswa = filterAndSortSiswa(
      _siswa,
      query: _siswaSearchCtrl.text,
      sortBy: _siswaSortBy,
      ascending: _siswaSortAsc,
    );

    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final tabPadding = EdgeInsets.all(isCompact ? 16 : 24);
    final hasCustomUserFilter =
        _roleFilter != null || _userSortBy != AccountSortBy.nama || !_userSortAsc;
    final hasCustomSiswaSort = _siswaSortBy != SiswaSortBy.nama || !_siswaSortAsc;

    return DefaultTabController(
      length: 6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              indicatorColor: p.primary,
              indicatorWeight: 2.5,
              labelColor: p.primary,
              unselectedLabelColor: p.onSurfaceVariant,
              tabs: const [
                Tab(text: 'Kelola Akun'),
                Tab(text: 'Kelas & Wali'),
                Tab(text: 'Siswa & Device'),
                Tab(text: 'Hari Libur'),
                Tab(text: 'Konfigurasi'),
                Tab(text: 'Audit Log'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                // Tab 1: Kelola Akun Multi-Role
                Padding(
                  padding: tabPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Daftar akun seluruh stakeholder',
                              style: TextStyle(
                                fontSize: isCompact ? 16 : 18,
                                fontWeight: FontWeight.w400,
                                color: p.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: isCompact ? 148 : 175,
                            child: PrimaryActionButton(
                              label: 'Tambah akun',
                              icon: Icons.person_add_outlined,
                              height: 44,
                              onPressed: _addUserDialog,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _userSearchCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search_rounded),
                                suffixIcon: _userSearchCtrl.text.isNotEmpty
                                    ? IconButton(
                                        tooltip: 'Hapus pencarian',
                                        onPressed: () {
                                          _userSearchCtrl.clear();
                                          setState(() {});
                                        },
                                        icon: const Icon(Icons.close_rounded, size: 18),
                                      )
                                    : null,
                                hintText: 'Cari nama, username, atau kelas...',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildSortMenuButton(
                            key: const Key('account-sort-menu-btn'),
                            tooltip: 'Filter & Urutkan akun',
                            hasActiveFilter: hasCustomUserFilter,
                            onPressed: _showAccountSortSheet,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildSummaryPill(
                            icon: Icons.badge_outlined,
                            label:
                                'Role: ${accountRoleDisplayLabel(_roleFilter)} (${filteredUsers.length})',
                            highlighted: _roleFilter != null,
                            onTap: _showAccountSortSheet,
                          ),
                          _buildSummaryPill(
                            icon: _userSortAsc
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded,
                            label:
                                'Urut: ${accountSortByLabel(_userSortBy)} (${_userSortAsc ? 'A-Z' : 'Z-A'})',
                            highlighted: _userSortBy != AccountSortBy.nama || !_userSortAsc,
                            onTap: _showAccountSortSheet,
                          ),
                          if (hasCustomUserFilter)
                            ActionChip(
                              visualDensity: VisualDensity.compact,
                              avatar: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('Reset', style: TextStyle(fontSize: 12)),
                              onPressed: () => setState(() {
                                _roleFilter = null;
                                _userSortBy = AccountSortBy.nama;
                                _userSortAsc = true;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filteredUsers.length,
                          itemBuilder: (_, i) {
                            final u = filteredUsers[i];
                            final adminKelas = (u['adminKelas'] as List<dynamic>? ?? []).join(', ');
                            final namaKelas = u['namaKelas']?.toString();
                            final altInfo = namaKelas != null
                                ? 'Kelas $namaKelas'
                                : adminKelas.isNotEmpty
                                    ? 'Kelas: $adminKelas'
                                    : 'Akses sekolah';

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: SmpnCard(
                                radius: AppRadius.md,
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            u['nama'].toString(),
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 15,
                                              color: p.onSurface,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 2,
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                u['username'].toString(),
                                                style: AppTheme.monoStyle(context, fontSize: 11.5),
                                              ),
                                              Text(
                                                '• $altInfo${u['isActive'] == false ? ' • NONAKTIF' : ''}',
                                                style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusPill.brand(u['role'].toString()),
                                    PopupMenuButton<String>(
                                      tooltip: 'Aksi akun',
                                      onSelected: (v) {
                                        final id = (u['id'] as num).toInt();
                                        final nama = u['nama'].toString();
                                        final uname = u['username'].toString();
                                        if (v == 'edit') {
                                          _editAkunDialog(u);
                                        } else if (v == 'reset') {
                                          _resetPassword(id, nama);
                                        } else if (v == 'toggle') {
                                          _setAktif(id, nama, u['isActive'] != true);
                                        } else if (v == 'delete') {
                                          _hapusAkunDialog(id, nama, uname);
                                        }
                                      },
                                      itemBuilder: (_) => [
                                        PopupMenuItem<String>(
                                          value: 'edit',
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.edit_rounded, size: 18, color: p.primary),
                                              const SizedBox(width: 10),
                                              const Text('Edit akun'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem<String>(
                                          value: 'reset',
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.key_rounded, size: 18, color: p.onSurfaceVariant),
                                              const SizedBox(width: 10),
                                              const Text('Reset kata sandi'),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem<String>(
                                          value: 'toggle',
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                u['isActive'] == true
                                                    ? Icons.person_off_outlined
                                                    : Icons.person_outline_rounded,
                                                size: 18,
                                                color: p.onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                u['isActive'] == true ? 'Nonaktifkan akun' : 'Aktifkan akun',
                                              ),
                                            ],
                                          ),
                                        ),
                                        const PopupMenuDivider(),
                                        PopupMenuItem<String>(
                                          value: 'delete',
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.delete_outline_rounded, size: 18, color: p.error),
                                              const SizedBox(width: 10),
                                              Text(
                                                'Hapus akun',
                                                style: TextStyle(
                                                  color: p.error,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // Tab 2: Kelas & Penetapan Wali Kelas
                ListView.builder(
                  padding: const EdgeInsets.all(24),
                  itemCount: _kelas.length,
                  itemBuilder: (_, i) {
                    final k = _kelas[i] as Map<String, dynamic>;
                    final wali = k['waliKelas'] as Map<String, dynamic>?;
                    final kelasId = (k['id'] as num).toInt();
                    final namaKelas = k['namaKelas'].toString();
                    final currentWaliId = (wali?['id'] as num?)?.toInt();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SmpnCard(
                        radius: AppRadius.md,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Kelas $namaKelas',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                      color: p.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Wali: ${wali != null ? wali['nama'] : 'Belum ditetapkan'} • '
                                    '${k['jumlahSiswa'] ?? 0} siswa aktif',
                                    style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () => _tetapkanWaliDialog(kelasId, namaKelas, currentWaliId),
                              style: OutlinedButton.styleFrom(
                                shape: const StadiumBorder(),
                                minimumSize: const Size(0, 38),
                              ),
                              child: const Text('Tetapkan wali'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                // Tab 3: Siswa, Pindah Kelas & Reset Device
                Padding(
                  padding: tabPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _siswaSearchCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search_rounded),
                                suffixIcon: _siswaSearchCtrl.text.isNotEmpty
                                    ? IconButton(
                                        tooltip: 'Hapus pencarian',
                                        onPressed: () {
                                          _siswaSearchCtrl.clear();
                                          setState(() {});
                                        },
                                        icon: const Icon(Icons.close_rounded, size: 18),
                                      )
                                    : null,
                                hintText: 'Cari nama siswa atau kelas...',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildSortMenuButton(
                            key: const Key('siswa-sort-menu-btn'),
                            tooltip: 'Urutkan siswa',
                            hasActiveFilter: hasCustomSiswaSort,
                            onPressed: _showSiswaSortSheet,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildSummaryPill(
                            icon: Icons.groups_outlined,
                            label: 'Total: ${filteredSiswa.length} siswa',
                            highlighted: false,
                            onTap: _showSiswaSortSheet,
                          ),
                          _buildSummaryPill(
                            icon: _siswaSortAsc
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded,
                            label:
                                'Urut: ${siswaSortByLabel(_siswaSortBy)} (${_siswaSortAsc ? 'A-Z' : 'Z-A'})',
                            highlighted: hasCustomSiswaSort,
                            onTap: _showSiswaSortSheet,
                          ),
                          if (hasCustomSiswaSort)
                            ActionChip(
                              visualDensity: VisualDensity.compact,
                              avatar: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('Reset', style: TextStyle(fontSize: 12)),
                              onPressed: () => setState(() {
                                _siswaSortBy = SiswaSortBy.nama;
                                _siswaSortAsc = true;
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filteredSiswa.length,
                          itemBuilder: (_, i) {
                            final s = filteredSiswa[i];
                            final bound = s['deviceBound'] == true;
                            final isActive = s['isActive'] != false;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: SmpnCard(
                                radius: AppRadius.md,
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${s['nama']} (${s['namaKelas']})',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 15,
                                              color: p.onSurface,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Username: ${s['username']}${isActive ? '' : ' • NONAKTIF'}',
                                            style: AppTheme.monoStyle(context, fontSize: 11.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isActive)
                                      TextButton(
                                        onPressed: () => _pindahKelasDialog(
                                          (s['id'] as num).toInt(),
                                          s['nama'].toString(),
                                          (s['kelasId'] as num).toInt(),
                                        ),
                                        child: const Text('Pindah kelas'),
                                      ),
                                    TextButton(
                                      onPressed: bound
                                          ? () => _resetDevice(
                                                (s['id'] as num).toInt(),
                                                s['nama'].toString(),
                                              )
                                          : null,
                                      child: Text(bound ? 'Reset device' : 'Belum terikat'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // Tab 4: Hari Libur
                Scaffold(
                  backgroundColor: Colors.transparent,
                  floatingActionButton: FloatingActionButton(
                    tooltip: 'Tambah hari libur',
                    onPressed: _addHariLiburDialog,
                    child: const Icon(Icons.add_rounded, size: 28),
                  ),
                  body: ListView.builder(
                    padding: const EdgeInsets.all(24),
                    itemCount: _hariLibur.length,
                    itemBuilder: (_, i) {
                      final h = _hariLibur[i] as Map<String, dynamic>;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SmpnCard(
                          radius: AppRadius.md,
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: p.secondaryContainer,
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                ),
                                child: Icon(Icons.event_busy_rounded, color: p.onSecondaryContainer, size: 20),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      formatTanggalBulan(h['tanggal'].toString()),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: p.onSurface,
                                      ),
                                    ),
                                    Text(
                                      h['keterangan'].toString(),
                                      style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Hapus hari libur',
                                icon: Icon(Icons.delete_outline_rounded, color: p.error),
                                onPressed: () => _deleteHariLibur(
                                  (h['id'] as num).toInt(),
                                  h['tanggal'].toString(),
                                  h['keterangan'].toString(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Tab 5: Konfigurasi Geofence & Jam Sekolah
                ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    if (_config != null)
                      SmpnCard(
                        radius: AppRadius.lg,
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _config!['namaSekolah'].toString(),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: p.onSurface,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Atur titik koordinat sekolah, radius geofence, dan batas jam WIB. '
                              'Ketuk peta atau gunakan GPS saat berdiri di halaman sekolah.',
                              style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
                            ),
                            const SizedBox(height: 16),
                            _buildGeofencePreviewMap(),
                            const SizedBox(height: 16),
                            SecondaryActionButton(
                              label: 'Gunakan lokasi GPS saat ini (kalibrasi sekolah)',
                              icon: Icons.my_location_rounded,
                              height: 46,
                              onPressed: _useCurrentLocation,
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _latCtrl,
                              style: AppTheme.monoStyle(context, fontSize: 13, color: p.onSurface),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(labelText: 'Latitude Sekolah'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _lngCtrl,
                              style: AppTheme.monoStyle(context, fontSize: 13, color: p.onSurface),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(labelText: 'Longitude Sekolah'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _radiusCtrl,
                              style: AppTheme.monoStyle(context, fontSize: 13, color: p.onSurface),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(labelText: 'Radius Geofence (meter)'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _akurasiCtrl,
                              style: AppTheme.monoStyle(context, fontSize: 13, color: p.onSurface),
                              decoration:
                                  const InputDecoration(labelText: 'Ambang Akurasi GPS Maksimal (meter)'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _batasHadirCtrl,
                              style: AppTheme.monoStyle(context, fontSize: 13, color: p.onSurface),
                              decoration: const InputDecoration(labelText: 'Batas Jam Hadir (HH:MM:SS WIB)'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _batasAlpaCtrl,
                              style: AppTheme.monoStyle(context, fontSize: 13, color: p.onSurface),
                              decoration:
                                  const InputDecoration(labelText: 'Batas Jam Alpa / Tutup GPS (HH:MM:SS WIB)'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _batasPengajuanCtrl,
                              style: AppTheme.monoStyle(context, fontSize: 13, color: p.onSurface),
                              decoration:
                                  const InputDecoration(labelText: 'Batas Jam Pengajuan Izin (HH:MM:SS WIB)'),
                            ),
                            const SizedBox(height: 20),
                            PrimaryActionButton(
                              label: 'Simpan konfigurasi',
                              icon: Icons.save_outlined,
                              onPressed: _saveKonfigurasi,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),

                // Tab 6: Audit Log
                ListView.builder(
                  padding: const EdgeInsets.all(24),
                  itemCount: _auditLogs.length,
                  itemBuilder: (_, i) {
                    final log = _auditLogs[i] as Map<String, dynamic>;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SmpnCard(
                        radius: AppRadius.md,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${log['aksi']} • ${log['entitas']} #${log['idEntitas']}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: p.onSurface,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${log['tanggal']} ${formatJamMenit(log['waktu']?.toString())} WIB',
                                  style: AppTheme.monoStyle(context, fontSize: 11),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${log['pelakuNama']} (${log['pelakuRole']})',
                              style: TextStyle(fontSize: 12.5, color: p.onSurfaceVariant),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Alasan: ${log['alasan']}',
                              style: TextStyle(fontSize: 13, color: p.onSurface),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AccountEditTarget {
  const AccountEditTarget({
    required this.penggunaId,
    required this.nama,
    required this.username,
    required this.role,
    required this.isActive,
    this.siswaId,
    this.waliKelasId,
    this.currentKelasId,
    this.currentNamaKelas,
    this.adminKelas = const [],
    this.adminKelasIds = const [],
  });

  final int penggunaId;
  final String nama;
  final String username;
  final String role;
  final bool isActive;
  final int? siswaId;
  final int? waliKelasId;
  final int? currentKelasId;
  final String? currentNamaKelas;
  final List<String> adminKelas;
  final List<int> adminKelasIds;
}

class AccountEditRequest {
  const AccountEditRequest({
    required this.method,
    required this.path,
    required this.data,
  });

  final String method;
  final String path;
  final Map<String, dynamic> data;
}

final RegExp _validUsernameRegex = RegExp(r'^[a-z0-9._-]+$');

String? validateAccountEditInput({
  required String nama,
  required String username,
  required String role,
  required int? kelasId,
  required String alasan,
}) {
  final cleanNama = nama.trim();
  if (cleanNama.length < 2 || cleanNama.length > 120) {
    return 'Nama lengkap harus 2 sampai 120 karakter.';
  }
  final cleanUsername = username.trim().toLowerCase();
  if (cleanUsername.length < 3 || cleanUsername.length > 32) {
    return 'Username harus 3 sampai 32 karakter.';
  }
  if (!_validUsernameRegex.hasMatch(cleanUsername)) {
    return 'Username hanya boleh huruf, angka, titik (.), garis bawah (_), atau tanda hubung (-).';
  }
  if (role == 'SISWA' && kelasId == null) {
    return 'Akun Siswa wajib memilih kelas.';
  }
  if (alasan.trim().length < 3) {
    return 'Alasan perubahan wajib diisi minimal 3 karakter.';
  }
  return null;
}

AccountEditTarget resolveAccountEditTarget({
  required Map<String, dynamic> user,
  required List<dynamic> kelasList,
  required List<dynamic> siswaList,
}) {
  final penggunaId = (user['id'] as num).toInt();
  final nama = user['nama']?.toString() ?? '';
  final username = user['username']?.toString() ?? '';
  final role = user['role']?.toString() ?? '';
  final isActive = user['isActive'] == true;
  final adminKelas = (user['adminKelas'] as List<dynamic>? ?? [])
      .map((e) => e.toString())
      .toList();

  final rawAdminIds = user['adminKelasIds'] as List<dynamic>?;
  final List<int> adminKelasIds;
  if (rawAdminIds != null) {
    adminKelasIds = rawAdminIds
        .whereType<num>()
        .map((e) => e.toInt())
        .toSet()
        .toList()
      ..sort();
  } else if (adminKelas.isNotEmpty) {
    final nameSet = adminKelas.map((e) => e.trim().toLowerCase()).toSet();
    adminKelasIds = <int>[];
    for (final raw in kelasList) {
      if (raw is! Map) continue;
      final k = Map<String, dynamic>.from(raw);
      final kName = k['namaKelas']?.toString().trim().toLowerCase();
      final kId = (k['id'] as num?)?.toInt();
      if (kName != null && kId != null && nameSet.contains(kName)) {
        adminKelasIds.add(kId);
      }
    }
    adminKelasIds.sort();
  } else {
    adminKelasIds = const [];
  }

  int? siswaId = (user['siswaId'] as num?)?.toInt();
  int? waliKelasId = (user['waliKelasId'] as num?)?.toInt();
  int? currentKelasId = (user['kelasId'] as num?)?.toInt();
  String? currentNamaKelas = user['namaKelas']?.toString();

  if (role == 'SISWA') {
    Map<String, dynamic>? matchedSiswa;
    for (final raw in siswaList) {
      if (raw is! Map) continue;
      final s = Map<String, dynamic>.from(raw);
      if ((s['penggunaId'] as num?)?.toInt() == penggunaId) {
        matchedSiswa = s;
        break;
      }
    }
    if (matchedSiswa == null) {
      final lowerUser = username.toLowerCase();
      for (final raw in siswaList) {
        if (raw is! Map) continue;
        final s = Map<String, dynamic>.from(raw);
        if (s['username']?.toString().toLowerCase() == lowerUser) {
          matchedSiswa = s;
          break;
        }
      }
    }
    siswaId ??= (matchedSiswa?['id'] as num?)?.toInt();
    currentKelasId ??= (matchedSiswa?['kelasId'] as num?)?.toInt();
    currentNamaKelas = matchedSiswa?['namaKelas']?.toString() ?? currentNamaKelas;
  } else if (role == 'WALI_KELAS') {
    final lowerUser = username.toLowerCase();
    for (final raw in kelasList) {
      if (raw is! Map) continue;
      final k = Map<String, dynamic>.from(raw);
      final waliRaw = k['waliKelas'];
      if (waliRaw is! Map) continue;
      final wali = Map<String, dynamic>.from(waliRaw);
      final wId = (wali['id'] as num?)?.toInt();
      final wPenggunaId = (wali['penggunaId'] as num?)?.toInt();
      final wUsername = wali['username']?.toString().toLowerCase();

      final matches = (waliKelasId != null && wId == waliKelasId) ||
          (wPenggunaId != null && wPenggunaId == penggunaId) ||
          (wUsername != null && wUsername.isNotEmpty && wUsername == lowerUser);
      if (matches) {
        waliKelasId ??= wId;
        currentKelasId = (k['id'] as num?)?.toInt();
        currentNamaKelas = k['namaKelas']?.toString();
        break;
      }
    }
  }

  return AccountEditTarget(
    penggunaId: penggunaId,
    nama: nama,
    username: username,
    role: role,
    isActive: isActive,
    siswaId: siswaId,
    waliKelasId: waliKelasId,
    currentKelasId: currentKelasId,
    currentNamaKelas: currentNamaKelas,
    adminKelas: adminKelas,
    adminKelasIds: adminKelasIds,
  );
}

List<AccountEditRequest> buildAccountEditRequests({
  required AccountEditTarget target,
  String? newNama,
  String? newUsername,
  String? newRole,
  required bool newIsActive,
  required int? newKelasId,
  List<int>? newAdminKelasIds,
  required String alasan,
}) {
  final effectiveNama = (newNama ?? target.nama).trim();
  final effectiveUsername = (newUsername ?? target.username).trim().toLowerCase();
  final effectiveRole = newRole ?? target.role;
  final roleChanged = effectiveRole != target.role;
  final canChangeKelas = newIsActive || target.isActive;

  final payload = <String, dynamic>{};

  if (effectiveNama != target.nama) {
    payload['nama'] = effectiveNama;
  }
  if (effectiveUsername != target.username.toLowerCase()) {
    payload['username'] = effectiveUsername;
  }
  if (roleChanged) {
    payload['role'] = effectiveRole;
  }
  if (newIsActive != target.isActive) {
    payload['isActive'] = newIsActive;
  }

  if (effectiveRole == 'SISWA') {
    if (canChangeKelas &&
        newKelasId != null &&
        (roleChanged || newKelasId != target.currentKelasId)) {
      payload['kelasId'] = newKelasId;
    }
  } else if (effectiveRole == 'WALI_KELAS') {
    if (canChangeKelas && (roleChanged || newKelasId != target.currentKelasId)) {
      payload['kelasId'] = newKelasId;
    }
  } else if (effectiveRole == 'ADMIN') {
    final oldSorted = target.adminKelasIds.toSet().toList()..sort();
    final newSorted = (newAdminKelasIds ?? target.adminKelasIds).toSet().toList()..sort();
    final idsChanged = oldSorted.length != newSorted.length ||
        List.generate(oldSorted.length, (i) => oldSorted[i] != newSorted[i]).any((diff) => diff);
    if (roleChanged || idsChanged) {
      payload['kelasIds'] = newSorted;
    }
  }

  if (payload.isEmpty) {
    return const [];
  }

  payload['alasan'] = alasan.trim();

  return [
    AccountEditRequest(
      method: 'PATCH',
      path: '/master/pengguna/${target.penggunaId}',
      data: payload,
    ),
  ];
}

class EditAkunDialog extends StatefulWidget {
  const EditAkunDialog({
    super.key,
    required this.target,
    required this.kelasList,
    required this.onSubmit,
  });

  final AccountEditTarget target;
  final List<Map<String, dynamic>> kelasList;
  final Future<List<String>> Function(List<AccountEditRequest> requests) onSubmit;

  @override
  State<EditAkunDialog> createState() => _EditAkunDialogState();
}

class _EditAkunDialogState extends State<EditAkunDialog> {
  static const _roles = <(String, String)>[
    ('SISWA', 'Siswa / Murid'),
    ('WALI_KELAS', 'Wali Kelas'),
    ('ADMIN', 'Admin Verifikator'),
    ('OPERATOR', 'Operator Sekolah'),
    ('KEPALA_SEKOLAH', 'Kepala Sekolah'),
    ('WAKIL_KEPALA_SEKOLAH', 'Wakil Kepala Sekolah'),
  ];

  late final TextEditingController _namaCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _alasanCtrl;
  late String _selectedRole;
  late bool _isActive;
  int? _selectedKelasId;
  late Set<int> _selectedAdminKelasIds;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _namaCtrl = TextEditingController(text: widget.target.nama);
    _usernameCtrl = TextEditingController(text: widget.target.username);
    _alasanCtrl = TextEditingController();
    _selectedRole = widget.target.role;
    _isActive = widget.target.isActive;
    final hasMatchingKelas = widget.target.currentKelasId != null &&
        widget.kelasList.any((k) => (k['id'] as num?)?.toInt() == widget.target.currentKelasId);
    _selectedKelasId = hasMatchingKelas ? widget.target.currentKelasId : null;
    _selectedAdminKelasIds = Set<int>.from(widget.target.adminKelasIds);
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _usernameCtrl.dispose();
    _alasanCtrl.dispose();
    super.dispose();
  }

  List<AccountEditRequest> get _pendingRequests => buildAccountEditRequests(
        target: widget.target,
        newNama: _namaCtrl.text,
        newUsername: _usernameCtrl.text,
        newRole: _selectedRole,
        newIsActive: _isActive,
        newKelasId: _selectedKelasId,
        newAdminKelasIds: _selectedAdminKelasIds.toList()..sort(),
        alasan: _alasanCtrl.text,
      );

  bool get _canSave =>
      !_submitting &&
      _pendingRequests.isNotEmpty &&
      validateAccountEditInput(
            nama: _namaCtrl.text,
            username: _usernameCtrl.text,
            role: _selectedRole,
            kelasId: _selectedKelasId,
            alasan: _alasanCtrl.text,
          ) ==
          null;

  Future<void> _submit() async {
    final validationErr = validateAccountEditInput(
      nama: _namaCtrl.text,
      username: _usernameCtrl.text,
      role: _selectedRole,
      kelasId: _selectedKelasId,
      alasan: _alasanCtrl.text,
    );
    if (validationErr != null) {
      setState(() => _errorMessage = validationErr);
      return;
    }
    final requests = _pendingRequests;
    if (requests.isEmpty) {
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      final warnings = await widget.onSubmit(requests);
      if (mounted) {
        Navigator.of(context).pop(warnings);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorMessage = e is ApiException
              ? e.message
              : SecurityUtils.sanitizeUserFacingError(
                  e,
                  fallback: 'Gagal menyimpan perubahan akun. Silakan coba lagi.',
                );
        });
      }
    }
  }

  void _onRoleChanged(String? nextRole) {
    if (nextRole == null || nextRole == _selectedRole) return;
    setState(() {
      _selectedRole = nextRole;
      if (nextRole == 'SISWA') {
        if (_selectedKelasId == null && widget.kelasList.isNotEmpty) {
          _selectedKelasId = (widget.kelasList.first['id'] as num).toInt();
        }
      } else if (nextRole == 'WALI_KELAS') {
        final wasWali = widget.target.role == 'WALI_KELAS';
        final hasMatching = wasWali &&
            widget.target.currentKelasId != null &&
            widget.kelasList.any((k) => (k['id'] as num?)?.toInt() == widget.target.currentKelasId);
        _selectedKelasId = hasMatching ? widget.target.currentKelasId : null;
      }
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final target = widget.target;
    final isSiswa = _selectedRole == 'SISWA';
    final isWali = _selectedRole == 'WALI_KELAS';
    final isAdmin = _selectedRole == 'ADMIN';

    return AlertDialog(
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(Icons.edit_rounded, color: p.primary, size: 20),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('Edit akun'),
          ),
          StatusPill.brand(_selectedRole),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Nama lengkap
              TextField(
                controller: _namaCtrl,
                enabled: !_submitting,
                onChanged: (_) => setState(() => _errorMessage = null),
                decoration: const InputDecoration(
                  labelText: 'Nama lengkap',
                ),
              ),
              const SizedBox(height: 12),

              // Username login
              TextField(
                controller: _usernameCtrl,
                enabled: !_submitting,
                style: AppTheme.monoStyle(context, fontSize: 13, color: p.onSurface),
                onChanged: (_) => setState(() => _errorMessage = null),
                decoration: const InputDecoration(
                  labelText: 'Username login',
                  helperText: 'Huruf kecil, angka, titik (.), garis bawah (_), atau tanda hubung (-).',
                ),
              ),
              const SizedBox(height: 12),

              // Peran (Role)
              DropdownButtonFormField<String>(
                key: ValueKey('role-$_selectedRole'),
                // ignore: deprecated_member_use
                value: _selectedRole,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Peran (Role)'),
                items: _roles
                    .map(
                      (entry) => DropdownMenuItem<String>(
                        value: entry.$1,
                        child: Text(entry.$2, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: _submitting ? null : _onRoleChanged,
              ),
              const SizedBox(height: 14),

              // Rotasi kelas siswa
              if (isSiswa) ...[
                DropdownButtonFormField<int?>(
                  key: ValueKey('siswa-kelas-$_isActive-$_selectedKelasId'),
                  // ignore: deprecated_member_use
                  value: _selectedKelasId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Kelas siswa (rotasi semester)',
                    helperText: _isActive
                        ? 'Memindahkan kelas siswa akan langsung diperbarui dan dicatat di Audit Log.'
                        : 'Aktifkan akun terlebih dahulu untuk memindahkan kelas.',
                  ),
                  items: widget.kelasList.map((k) {
                    final id = (k['id'] as num).toInt();
                    final namaKelas = k['namaKelas'].toString();
                    return DropdownMenuItem<int?>(
                      value: id,
                      child: Text('Kelas $namaKelas', overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (_isActive && !_submitting)
                      ? (v) => setState(() {
                            _selectedKelasId = v;
                            _errorMessage = null;
                          })
                      : null,
                ),
                const SizedBox(height: 14),
              ],

              // Rotasi kelas wali kelas
              if (isWali) ...[
                DropdownButtonFormField<int?>(
                  key: ValueKey('wali-kelas-$_isActive-$_selectedKelasId'),
                  // ignore: deprecated_member_use
                  value: _selectedKelasId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Kelas yang diampu (rotasi wali kelas)',
                    helperText: _isActive
                        ? 'Memilih kelas baru otomatis melepas kelas lama guru ini dan tercatat di Audit Log.'
                        : 'Aktifkan akun terlebih dahulu untuk mengubah kelas yang diampu.',
                    helperMaxLines: 2,
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Tanpa Kelas (Lepas Wali Kelas)'),
                    ),
                    ...widget.kelasList.map((k) {
                      final id = (k['id'] as num).toInt();
                      final namaKelas = k['namaKelas'].toString();
                      final waliRaw = k['waliKelas'];
                      final waliMap = waliRaw is Map ? Map<String, dynamic>.from(waliRaw) : null;
                      final waliId = (waliMap?['id'] as num?)?.toInt();
                      final waliNama = waliMap?['nama']?.toString();
                      final label = (waliNama != null && waliId != target.waliKelasId)
                          ? 'Kelas $namaKelas (Saat ini: $waliNama)'
                          : 'Kelas $namaKelas';
                      return DropdownMenuItem<int?>(
                        value: id,
                        child: Text(label, overflow: TextOverflow.ellipsis),
                      );
                    }),
                  ],
                  onChanged: (_isActive && !_submitting)
                      ? (v) => setState(() {
                            _selectedKelasId = v;
                            _errorMessage = null;
                          })
                      : null,
                ),
                const SizedBox(height: 14),
              ],

              // Multi-select penugasan kelas ADMIN
              if (isAdmin) ...[
                Text(
                  'Penugasan kelas Admin',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                    color: p.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: widget.kelasList.map((k) {
                    final id = (k['id'] as num).toInt();
                    final namaKelas = k['namaKelas'].toString();
                    final selected = _selectedAdminKelasIds.contains(id);
                    return FilterChip(
                      label: Text('Kelas $namaKelas'),
                      selected: selected,
                      onSelected: _submitting
                          ? null
                          : (checked) => setState(() {
                                if (checked) {
                                  _selectedAdminKelasIds.add(id);
                                } else {
                                  _selectedAdminKelasIds.remove(id);
                                }
                                _errorMessage = null;
                              }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
              ],

              // Status aktif akun
              Material(
                color: p.surfaceContainerHigh,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  side: BorderSide(color: p.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile.adaptive(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  title: Text(
                    'Status akun aktif',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: p.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    _isActive
                        ? 'Pengguna dapat masuk ke sistem sesuai perannya.'
                        : 'Akun dinonaktifkan dan tidak dapat masuk ke sistem.',
                    style: TextStyle(fontSize: 12, color: p.onSurfaceVariant),
                  ),
                  value: _isActive,
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() {
                            _isActive = v;
                            if (!v) {
                              final hasMatching = target.currentKelasId != null &&
                                  widget.kelasList.any(
                                    (k) => (k['id'] as num?)?.toInt() == target.currentKelasId,
                                  );
                              _selectedKelasId = hasMatching ? target.currentKelasId : null;
                            }
                            _errorMessage = null;
                          }),
                ),
              ),
              const SizedBox(height: 14),

              // Alasan perubahan (wajib untuk Audit Log)
              TextField(
                controller: _alasanCtrl,
                enabled: !_submitting,
                onChanged: (_) => setState(() => _errorMessage = null),
                decoration: const InputDecoration(
                  labelText: 'Alasan perubahan (wajib, tercatat di Audit Log)',
                  hintText: 'Contoh: Rotasi kelas semester genap 2026/2027',
                ),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  style: TextStyle(fontSize: 12.5, color: p.error, fontWeight: FontWeight.w500),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _canSave ? _submit : null,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Simpan perubahan'),
        ),
      ],
    );
  }
}

// ============================================================================
// Filter & Sorting Engine + Panels (Tab 1 Kelola Akun & Tab 3 Siswa & Device)
// ============================================================================

enum AccountSortBy { nama, username, role, kelas, status }

enum SiswaSortBy { nama, username, kelas, device }

const List<String?> kAccountRoleFilterOptions = [
  null,
  'SISWA',
  'WALI_KELAS',
  'ADMIN',
  'OPERATOR',
  'KEPALA_SEKOLAH',
  'WAKIL_KEPALA_SEKOLAH',
];

String accountRoleDisplayLabel(String? role) {
  switch (role) {
    case 'SISWA':
      return 'Siswa';
    case 'WALI_KELAS':
      return 'Wali Kelas';
    case 'ADMIN':
      return 'Admin';
    case 'OPERATOR':
      return 'Operator';
    case 'KEPALA_SEKOLAH':
      return 'Kepala Sekolah';
    case 'WAKIL_KEPALA_SEKOLAH':
      return 'Wakil Kepala Sekolah';
    default:
      return 'Semua';
  }
}

String accountSortByLabel(AccountSortBy sortBy) {
  switch (sortBy) {
    case AccountSortBy.nama:
      return 'Nama';
    case AccountSortBy.username:
      return 'Username';
    case AccountSortBy.role:
      return 'Role';
    case AccountSortBy.kelas:
      return 'Kelas';
    case AccountSortBy.status:
      return 'Status';
  }
}

String siswaSortByLabel(SiswaSortBy sortBy) {
  switch (sortBy) {
    case SiswaSortBy.nama:
      return 'Nama';
    case SiswaSortBy.username:
      return 'Username';
    case SiswaSortBy.kelas:
      return 'Kelas';
    case SiswaSortBy.device:
      return 'Status Device';
  }
}

String _accountKelasSortKey(Map<String, dynamic> u) {
  final namaKelas = u['namaKelas']?.toString().trim() ?? '';
  if (namaKelas.isNotEmpty) return namaKelas.toLowerCase();
  final adminKelas = (u['adminKelas'] as List<dynamic>? ?? [])
      .map((e) => e.toString().trim())
      .where((e) => e.isNotEmpty)
      .join(', ');
  if (adminKelas.isNotEmpty) return adminKelas.toLowerCase();
  return '~';
}

List<Map<String, dynamic>> filterAndSortAccounts(
  List<dynamic> rawAccounts, {
  String query = '',
  String? roleFilter,
  AccountSortBy sortBy = AccountSortBy.nama,
  bool ascending = true,
}) {
  final cleanQuery = query.trim().toLowerCase();
  final filtered = rawAccounts
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .where((u) {
    if (roleFilter != null && u['role'] != roleFilter) return false;
    if (cleanQuery.isEmpty) return true;
    final adminKelas = (u['adminKelas'] as List<dynamic>? ?? []).join(' ');
    final hay =
        '${u['nama'] ?? ''} ${u['username'] ?? ''} ${u['namaKelas'] ?? ''} $adminKelas'
            .toLowerCase();
    return hay.contains(cleanQuery);
  }).toList();

  filtered.sort((a, b) {
    final nameA = (a['nama'] ?? '').toString().toLowerCase();
    final nameB = (b['nama'] ?? '').toString().toLowerCase();
    int cmp;
    switch (sortBy) {
      case AccountSortBy.nama:
        cmp = nameA.compareTo(nameB);
        break;
      case AccountSortBy.username:
        final uA = (a['username'] ?? '').toString().toLowerCase();
        final uB = (b['username'] ?? '').toString().toLowerCase();
        cmp = uA.compareTo(uB);
        if (cmp == 0) cmp = nameA.compareTo(nameB);
        break;
      case AccountSortBy.role:
        final rA = accountRoleDisplayLabel(a['role']?.toString()).toLowerCase();
        final rB = accountRoleDisplayLabel(b['role']?.toString()).toLowerCase();
        cmp = rA.compareTo(rB);
        if (cmp == 0) cmp = nameA.compareTo(nameB);
        break;
      case AccountSortBy.kelas:
        final kA = _accountKelasSortKey(a);
        final kB = _accountKelasSortKey(b);
        cmp = kA.compareTo(kB);
        if (cmp == 0) cmp = nameA.compareTo(nameB);
        break;
      case AccountSortBy.status:
        final sA = a['isActive'] == false ? 1 : 0;
        final sB = b['isActive'] == false ? 1 : 0;
        cmp = sA.compareTo(sB);
        if (cmp == 0) cmp = nameA.compareTo(nameB);
        break;
    }
    return ascending ? cmp : -cmp;
  });

  return filtered;
}

List<Map<String, dynamic>> filterAndSortSiswa(
  List<dynamic> rawSiswa, {
  String query = '',
  SiswaSortBy sortBy = SiswaSortBy.nama,
  bool ascending = true,
}) {
  final cleanQuery = query.trim().toLowerCase();
  final filtered = rawSiswa
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .where((s) {
    if (cleanQuery.isEmpty) return true;
    final hay =
        '${s['nama'] ?? ''} ${s['username'] ?? ''} ${s['namaKelas'] ?? ''}'.toLowerCase();
    return hay.contains(cleanQuery);
  }).toList();

  filtered.sort((a, b) {
    final nameA = (a['nama'] ?? '').toString().toLowerCase();
    final nameB = (b['nama'] ?? '').toString().toLowerCase();
    int cmp;
    switch (sortBy) {
      case SiswaSortBy.nama:
        cmp = nameA.compareTo(nameB);
        break;
      case SiswaSortBy.username:
        final uA = (a['username'] ?? '').toString().toLowerCase();
        final uB = (b['username'] ?? '').toString().toLowerCase();
        cmp = uA.compareTo(uB);
        if (cmp == 0) cmp = nameA.compareTo(nameB);
        break;
      case SiswaSortBy.kelas:
        final kA = (a['namaKelas'] ?? '~').toString().toLowerCase();
        final kB = (b['namaKelas'] ?? '~').toString().toLowerCase();
        cmp = kA.compareTo(kB);
        if (cmp == 0) cmp = nameA.compareTo(nameB);
        break;
      case SiswaSortBy.device:
        final dA = a['deviceBound'] == true ? 0 : 1;
        final dB = b['deviceBound'] == true ? 0 : 1;
        cmp = dA.compareTo(dB);
        if (cmp == 0) cmp = nameA.compareTo(nameB);
        break;
    }
    return ascending ? cmp : -cmp;
  });

  return filtered;
}

class AccountSortFilterResult {
  final String? roleFilter;
  final AccountSortBy sortBy;
  final bool ascending;

  const AccountSortFilterResult({
    required this.roleFilter,
    required this.sortBy,
    required this.ascending,
  });
}

class AccountSortFilterPanel extends StatefulWidget {
  final String? initialRoleFilter;
  final AccountSortBy initialSortBy;
  final bool initialAscending;
  final Map<String?, int> roleCounts;
  final ValueChanged<AccountSortFilterResult> onApply;
  final VoidCallback onClose;

  const AccountSortFilterPanel({
    super.key,
    required this.initialRoleFilter,
    required this.initialSortBy,
    required this.initialAscending,
    required this.roleCounts,
    required this.onApply,
    required this.onClose,
  });

  @override
  State<AccountSortFilterPanel> createState() => _AccountSortFilterPanelState();
}

class _AccountSortFilterPanelState extends State<AccountSortFilterPanel> {
  late String? _roleFilter;
  late AccountSortBy _sortBy;
  late bool _ascending;

  @override
  void initState() {
    super.initState();
    _roleFilter = widget.initialRoleFilter;
    _sortBy = widget.initialSortBy;
    _ascending = widget.initialAscending;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.tune_rounded, color: p.primary, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Filter & Urutkan Akun',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: p.onSurface,
                ),
              ),
            ),
            IconButton(
              onPressed: widget.onClose,
              icon: const Icon(Icons.close_rounded, size: 20),
              tooltip: 'Tutup',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Jenis Role',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kAccountRoleFilterOptions.map((role) {
            final count = widget.roleCounts[role] ?? 0;
            final label = '${accountRoleDisplayLabel(role)} ($count)';
            return ChoiceChip(
              selected: _roleFilter == role,
              label: Text(label),
              onSelected: (_) => setState(() => _roleFilter = role),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text(
          'Urutkan berdasarkan',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: AccountSortBy.values.map((option) {
            return ChoiceChip(
              selected: _sortBy == option,
              label: Text(accountSortByLabel(option)),
              onSelected: (_) => setState(() => _sortBy = option),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text(
          'Arah Urutan',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment<bool>(
              value: true,
              label: Text('A - Z'),
              icon: Icon(Icons.arrow_upward_rounded, size: 18),
            ),
            ButtonSegment<bool>(
              value: false,
              label: Text('Z - A'),
              icon: Icon(Icons.arrow_downward_rounded, size: 18),
            ),
          ],
          selected: {_ascending},
          onSelectionChanged: (sel) {
            if (sel.isNotEmpty) {
              setState(() => _ascending = sel.first);
            }
          },
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() {
                  _roleFilter = null;
                  _sortBy = AccountSortBy.nama;
                  _ascending = true;
                }),
                child: const Text('Reset'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => widget.onApply(
                  AccountSortFilterResult(
                    roleFilter: _roleFilter,
                    sortBy: _sortBy,
                    ascending: _ascending,
                  ),
                ),
                child: const Text('Terapkan'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class SiswaSortResult {
  final SiswaSortBy sortBy;
  final bool ascending;

  const SiswaSortResult({
    required this.sortBy,
    required this.ascending,
  });
}

class SiswaSortPanel extends StatefulWidget {
  final SiswaSortBy initialSortBy;
  final bool initialAscending;
  final ValueChanged<SiswaSortResult> onApply;
  final VoidCallback onClose;

  const SiswaSortPanel({
    super.key,
    required this.initialSortBy,
    required this.initialAscending,
    required this.onApply,
    required this.onClose,
  });

  @override
  State<SiswaSortPanel> createState() => _SiswaSortPanelState();
}

class _SiswaSortPanelState extends State<SiswaSortPanel> {
  late SiswaSortBy _sortBy;
  late bool _ascending;

  @override
  void initState() {
    super.initState();
    _sortBy = widget.initialSortBy;
    _ascending = widget.initialAscending;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.sort_rounded, color: p.primary, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Urutkan Daftar Siswa',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: p.onSurface,
                ),
              ),
            ),
            IconButton(
              onPressed: widget.onClose,
              icon: const Icon(Icons.close_rounded, size: 20),
              tooltip: 'Tutup',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Urutkan berdasarkan',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SiswaSortBy.values.map((option) {
            return ChoiceChip(
              selected: _sortBy == option,
              label: Text(siswaSortByLabel(option)),
              onSelected: (_) => setState(() => _sortBy = option),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        Text(
          'Arah Urutan',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment<bool>(
              value: true,
              label: Text('A - Z'),
              icon: Icon(Icons.arrow_upward_rounded, size: 18),
            ),
            ButtonSegment<bool>(
              value: false,
              label: Text('Z - A'),
              icon: Icon(Icons.arrow_downward_rounded, size: 18),
            ),
          ],
          selected: {_ascending},
          onSelectionChanged: (sel) {
            if (sel.isNotEmpty) {
              setState(() => _ascending = sel.first);
            }
          },
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() {
                  _sortBy = SiswaSortBy.nama;
                  _ascending = true;
                }),
                child: const Text('Reset'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () => widget.onApply(
                  SiswaSortResult(
                    sortBy: _sortBy,
                    ascending: _ascending,
                  ),
                ),
                child: const Text('Terapkan'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
