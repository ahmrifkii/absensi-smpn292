import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/network/api_client.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_theme.dart';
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
  bool _loading = true;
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
    // AUDIT FIX: tidak ada lagi kata sandi bawaan yang sama untuk semua akun.
    final passCtrl = TextEditingController();
    final idAltCtrl = TextEditingController();
    int? selectedKelasId =
        _kelas.isNotEmpty ? ((_kelas.first as Map<String, dynamic>)['id'] as num).toInt() : null;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Tambah Akun Stakeholder Baru'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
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
                    decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: userCtrl,
                    decoration: const InputDecoration(labelText: 'Username Login'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Kata Sandi Sementara (min. 8, huruf + angka)',
                      helperText: 'Pengguna wajib menggantinya saat login pertama.',
                    ),
                  ),
                  if (role == 'SISWA' || role == 'WALI_KELAS') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: idAltCtrl,
                      decoration: InputDecoration(
                        labelText: role == 'SISWA' ? 'NIS (ID Unik Siswa)' : 'NIP (ID Unik Guru)',
                      ),
                    ),
                  ],
                  if ((role == 'SISWA' || role == 'WALI_KELAS' || role == 'ADMIN') &&
                      _kelas.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int?>(
                      value: selectedKelasId,
                      decoration: InputDecoration(
                        labelText: role == 'ADMIN' ? 'Penugasan Kelas Awal' : 'Kelas',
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
                try {
                  await ApiClient.instance.post('/master/pengguna', data: {
                    'nama': namaCtrl.text.trim(),
                    'username': userCtrl.text.trim(),
                    'password': passCtrl.text,
                    'role': role,
                    if (role == 'SISWA') 'nis': idAltCtrl.text.trim(),
                    if (role == 'WALI_KELAS') 'nip': idAltCtrl.text.trim(),
                    if ((role == 'SISWA' || role == 'WALI_KELAS') && selectedKelasId != null)
                      'kelasId': selectedKelasId,
                    if (role == 'ADMIN' && selectedKelasId != null) 'kelasIds': [selectedKelasId],
                  });
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  await _loadAll();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
              },
              child: const Text('Simpan Akun'),
            ),
          ],
        ),
      ),
    );
    namaCtrl.dispose();
    userCtrl.dispose();
    passCtrl.dispose();
    idAltCtrl.dispose();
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
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Kata sandi sementara'),
          content: SelectableText(
            'Username: ${res['username']}\n'
            'Kata sandi sementara: ${res['temporaryPassword']}\n\n'
            'Berikan sekarang. Kata sandi ini tidak ditampilkan lagi dan wajib diganti saat login.',
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Selesai')),
          ],
        ),
      );
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(aktif ? 'Akun $nama diaktifkan.' : 'Akun $nama dinonaktifkan.')),
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _resetDevice(int siswaId, String nama) async {
    try {
      await ApiClient.instance.post('/master/siswa/$siswaId/reset-device');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Device untuk $nama berhasil direset.')),
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Koordinat saat ini diisi (akurasi ±${loc.akurasi.toStringAsFixed(0)} m). Klik Simpan konfigurasi untuk menerapkan.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _saveKonfigurasi() async {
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Konfigurasi sekolah diperbarui.')),
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _addHariLiburDialog() async {
    final tglCtrl = TextEditingController();
    final ketCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Hari Libur'),
        content: Column(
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
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              try {
                await ApiClient.instance.post('/master/hari-libur', data: {
                  'tanggal': tglCtrl.text.trim(),
                  'keterangan': ketCtrl.text.trim(),
                });
                if (ctx.mounted) Navigator.of(ctx).pop();
                await _loadAll();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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
    final lat = double.tryParse(_latCtrl.text.trim()) ?? -6.1539;
    final lng = double.tryParse(_lngCtrl.text.trim()) ?? 106.7318;
    final radius = (double.tryParse(_radiusCtrl.text.trim()) ?? 70).clamp(10.0, 500.0);
    final center = LatLng(lat, lng);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ketuk peta untuk memindahkan titik pusat sekolah:',
          style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 260,
            child: FlutterMap(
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
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'id.sch.smpn292.absensi',
                ),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: center,
                      radius: radius,
                      useRadiusInMeter: true,
                      color: AppTheme.emeraldPrimary.withValues(alpha: 0.16),
                      borderColor: AppTheme.emeraldPrimary,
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
                      child: const Icon(
                        Icons.school,
                        color: AppTheme.forestDark,
                        size: 30,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.emeraldPrimary));
    }
    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: AppTheme.roseText)));
    }

    final userQuery = _userSearchCtrl.text.trim().toLowerCase();
    final filteredUsers = _pengguna.where((raw) {
      final u = raw as Map<String, dynamic>;
      if (_roleFilter != null && u['role'] != _roleFilter) return false;
      if (userQuery.isEmpty) return true;
      final hay =
          '${u['nama']} ${u['username']} ${u['nis'] ?? ''} ${u['nip'] ?? ''} ${u['namaKelas'] ?? ''}'
              .toLowerCase();
      return hay.contains(userQuery);
    }).toList();

    final siswaQuery = _siswaSearchCtrl.text.trim().toLowerCase();
    final filteredSiswa = siswaQuery.isEmpty
        ? _siswa
        : _siswa.where((raw) {
            final s = raw as Map<String, dynamic>;
            final hay = '${s['nama']} ${s['nis']} ${s['username']} ${s['namaKelas']}'.toLowerCase();
            return hay.contains(siswaQuery);
          }).toList();

    return DefaultTabController(
      length: 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              isScrollable: true,
              labelColor: AppTheme.emeraldPrimary,
              unselectedLabelColor: AppTheme.textMuted,
              indicatorColor: AppTheme.emeraldPrimary,
              tabs: [
                Tab(text: 'Kelola Akun'),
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
                // Tab 1: Kelola Akun Multi-Role (lazy ListView.builder untuk 1.000+ akun tanpa lag)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Daftar akun seluruh stakeholder (Multi-ID login)',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 170,
                            child: PrimaryActionButton(
                              label: '+ Tambah akun',
                              height: 44,
                              onPressed: _addUserDialog,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _userSearchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Cari nama, username, NIS, NIP, atau kelas...',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          null,
                          'SISWA',
                          'WALI_KELAS',
                          'ADMIN',
                          'OPERATOR',
                          'KEPALA_SEKOLAH',
                          'WAKIL_KEPALA_SEKOLAH',
                        ].map((role) {
                          final active = _roleFilter == role;
                          return ChoiceChip(
                            selected: active,
                            selectedColor: AppTheme.sageSoft,
                            label: Text(role ?? 'Semua (${_pengguna.length})'),
                            onSelected: (_) => setState(() => _roleFilter = role),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filteredUsers.length,
                          itemBuilder: (_, i) {
                            final u = filteredUsers[i] as Map<String, dynamic>;
                            final nis = u['nis']?.toString();
                            final nip = u['nip']?.toString();
                            final adminKelas = (u['adminKelas'] as List<dynamic>? ?? []).join(', ');
                            final altInfo = nis != null
                                ? 'NIS: $nis • Kelas ${u['namaKelas'] ?? '-'}'
                                : nip != null
                                    ? 'NIP: $nip • Kelas ${u['namaKelas'] ?? '-'}'
                                    : adminKelas.isNotEmpty
                                        ? 'Kelas: $adminKelas'
                                        : 'Akses sekolah';

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: SmpnCard(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            u['nama'].toString(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Username: ${u['username']} • $altInfo${u['isActive'] == false ? ' • NONAKTIF' : ''}',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: AppTheme.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    StatusPill(
                                      label: u['role'].toString(),
                                      bg: AppTheme.sageSoft,
                                      fg: AppTheme.emeraldPrimary,
                                    ),
                                    PopupMenuButton<String>(
                                      tooltip: 'Aksi akun',
                                      onSelected: (v) {
                                        final id = (u['id'] as num).toInt();
                                        final nama = u['nama'].toString();
                                        if (v == 'reset') {
                                          _resetPassword(id, nama);
                                        } else if (v == 'toggle') {
                                          _setAktif(id, nama, u['isActive'] != true);
                                        }
                                      },
                                      itemBuilder: (_) => [
                                        const PopupMenuItem<String>(
                                          value: 'reset',
                                          child: Text('Reset kata sandi'),
                                        ),
                                        PopupMenuItem<String>(
                                          value: 'toggle',
                                          child: Text(
                                            u['isActive'] == true ? 'Nonaktifkan akun' : 'Aktifkan akun',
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

                // Tab 2: Siswa & Reset Device
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      TextField(
                        controller: _siswaSearchCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Cari nama siswa, NIS, atau kelas...',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filteredSiswa.length,
                          itemBuilder: (_, i) {
                            final s = filteredSiswa[i] as Map<String, dynamic>;
                            final bound = s['deviceBound'] == true;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: SmpnCard(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${s['nama']} (${s['namaKelas']})',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 15,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'NIS: ${s['nis']} • Username: ${s['username']}',
                                            style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: bound
                                          ? () => _resetDevice((s['id'] as num).toInt(), s['nama'].toString())
                                          : null,
                                      child: Text(bound ? 'Reset Device' : 'Belum Terikat'),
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

                // Tab 3: Hari Libur
                Scaffold(
                  backgroundColor: AppTheme.pageBg,
                  floatingActionButton: FloatingActionButton(
                    backgroundColor: AppTheme.emeraldPrimary,
                    foregroundColor: Colors.white,
                    onPressed: _addHariLiburDialog,
                    child: const Icon(Icons.add),
                  ),
                  body: ListView.builder(
                    padding: const EdgeInsets.all(24),
                    itemCount: _hariLibur.length,
                    itemBuilder: (_, i) {
                      final h = _hariLibur[i] as Map<String, dynamic>;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SmpnCard(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      formatTanggalBulan(h['tanggal'].toString()),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      h['keterangan'].toString(),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: AppTheme.roseText),
                                onPressed: () async {
                                  await ApiClient.instance.delete('/master/hari-libur/${h['id']}');
                                  await _loadAll();
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Tab 4: Konfigurasi Geofence & Jam Sekolah
                ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    if (_config != null)
                      SmpnCard(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _config!['namaSekolah'].toString(),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Atur titik koordinat sekolah, radius geofence, dan batas jam WIB. Ketuk peta atau gunakan GPS saat berdiri di halaman sekolah.',
                              style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                            ),
                            const SizedBox(height: 16),
                            _buildGeofencePreviewMap(),
                            const SizedBox(height: 16),
                            SecondaryActionButton(
                              label: 'Gunakan lokasi GPS saat ini (kalibrasi sekolah)',
                              height: 46,
                              onPressed: _useCurrentLocation,
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _latCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(labelText: 'Latitude Sekolah'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _lngCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(labelText: 'Longitude Sekolah'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _radiusCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(labelText: 'Radius Geofence (meter)'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _akurasiCtrl,
                              decoration:
                                  const InputDecoration(labelText: 'Ambang Akurasi GPS Maksimal (meter)'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _batasHadirCtrl,
                              decoration: const InputDecoration(labelText: 'Batas Jam Hadir (HH:MM:SS WIB)'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _batasAlpaCtrl,
                              decoration: const InputDecoration(labelText: 'Batas Jam Alpa / Tutup GPS (HH:MM:SS WIB)'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _batasPengajuanCtrl,
                              decoration:
                                  const InputDecoration(labelText: 'Batas Jam Pengajuan Izin (HH:MM:SS WIB)'),
                            ),
                            const SizedBox(height: 20),
                            PrimaryActionButton(
                              label: 'Simpan konfigurasi',
                              onPressed: _saveKonfigurasi,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),

                // Tab 5: Audit Log
                ListView.builder(
                  padding: const EdgeInsets.all(24),
                  itemCount: _auditLogs.length,
                  itemBuilder: (_, i) {
                    final log = _auditLogs[i] as Map<String, dynamic>;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SmpnCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${log['aksi']} • ${log['entitas']} #${log['idEntitas']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${log['pelakuNama']} (${log['pelakuRole']}) • ${log['tanggal']} ${formatJamMenit(log['waktu']?.toString())} WIB',
                              style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Alasan: ${log['alasan']}',
                              style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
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
