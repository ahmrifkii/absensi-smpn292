import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smpn_widgets.dart';
import '../../models/absensi_model.dart';

class LokasiGpsScreen extends StatefulWidget {
  final bool isWaliKelasScope;

  const LokasiGpsScreen({super.key, this.isWaliKelasScope = false});

  @override
  State<LokasiGpsScreen> createState() => _LokasiGpsScreenState();
}

class _LokasiGpsScreenState extends State<LokasiGpsScreen> {
  late DateTime _selectedDate;
  bool _expiredMode = false;
  int? _selectedKelasId;
  List<dynamic> _kelasList = [];
  List<LokasiGpsItem> _items = [];
  LokasiGpsItem? _selectedItem;
  double? _schoolLat;
  double? _schoolLng;
  int _radiusMeter = 70;
  bool _expired = false;
  bool _truncated = false;
  int _totalCount = 0;
  bool _loading = true;
  String? _error;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _initLoad();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _isoDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _initLoad() async {
    if (!widget.isWaliKelasScope) {
      try {
        final kelas = await ApiClient.instance.get('/master/kelas') as List<dynamic>;
        if (mounted) setState(() => _kelasList = kelas);
      } catch (_) {}
    }
    await _loadLokasi();
  }

  Future<void> _loadLokasi() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final targetDate =
          _expiredMode ? DateTime.now().subtract(const Duration(days: 45)) : _selectedDate;
      final res = await ApiClient.instance.get('/lokasi-gps', query: {
        'tanggal': _isoDate(targetDate),
        if (!widget.isWaliKelasScope && _selectedKelasId != null) 'kelasId': _selectedKelasId,
      }) as Map<String, dynamic>;

      final peta = res['konfigurasiPeta'] as Map<String, dynamic>?;
      final rawItems = res['items'] as List<dynamic>? ?? [];

