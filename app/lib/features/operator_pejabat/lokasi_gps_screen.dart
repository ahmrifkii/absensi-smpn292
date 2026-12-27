import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/school_map_tile_provider.dart';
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
    final p = context.palette;
    final schoolLat = _schoolLat;
    final schoolLng = _schoolLng;
    if (schoolLat == null || schoolLng == null) {
      return SmpnCard(
        child: Text(
          'Koordinat referensi sekolah belum dimuat dari server.',
          style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
        ),
      );
    }

    final schoolCenter = LatLng(schoolLat, schoolLng);
    final studentPoint = LatLng(item.latitude, item.longitude);

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        height: 220,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: studentPoint,
            initialZoom: 17.5,
          ),
          children: [
            TileLayer(
              key: const ValueKey('gmap-gps-road'),
              urlTemplate: 'https://mt{s}.google.com/vt/lyrs=m&hl=id&x={x}&y={y}&z={z}',
              subdomains: const ['0', '1', '2', '3'],
              userAgentPackageName: 'id.sch.smpn292.absensi',
              tileProvider: WebSafeNetworkTileProvider(),
              maxZoom: 20,
            ),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: schoolCenter,
                  radius: _radiusMeter.toDouble(),
                  useRadiusInMeter: true,
                  color: AppBrandColors.crestNavy.withValues(alpha: 0.16),
                  borderColor: AppBrandColors.crestNavy,
                  borderStrokeWidth: 2,
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: schoolCenter,
                  width: 38,
                  height: 38,
                  child: const Tooltip(
                    message: 'Titik Sekolah SMPN 292',
                    child: Icon(Icons.school_rounded, color: AppBrandColors.crestNavy, size: 30),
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
                      color: item.lokasiValid == true ? p.success : p.error,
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
    final p = context.palette;
    final dateChipLabel = formatTanggalBulan(_isoDate(_selectedDate));
    final q = _searchCtrl.text.trim().toLowerCase();
    final filteredItems = q.isEmpty
        ? _items
        : _items
            .where((item) =>
                item.namaSiswa.toLowerCase().contains(q) ||
                item.namaKelas.toLowerCase().contains(q))
            .toList();

    final content = ListView(
      padding: EdgeInsets.all(widget.isWaliKelasScope ? 20 : 24),
      children: [
        if (!widget.isWaliKelasScope) ...[
          Text(
            'Data lokasi GPS',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 24,
              fontWeight: FontWeight.w400,
              color: p.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pilih tanggal dan filter kelas untuk meninjau titik koordinat yang direkam saat absensi siswa.',
            style: TextStyle(fontSize: 14, color: p.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
        ],

        SmpnCard(
          radius: AppRadius.lg,
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(
                        color: !_expiredMode
                            ? p.primaryContainer.withValues(alpha: p.isDark ? 0.72 : 0.88)
                            : p.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(
                          color: !_expiredMode
                              ? p.primary.withValues(alpha: 0.45)
                              : p.outlineVariant,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 15,
                            color: !_expiredMode ? p.onPrimaryContainer : p.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            dateChipLabel,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: !_expiredMode ? p.onPrimaryContainer : p.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!widget.isWaliKelasScope && _kelasList.isNotEmpty)
                    SizedBox(
                      width: 175,
                      child: DropdownButtonFormField<int?>(
                        // ignore: deprecated_member_use
                        value: _selectedKelasId,
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                  InkWell(
                    onTap: () async {
                      setState(() {
                        _expiredMode = !_expiredMode;
                        _selectedItem = null;
                      });
                      await _loadLokasi();
                    },
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: _expiredMode ? p.secondaryContainer : p.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(
                          color: _expiredMode
                              ? p.secondary.withValues(alpha: 0.5)
                              : p.outlineVariant,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_delete_outlined,
                            size: 16,
                            color: _expiredMode ? p.onSecondaryContainer : p.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Data kedaluwarsa',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _expiredMode ? p.onSecondaryContainer : p.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton.outlined(
                    tooltip: 'Muat ulang',
                    onPressed: _loadLokasi,
                    icon: Icon(Icons.refresh_rounded, color: p.primary, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Divider(color: p.outlineVariant.withValues(alpha: 0.5)),
              const SizedBox(height: 18),

              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: p.primary),
                  ),
                )
              else if (_error != null)
                Text(_error!, style: TextStyle(color: p.error))
              else if (_expired)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: p.warningContainer,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.warning.withValues(alpha: 0.35)),
                          ),
                          child: Icon(Icons.auto_delete_outlined, color: p.onWarningContainer, size: 28),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Data lokasi tidak tersedia',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w400,
                            color: p.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Koordinat sudah melewati masa simpan satu bulan.\n'
                          'Catatan kehadiran tetap tersedia sesuai hak akses.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13.5, color: p.onSurfaceVariant, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                )
              else if (_items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: p.primaryContainer,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.primary.withValues(alpha: 0.3)),
                          ),
                          child: Icon(Icons.explore_off_outlined, color: p.primary, size: 28),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Belum ada rekaman lokasi pada tanggal ini',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w400,
                            color: p.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Pilih tanggal lain atau tunggu siswa melakukan absensi GPS melalui aplikasi sekolah.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Cari nama siswa atau kelas...',
                    isDense: true,
                  ),
                ),
                if (_truncated) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Menampilkan ${_items.length} dari $_totalCount rekaman terbaru. Gunakan filter kelas untuk lebih spesifik.',
                    style: TextStyle(fontSize: 12.5, color: p.warning),
                  ),
                ],
                const SizedBox(height: 14),
                if (!widget.isWaliKelasScope)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            'Nama siswa',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.onSurfaceVariant),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'Kelas',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.onSurfaceVariant),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'Waktu server',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.onSurfaceVariant),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            'Tindakan',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 400),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: filteredItems.length,
                    itemBuilder: (_, idx) {
                      final item = filteredItems[idx];
                      final selected = _selectedItem?.id == item.id;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: selected
                                ? p.primaryContainer.withValues(alpha: p.isDark ? 0.50 : 0.68)
                                : p.surfaceContainer.withValues(alpha: p.isDark ? 0.55 : 0.72),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: selected ? p.primary : p.outlineVariant.withValues(alpha: 0.65),
                            ),
                          ),
                          child: widget.isWaliKelasScope
                              ? Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.namaSiswa,
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                              color: p.onSurface,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${formatJamMenit(item.waktuCatat)} WIB • ${item.jarakMeter?.toStringAsFixed(0) ?? '-'} m',
                                            style: AppTheme.monoStyle(context, fontSize: 11.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    FilledButton(
                                      onPressed: () {
                                        setState(() => _selectedItem = selected ? null : item);
                                      },
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(84, 38),
                                        padding: const EdgeInsets.symmetric(horizontal: 14),
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(selected ? 'Tutup' : 'Detail'),
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        item.namaSiswa,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: p.onSurface,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        item.namaKelas,
                                        style: TextStyle(fontSize: 13, color: p.onSurfaceVariant),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        '${formatJamMenit(item.waktuCatat)} WIB',
                                        style: AppTheme.monoStyle(context, fontSize: 12),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: FilledButton(
                                          onPressed: () {
                                            setState(() => _selectedItem = selected ? null : item);
                                          },
                                          style: FilledButton.styleFrom(
                                            minimumSize: const Size(112, 38),
                                            padding: const EdgeInsets.symmetric(horizontal: 16),
                                            shape: const StadiumBorder(),
                                          ),
                                          child: Text(selected ? 'Tutup' : 'Lihat detail'),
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

                if (_selectedItem != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: p.primaryContainer.withValues(alpha: p.isDark ? 0.35 : 0.48),
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: p.primary.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Detail lokasi • ${_selectedItem!.namaSiswa}',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: p.onSurface,
                                ),
                              ),
                            ),
                            StatusPill.fromStatus(_selectedItem!.statusAbsensi),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 16,
                          runSpacing: 6,
                          children: [
                            Text(
                              'Lat ${_selectedItem!.latitude.toStringAsFixed(5)} · Lng ${_selectedItem!.longitude.toStringAsFixed(5)}',
                              style: AppTheme.monoStyle(context, fontSize: 12, color: p.onSurface),
                            ),
                            Text(
                              'Akurasi ±${_selectedItem!.akurasi.toStringAsFixed(0)} m',
                              style: AppTheme.monoStyle(context, fontSize: 12),
                            ),
                            Text(
                              'Jarak ${_selectedItem!.jarakMeter?.toStringAsFixed(1) ?? '-'} m',
                              style: AppTheme.monoStyle(context, fontSize: 12),
                            ),
                            Text(
                              '${formatJamMenit(_selectedItem!.waktuCatat)} WIB',
                              style: AppTheme.monoStyle(context, fontSize: 12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildMapForDetail(_selectedItem!),
                        const SizedBox(height: 14),
                        Align(
                          alignment: Alignment.centerRight,
                          child: SizedBox(
                            width: 150,
                            child: SecondaryActionButton(
                              label: 'Tutup detail',
                              height: 40,
                              onPressed: () => setState(() => _selectedItem = null),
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

    if (widget.isWaliKelasScope) {
      return Column(
        children: [
          const FigmaPageHeader(
            title: 'Data lokasi GPS',
            subtitle: 'Batas simpan 1 bulan',
            showBrandLogo: true,
          ),
          Expanded(child: content),
        ],
      );
    }

    return content;
  }
}
