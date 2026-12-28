import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../auth/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';

/// Aktif HANYA bila dibangun dengan `--dart-define=PREVIEW_MODE=true`.
/// Pada produksi dan pengujian otomatis selalu `false`.
const bool kPreviewMode = bool.fromEnvironment('PREVIEW_MODE', defaultValue: false);

/// Profil contoh untuk setiap peran pada mode pratinjau visual.
Map<String, dynamic> previewUserForRole(String role) {
  switch (role) {
    case 'SISWA':
      return <String, dynamic>{
        'id': 101,
        'nama': 'Aditya Pratama',
        'username': '292001',
        'role': 'SISWA',
        'siswa': <String, dynamic>{
          'id': 1,
          'kelasId': 1,
          'namaKelas': 'VII A',
        },
        'mustChangePassword': false,
      };
    case 'WALI_KELAS':
      return <String, dynamic>{
        'id': 201,
        'nama': 'Siti Rahmawati, S.Pd.',
        'username': 'wali.7a',
        'role': 'WALI_KELAS',
        'waliKelas': <String, dynamic>{
          'id': 1,
          'kelasId': 1,
          'namaKelas': 'VII A',
        },
        'mustChangePassword': false,
      };
    case 'ADMIN':
      return <String, dynamic>{
        'id': 301,
        'nama': 'Budi Santoso',
        'username': 'admin.verif',
        'role': 'ADMIN',
        'adminKelas': <Map<String, dynamic>>[
          <String, dynamic>{'namaKelas': 'VII A'},
          <String, dynamic>{'namaKelas': 'VII B'},
        ],
        'mustChangePassword': false,
      };
    case 'OPERATOR':
    default:
      return <String, dynamic>{
        'id': 1,
        'nama': 'Operator Utama',
        'username': 'operator.292',
        'role': 'OPERATOR',
        'mustChangePassword': false,
      };
  }
}

