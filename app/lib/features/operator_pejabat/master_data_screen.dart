import 'package:flutter/material.dart';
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
    final passCtrl = TextEditingController(text: 'smpn292@2026');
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
                    decoration: const InputDecoration(labelText: 'Kata Sandi Awal'),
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Koordinat saat ini diisi. Klik Simpan konfigurasi untuk menerapkan.'),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.emeraldPrimary));
    }
    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: AppTheme.roseText)));
    }

    final filteredUsers = _roleFilter == null
        ? _pengguna
        : _pengguna.where((u) => (u as Map<String, dynamic>)['role'] == _roleFilter).toList();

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
                // Tab 1: Kelola Akun Multi-Role
                ListView(
                  padding: const EdgeInsets.all(24),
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
                    const SizedBox(height: 16),
                    ...filteredUsers.map((raw) {
                      final u = raw as Map<String, dynamic>;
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
                                      'Username: ${u['username']} • $altInfo',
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
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),

                // Tab 2: Siswa & Reset Device
                ListView.builder(
                  padding: const EdgeInsets.all(24),
                  itemCount: _siswa.length,
                  itemBuilder: (_, i) {
                    final s = _siswa[i] as Map<String, dynamic>;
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
                              'Anda dapat mengkalibrasi koordinat sekolah dan batas jam WIB untuk simulasi/uji coba langsung.',
                              style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                            ),
                            const SizedBox(height: 16),
                            SecondaryActionButton(
                              label: 'Gunakan lokasi GPS saat ini (untuk demo)',
                              height: 46,
                              onPressed: _useCurrentLocation,
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _latCtrl,
                              decoration: const InputDecoration(labelText: 'Latitude Sekolah'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _lngCtrl,
                              decoration: const InputDecoration(labelText: 'Longitude Sekolah'),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _radiusCtrl,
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