      if (mounted) {
        setState(() {
          _expired = res['expiredByRetention'] == true;
          _truncated = res['truncated'] == true;
          _totalCount = (res['totalCount'] as num?)?.toInt() ?? rawItems.length;
          if (peta != null) {
            _schoolLat = (peta['latSekolah'] as num).toDouble();
            _schoolLng = (peta['lngSekolah'] as num).toDouble();
            _radiusMeter = (peta['radiusMeter'] as num).toInt();
          }
          _items = rawItems
              .map((e) => LokasiGpsItem.fromJson(e as Map<String, dynamic>))
              .toList();
          if (_selectedItem != null) {
            final match = _items.where((e) => e.id == _selectedItem!.id);
            _selectedItem = match.isNotEmpty ? match.first : null;
          }
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2030, 12, 31),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _expiredMode = false;
        _selectedItem = null;
      });
      await _loadLokasi();
    }
  }

  Widget _buildMapForDetail(LokasiGpsItem item) {
    final schoolLat = _schoolLat;
    final schoolLng = _schoolLng;
    if (schoolLat == null || schoolLng == null) {
      return const SmpnCard(
        child: Text(
          'Koordinat referensi sekolah belum dimuat dari server.',
          style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
        ),
      );
    }

    final schoolCenter = LatLng(schoolLat, schoolLng);
    final studentPoint = LatLng(item.latitude, item.longitude);

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 220,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: studentPoint,
            initialZoom: 17.5,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'id.sch.smpn292.absensi',
            ),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: schoolCenter,
                  radius: _radiusMeter.toDouble(),
                  useRadiusInMeter: true,
                  color: AppTheme.emeraldPrimary.withValues(alpha: 0.14),
                  borderColor: AppTheme.emeraldPrimary,
                  borderStrokeWidth: 2,
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: schoolCenter,
                  width: 36,
                  height: 36,
                  child: const Tooltip(
                    message: 'Titik Sekolah SMPN 292',
                    child: Icon(Icons.school, color: AppTheme.forestDark, size: 28),
                  ),
                ),
                Marker(
                  point: studentPoint,
                  width: 40,
                  height: 40,
                  child: Tooltip(
                    message: '${item.namaSiswa} • ${formatJamMenit(item.waktuCatat)} WIB',
                    child: Icon(
                      Icons.location_pin,
                      color: item.lokasiValid == true ? AppTheme.emeraldPrimary : AppTheme.roseText,
                      size: 36,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateChipLabel = formatTanggalBulan(_isoDate(_selectedDate));
    final q = _searchCtrl.text.trim().toLowerCase();
    final filteredItems = q.isEmpty
        ? _items
        : _items
            .where((item) =>
                item.namaSiswa.toLowerCase().contains(q) ||
                item.nis.toLowerCase().contains(q) ||
                item.namaKelas.toLowerCase().contains(q))
            .toList();

    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        const Text(
          'Data lokasi GPS',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.isWaliKelasScope
              ? 'Tinjau lokasi yang direkam saat absensi siswa kelas Anda (batas simpan 1 bulan).'
              : 'Pilih tanggal untuk meninjau lokasi yang direkam saat absensi.',
          style: const TextStyle(fontSize: 14, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 22),

        // Kartu utama persis seperti Operator • Daftar lokasi.png
        SmpnCard(
          radius: 20,
          padding: const EdgeInsets.all(26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tanggal pencatatan',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InkWell(
                    onTap: () async {
                      setState(() {
                        _expiredMode = false;
                        _selectedItem = null;
                      });
                      await _loadLokasi();
                    },
                    onLongPress: _pickDate,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(
                        color: !_expiredMode ? AppTheme.sageSoft : AppTheme.mutedSurface,
                        borderRadius: BorderRadius.circular(999),
                        border: !_expiredMode
                            ? Border.all(color: AppTheme.emeraldPrimary.withValues(alpha: 0.35))
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            dateChipLabel,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: !_expiredMode ? AppTheme.emeraldPrimary : AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: _pickDate,
                            child: Icon(
                              Icons.calendar_today_outlined,
                              size: 14,
                              color: !_expiredMode ? AppTheme.emeraldPrimary : AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () async {
                      setState(() {
                        _expiredMode = true;
                        _selectedItem = null;
                      });
                      await _loadLokasi();
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(
                        color: _expiredMode ? AppTheme.sageSoft : AppTheme.sageSoft.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(999),
                        border: _expiredMode
                            ? Border.all(color: AppTheme.emeraldPrimary.withValues(alpha: 0.45))
                            : null,
                      ),
                      child: const Text(
                        'Data kedaluwarsa',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.emeraldPrimary,
                        ),
                      ),
                    ),
                  ),
                  if (!widget.isWaliKelasScope && _kelasList.isNotEmpty)
                    SizedBox(
                      width: 170,
                      child: DropdownButtonFormField<int?>(
                        value: _selectedKelasId,
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(value: null, child: Text('Semua Kelas')),
                          ..._kelasList.map((k) {
                            final m = k as Map<String, dynamic>;
                            return DropdownMenuItem<int?>(
                              value: (m['id'] as num).toInt(),
                              child: Text(m['namaKelas'].toString()),
                            );
                          }),
                        ],
                        onChanged: (v) async {
                          setState(() {
                            _selectedKelasId = v;
                            _selectedItem = null;
                          });
                          await _loadLokasi();
                        },
                      ),
                    ),
                  IconButton(
                    tooltip: 'Muat ulang',
                    onPressed: _loadLokasi,
                    icon: const Icon(Icons.refresh_rounded, color: AppTheme.emeraldPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: AppTheme.emeraldPrimary),
                  ),
                )
              else if (_error != null)
                Text(_error!, style: const TextStyle(color: AppTheme.roseText))
              else if (_expired) ...[
                // Persis seperti Operator • Data kedaluwarsa.png
                const SizedBox(height: 12),
                const Text(
                  'Data lokasi tidak tersedia',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Koordinat sudah melewati masa simpan satu bulan.\n'
                  'Catatan kehadiran tetap tersedia sesuai hak akses.',
                  style: TextStyle(fontSize: 14, color: AppTheme.textMuted, height: 1.5),
                ),
                const SizedBox(height: 40),
              ] else if (_items.isEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Belum ada rekaman lokasi pada tanggal ini',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Pilih tanggal lain atau lakukan absensi GPS siswa untuk melihat titik lokasi.',
                  style: TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
                ),
                const SizedBox(height: 24),
              ] else ...[
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Cari nama siswa, NIS, atau kelas...',
                    isDense: true,
                  ),
                ),
                if (_truncated) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Menampilkan ${_items.length} dari $_totalCount rekaman terbaru. Gunakan filter kelas untuk melihat lebih spesifik.',
                    style: const TextStyle(fontSize: 12.5, color: AppTheme.amberText),
                  ),
                ],
                const SizedBox(height: 12),
                // Header tabel sesuai Operator • Daftar lokasi.png
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          'Nama siswa',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Kelas',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Waktu server',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Tindakan',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 440),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: filteredItems.length,
                    itemBuilder: (_, idx) {
                      final item = filteredItems[idx];
                      final selected = _selectedItem?.id == item.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: AppTheme.rowHighlight,
                            borderRadius: BorderRadius.circular(14),
                            border: selected
                                ? Border.all(color: AppTheme.emeraldPrimary.withValues(alpha: 0.45))
                                : null,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  item.namaSiswa,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  item.namaKelas,
                                  style: const TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  '${formatJamMenit(item.waktuCatat)} WIB',
                                  style: const TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: SizedBox(
                                    height: 42,
                                    child: FilledButton(
                                      onPressed: () {
                                        setState(() {
                                          _selectedItem = selected ? null : item;
                                        });
                                      },
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(124, 42),
                                        padding: const EdgeInsets.symmetric(horizontal: 18),
                                      ),
                                      child: Text(selected ? 'Tutup' : 'Lihat detail'),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Panel inline detail lokasi persis Operator • Detail lokasi.png + Peta OSM
                if (_selectedItem != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: AppTheme.detailPanelBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Detail lokasi • ${_selectedItem!.namaSiswa}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Latitude ${_selectedItem!.latitude.toStringAsFixed(4)} • Longitude ${_selectedItem!.longitude.toStringAsFixed(4)}',
                          style: const TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Akurasi ${_selectedItem!.akurasi.toStringAsFixed(0)} m • Waktu pencatatan ${formatJamMenit(_selectedItem!.waktuCatat)} WIB',
                          style: const TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Jarak dari titik sekolah: ${_selectedItem!.jarakMeter?.toStringAsFixed(1) ?? '-'} m • Status: ${AppTheme.statusLabel(_selectedItem!.statusAbsensi)}',
                          style: const TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
                        ),
                        const SizedBox(height: 16),
                        _buildMapForDetail(_selectedItem!),
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.centerRight,
                          child: SizedBox(
                            width: 150,
                            height: 44,
                            child: OutlinedButton(
                              onPressed: () => setState(() => _selectedItem = null),
                              child: const Text('Tutup detail'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}