/// Menangani respons tiruan saat `kPreviewMode == true`.
dynamic handlePreviewRequest(
  String method,
  String path, {
  Map<String, dynamic>? query,
  dynamic data,
}) {
  if (path == '/app-version') {
    return {'version': '1.0.0', 'downloadUrl': ''};
  }

  if (path == '/auth/login') {
    final uname = (data is Map ? data['username']?.toString() : null) ?? '';
    final lower = uname.toLowerCase();
    String role = 'OPERATOR';
    if (lower.contains('siswa') || lower.contains('292')) {
      role = 'SISWA';
    } else if (lower.contains('wali')) {
      role = 'WALI_KELAS';
    } else if (lower.contains('admin')) {
      role = 'ADMIN';
    }
    return {
      'accessToken': 'preview-token-$role',
      'user': previewUserForRole(role),
    };
  }

  if (path == '/auth/me') {
    return previewUserForRole('OPERATOR');
  }

  if (path == '/auth/change-password') {
    return {'accessToken': 'preview-token-updated', 'mustChangePassword': false};
  }

  if (path == '/auth/logout') {
    return {'ok': true};
  }

  if (path == '/absensi/hari-ini') {
    return {
      'tanggal': '2026-12-25',
      'status': 'BELUM_ABSEN',
      'jamAbsen': null,
      'hariEfektif': true,
      'bisaAbsenGps': true,
      'ambangAkurasiGps': 50,
      'pengajuanFotoAktif': null,
    };
  }

  if (path == '/absensi/riwayat') {
    return [
      {
        'id': 1,
        'tanggal': '2026-12-25',
        'status': 'HADIR',
        'jamAbsen': '06:24:00',
        'metode': 'GPS',
      },
      {
        'id': 2,
        'tanggal': '2026-12-24',
        'status': 'BELUM_ABSEN',
        'jamAbsen': null,
        'metode': null,
        'fotoStatus': 'PENDING',
        'fotoWaktuPengajuan': '06:41:00',
      },
      {
        'id': 3,
        'tanggal': '2026-12-23',
        'status': 'HADIR',
        'jamAbsen': '06:29:00',
        'metode': 'FOTO_ALTERNATIF',
        'fotoStatus': 'APPROVED',
        'fotoWaktuPengajuan': '06:29:00',
        'fotoWaktuKeputusan': '06:45:00',
        'fotoPemeriksa': 'Siti Rahmawati, S.Pd.',
      },
      {
        'id': 4,
        'tanggal': '2026-12-22',
        'status': 'TELAT',
        'jamAbsen': '07:12:00',
        'metode': 'GPS',
      },
      {
        'id': 5,
        'tanggal': '2026-12-21',
        'status': 'SAKIT',
        'jamAbsen': null,
        'metode': 'SURAT_DOKTER',
      },
      {
        'id': 6,
        'tanggal': '2026-12-20',
        'status': 'BELUM_ABSEN',
        'jamAbsen': null,
        'metode': null,
        'fotoStatus': 'REJECTED',
        'fotoWaktuPengajuan': '06:50:00',
        'fotoWaktuKeputusan': '07:05:00',
        'fotoPemeriksa': 'Budi Santoso',
        'fotoCatatanKeputusan':
            'Foto wajah kurang jelas. Silakan ambil ulang dengan cahaya yang cukup.',
      },
    ];
  }

  if (path == '/dashboard/sekolah') {
    return {
      'tanggal': '2026-12-25',
      'totalSiswa': 642,
      'rekapTotal': {
        'HADIR': 584,
        'TELAT': 24,
        'SAKIT': 12,
        'IZIN': 8,
        'BELUM_ABSEN': 9,
        'ALPA': 5,
      },
      'antreanTotal': {
        'fotoPending': 4,
        'pengajuanPending': 3,
        'kendalaBaru': 2,
      },
      'perKelas': [
        {
          'namaKelas': 'VII A',
          'waliKelas': 'Siti Rahmawati, S.Pd.',
          'jumlahSiswa': 32,
          'rekap': {'HADIR': 28, 'TELAT': 2, 'SAKIT': 1, 'IZIN': 0, 'BELUM_ABSEN': 1, 'ALPA': 0},
        },
        {
          'namaKelas': 'VII B',
          'waliKelas': 'Ahmad Fauzi, S.Pd.',
          'jumlahSiswa': 32,
          'rekap': {'HADIR': 29, 'TELAT': 1, 'SAKIT': 0, 'IZIN': 1, 'BELUM_ABSEN': 1, 'ALPA': 0},
        },
        {
          'namaKelas': 'VIII A',
          'waliKelas': 'Dewi Lestari, S.Pd.',
          'jumlahSiswa': 31,
          'rekap': {'HADIR': 26, 'TELAT': 2, 'SAKIT': 1, 'IZIN': 0, 'BELUM_ABSEN': 1, 'ALPA': 1},
        },
        {
          'namaKelas': 'IX A',
          'waliKelas': 'Hendra Wijaya, S.Pd.',
          'jumlahSiswa': 30,
          'rekap': {'HADIR': 27, 'TELAT': 1, 'SAKIT': 1, 'IZIN': 1, 'BELUM_ABSEN': 0, 'ALPA': 0},
        },
      ],
    };
  }

  if (path == '/dashboard/kelas') {
    return {
      'tanggal': '2026-12-25',
      'hariEfektif': true,
      'rekap': {
        'HADIR': 28,
        'TELAT': 2,
        'SAKIT': 1,
        'IZIN': 0,
        'BELUM_ABSEN': 1,
        'ALPA': 0,
      },
      'antrean': {
        'fotoPending': 2,
        'pengajuanPending': 1,
        'kendalaBaru': 1,
      },
      'daftarSiswa': <Map<String, dynamic>>[
        <String, dynamic>{
          'nama': 'Aditya Pratama',
          'jamAbsen': '06:24:00',
          'metode': 'GPS',
          'status': 'HADIR',
          'indikator': <String, dynamic>{},
        },
        <String, dynamic>{
          'nama': 'Nadia Putri',
          'jamAbsen': '06:29:00',
          'metode': 'FOTO_ALTERNATIF',
          'status': 'HADIR',
          'indikator': <String, dynamic>{},
        },
        <String, dynamic>{
          'nama': 'Fajar Ramadhan',
          'jamAbsen': '07:08:00',
          'metode': 'GPS',
          'status': 'TELAT',
          'indikator': <String, dynamic>{},
        },
        <String, dynamic>{
          'nama': 'Kirana Az-Zahra',
          'jamAbsen': null,
          'metode': null,
          'status': 'BELUM_ABSEN',
          'indikator': <String, dynamic>{'fotoPendingId': 11},
        },
        <String, dynamic>{
          'nama': 'Raka Mahendra',
          'jamAbsen': null,
          'metode': 'SURAT_DOKTER',
          'status': 'SAKIT',
          'indikator': <String, dynamic>{'pengajuanPendingId': 5, 'pengajuanPendingJenis': 'SAKIT'},
        },
      ],
    };
  }

  if (path == '/lokasi-gps') {
    final tanggal = query?['tanggal']?.toString() ?? '2026-12-25';
    final isExpired = tanggal.compareTo('2026-11-20') < 0;
    return {
      'expiredByRetention': isExpired,
      'truncated': false,
      'totalCount': isExpired ? 0 : 3,
      'konfigurasiPeta': {
        'latSekolah': -6.1539,
        'lngSekolah': 106.7318,
        'radiusMeter': 70,
      },
      'items': isExpired
          ? []
          : [
              {
                'id': 1,
                'namaSiswa': 'Aditya Pratama',
                'namaKelas': 'VII A',
                'latitude': -6.15382,
                'longitude': 106.73192,
                'akurasi': 14.0,
                'jarakMeter': 16.4,
                'waktuCatat': '06:24:12',
                'lokasiValid': true,
                'statusAbsensi': 'HADIR',
              },
              {
                'id': 2,
                'namaSiswa': 'Fajar Ramadhan',
                'namaKelas': 'VII A',
                'latitude': -6.15415,
                'longitude': 106.73164,
                'akurasi': 22.0,
                'jarakMeter': 33.1,
                'waktuCatat': '07:08:45',
                'lokasiValid': true,
                'statusAbsensi': 'TELAT',
              },
              {
                'id': 3,
                'namaSiswa': 'Salsa Aulia',
                'namaKelas': 'VIII A',
                'latitude': -6.15395,
                'longitude': 106.73210,
                'akurasi': 18.0,
                'jarakMeter': 34.8,
                'waktuCatat': '06:19:03',
                'lokasiValid': true,
                'statusAbsensi': 'HADIR',
              },
            ],
    };
  }

  if (path == '/pengajuan-foto') {
    return [
      {
        'id': 11,
        'namaSiswa': 'Kirana Az-Zahra',
        'namaKelas': 'VII A',
        'tanggal': '2026-12-25',
        'waktuPengajuan': '06:32:00',
        'status': 'PENDING',
        'alasan': 'GPS di dalam gedung laboratorium belum akurat.',
      },
      {
        'id': 12,
        'namaSiswa': 'Dimas Saputra',
        'namaKelas': 'VII A',
        'tanggal': '2026-12-25',
        'waktuPengajuan': '06:40:00',
        'status': 'PENDING',
        'alasan': 'Layanan lokasi sedang bermasalah setelah update OS.',
      },
      {
        'id': 10,
        'namaSiswa': 'Nadia Putri',
        'namaKelas': 'VII A',
        'tanggal': '2026-12-24',
        'waktuPengajuan': '06:29:00',
        'status': 'APPROVED',
        'alasan': 'Sinyal GPS lemah saat hujan deras.',
        'catatanKeputusan': 'Disetujui sesuai foto wajah dan alasan.',
      },
    ];
  }

  if (path.startsWith('/pengajuan-foto/')) {
    return {
      'id': 11,
      'namaSiswa': 'Kirana Az-Zahra',
      'namaKelas': 'VII A',
      'tanggal': '2026-12-25',
      'waktuPengajuan': '06:32:00',
      'status': 'PENDING',
      'alasan': 'GPS di dalam gedung laboratorium belum akurat.',
      'fotoSignedUrl': '',
    };
  }

  if (path == '/pengajuan') {
    return [
      {
        'id': 5,
        'jenis': 'SAKIT',
        'namaSiswa': 'Raka Mahendra',
        'tanggal': '2026-12-25',
        'alasan': 'Demam sejak semalam, terlampir surat dokter.',
        'status': 'PENDING',
      },
      {
        'id': 4,
        'jenis': 'IZIN',
        'namaSiswa': 'Alya Safira',
        'tanggal': '2026-12-24',
        'alasan': 'Keperluan keluarga di luar kota.',
        'status': 'APPROVED',
      },
    ];
  }

  if (path.startsWith('/pengajuan/')) {
    return {
      'id': 5,
      'jenis': 'SAKIT',
      'namaSiswa': 'Raka Mahendra',
      'tanggal': '2026-12-25',
      'alasan': 'Demam sejak semalam, terlampir surat dokter.',
      'status': 'PENDING',
      'lampiran': [
        {
          'jenisBukti': 'SURAT_DOKTER',
          'namaFile': 'surat_dokter_raka.pdf',
          'signedUrl': '',
        }
      ],
    };
  }

  if (path == '/kendala') {
    return [
      {
        'id': 1,
        'namaSiswa': 'Bima Nugraha',
        'jenisKendala': 'HP_RUSAK',
        'tanggal': '2026-12-25',
        'keterangan': 'Layar HP retak dan tidak merespons sentuhan pagi ini.',
        'status': 'BARU',
      },
      {
        'id': 2,
        'namaSiswa': 'Intan Permata',
        'jenisKendala': 'TIDAK_ADA_KUOTA',
        'tanggal': '2026-12-24',
        'keterangan': 'Kehabisan paket data saat perjalanan ke sekolah.',
        'status': 'DITINDAKLANJUTI',
      },
    ];
  }

  if (path == '/notifikasi') {
    return [
      {
        'id': 1,
        'jenis': 'PENGAJUAN_FOTO_BARU',
        'pesan': 'Kirana Az-Zahra mengajukan absensi foto alternatif untuk ditinjau.',
        'referensiTipe': 'PENGAJUAN_FOTO',
        'referensiId': 11,
        'dibaca': false,
      },
    ];
  }

  if (path == '/notifikasi/vapid-public-key') {
    return {'publicKey': null};
  }

  if (path == '/notifikasi/web-push-status') {
    return {
      'subscribedCount': 1,
      'vapidReady': true,
      'fcmReady': true,
      'fcmTokenRegistered': false,
    };
  }

  if (path == '/notifikasi/web-push-test') {
    return {
      'sent': 1,
      'failed': 0,
      'totalSubscriptions': 1,
      'webSent': 1,
      'fcmSent': 0,
      'fcmReady': true,
    };
  }

  if (path == '/master/kelas') {
    return [
      {'id': 1, 'namaKelas': 'VII A', 'jumlahSiswa': 32, 'waliKelas': {'id': 1, 'nama': 'Siti Rahmawati, S.Pd.'}},
      {'id': 2, 'namaKelas': 'VII B', 'jumlahSiswa': 32, 'waliKelas': {'id': 2, 'nama': 'Ahmad Fauzi, S.Pd.'}},
      {'id': 3, 'namaKelas': 'VIII A', 'jumlahSiswa': 31, 'waliKelas': {'id': 3, 'nama': 'Dewi Lestari, S.Pd.'}},
      {'id': 4, 'namaKelas': 'IX A', 'jumlahSiswa': 30, 'waliKelas': {'id': 4, 'nama': 'Hendra Wijaya, S.Pd.'}},
    ];
  }

  if (path == '/master/pengguna') {
    return [
      {'id': 1, 'nama': 'Operator Utama', 'username': 'operator.292', 'role': 'OPERATOR', 'isActive': true},
      {'id': 2, 'nama': 'Siti Rahmawati, S.Pd.', 'username': 'wali.7a', 'role': 'WALI_KELAS', 'namaKelas': 'VII A', 'waliKelasId': 1, 'isActive': true},
      {'id': 3, 'nama': 'Budi Santoso', 'username': 'admin.verif', 'role': 'ADMIN', 'adminKelas': ['VII A', 'VII B'], 'adminKelasIds': [1, 2], 'isActive': true},
      {'id': 4, 'nama': 'Aditya Pratama', 'username': '292001', 'role': 'SISWA', 'siswaId': 1, 'kelasId': 1, 'namaKelas': 'VII A', 'isActive': true},
      {'id': 5, 'nama': 'Dr. H. Slamet Riyadi', 'username': 'kepsek.292', 'role': 'KEPALA_SEKOLAH', 'isActive': true},
    ];
  }

  if (path == '/master/siswa') {
    return [
      {'id': 1, 'penggunaId': 4, 'nama': 'Aditya Pratama', 'username': '292001', 'kelasId': 1, 'namaKelas': 'VII A', 'deviceBound': true, 'isActive': true},
      {'id': 2, 'nama': 'Nadia Putri', 'username': '292002', 'kelasId': 1, 'namaKelas': 'VII A', 'deviceBound': true, 'isActive': true},
      {'id': 3, 'nama': 'Fajar Ramadhan', 'username': '292003', 'kelasId': 1, 'namaKelas': 'VII A', 'deviceBound': false, 'isActive': true},
    ];
  }

  if (path == '/master/hari-libur') {
    return [
      {'id': 1, 'tanggal': '2026-12-25', 'keterangan': 'Hari Raya Natal'},
      {'id': 2, 'tanggal': '2027-01-01', 'keterangan': 'Tahun Baru Masehi'},
    ];
  }

  if (path == '/master/konfigurasi') {
    return {
      'namaSekolah': 'SMP Negeri 292 Jakarta Barat',
      'latSekolah': -6.1539,
      'lngSekolah': 106.7318,
      'radiusMeter': 70,
      'ambangAkurasiGPS': 50,
      'batasHadir': '07:00:00',
      'batasAlpa': '09:00:00',
      'batasPengajuan': '07:30:00',
    };
  }

  if (path == '/master/audit-log') {
    return [
      {
        'aksi': 'UBAH_KONFIGURASI',
        'entitas': 'KonfigurasiSekolah',
        'idEntitas': 1,
        'pelakuNama': 'Operator Utama',
        'pelakuRole': 'OPERATOR',
        'tanggal': '2026-12-25',
        'waktu': '06:05:00',
        'alasan': 'Kalibrasi ulang titik GPS gerbang utama.',
      },
      {
        'aksi': 'RESET_DEVICE',
        'entitas': 'Siswa',
        'idEntitas': 3,
        'pelakuNama': 'Operator Utama',
        'pelakuRole': 'OPERATOR',
        'tanggal': '2026-12-24',
        'waktu': '08:12:00',
        'alasan': 'Siswa mengganti perangkat Android baru.',
      },
    ];
  }

  return {'ok': true};
}

Uint8List handlePreviewBytes() => Uint8List.fromList([80, 75, 3, 4, 0, 0]);

/// Toolbar melayang kecil hanya muncul saat `PREVIEW_MODE=true`
/// untuk memudahkan perpindahan cepat antar role (Login / Operator / Wali / Siswa / Admin).
class PreviewRoleToolbar extends ConsumerStatefulWidget {
  const PreviewRoleToolbar({super.key});

  @override
  ConsumerState<PreviewRoleToolbar> createState() => _PreviewRoleToolbarState();
}

class _PreviewRoleToolbarState extends ConsumerState<PreviewRoleToolbar> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final currentRole = ref.watch(authProvider).user?.role;

    const roles = <(String?, String)>[
      (null, 'Login'),
      ('OPERATOR', 'Operator'),
      ('WALI_KELAS', 'Wali Kelas'),
      ('SISWA', 'Siswa'),
      ('ADMIN', 'Admin'),
    ];

    return Positioned(
      right: 16,
      bottom: 16,
      child: Material(
        color: Colors.transparent,
        child: LiquidGlassBox(
          borderRadius: AppRadius.full,
          blur: 20,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          borderColor: AppBrandColors.crestGold.withValues(alpha: 0.55),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => setState(() => _expanded = !_expanded),
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _expanded ? Icons.close_rounded : Icons.preview_rounded,
                        size: 16,
                        color: p.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _expanded ? 'Tutup' : 'Preview Role',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_expanded) ...[
                const SizedBox(width: 4),
                for (final (roleKey, label) in roles)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: InkWell(
                      onTap: () {
                        ref.read(authProvider.notifier).switchPreviewRole(roleKey);
                        setState(() => _expanded = false);
                      },
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: currentRole == roleKey
                              ? p.primary
                              : p.surfaceContainerHigh.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: currentRole == roleKey ? p.onPrimary : p.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
