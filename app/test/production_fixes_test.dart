import 'package:absensi_smpn292/core/routing/app_router.dart';
import 'package:absensi_smpn292/core/services/native_fcm_service.dart';
import 'package:absensi_smpn292/core/services/web_notification_bridge.dart';
import 'package:absensi_smpn292/core/theme/app_theme.dart';
import 'package:absensi_smpn292/core/widgets/smpn_widgets.dart';
import 'package:absensi_smpn292/features/auth/change_password_screen.dart';
import 'package:absensi_smpn292/features/siswa/pengajuan_izin_screen.dart';
import 'package:absensi_smpn292/features/siswa/siswa_profil_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('PengajuanIzinScreen: opsi Sakit/Izin, periode kalender, dan dropdown ke bawah',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(414, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const PengajuanIzinScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default Sakit -> Surat Dokter + periode aktif wajib tampil
    expect(find.text('Surat Dokter'), findsOneWidget);
    expect(find.text('Periode rentang surat aktif'), findsOneWidget);

    // Buka dropdown Sakit -> hanya Surat Dokter & Surat Rawat Inap
    await tester.tap(find.text('Surat Dokter'));
    await tester.pumpAndSettle();
    expect(find.text('Surat Rawat Inap'), findsOneWidget);
    expect(find.text('Surat Orang Tua/Wali'), findsNothing);
    expect(find.text('Pemberitahuan Tertulis'), findsNothing);

    await tester.tap(find.text('Surat Rawat Inap'));
    await tester.pumpAndSettle();
    expect(find.text('Surat Rawat Inap'), findsOneWidget);
    expect(find.text('Periode rentang surat aktif'), findsOneWidget);

    // Pastikan PopupMenuButton memakai position under (membuka ke bawah)
    final menu = tester.widget<PopupMenuButton<String>>(find.byType(PopupMenuButton<String>));
    expect(menu.position, PopupMenuPosition.under);

    // Pindah ke Izin -> Surat Orang Tua/Wali + periode tampil
    await tester.tap(find.text('Izin'));
    await tester.pumpAndSettle();
    expect(find.text('Surat Orang Tua/Wali'), findsOneWidget);
    expect(find.text('Periode rentang surat aktif'), findsOneWidget);

    // Buka dropdown Izin -> hanya Surat Orang Tua/Wali & Pemberitahuan Tertulis
    await tester.tap(find.text('Surat Orang Tua/Wali'));
    await tester.pumpAndSettle();
    expect(find.text('Pemberitahuan Tertulis'), findsOneWidget);
    expect(find.text('Surat Dokter'), findsNothing);
    expect(find.text('Surat Rawat Inap'), findsNothing);

    // Pilih Pemberitahuan Tertulis -> kolom periode disembunyikan
    await tester.tap(find.text('Pemberitahuan Tertulis'));
    await tester.pumpAndSettle();
    expect(find.text('Pemberitahuan Tertulis'), findsOneWidget);
    expect(find.text('Periode rentang surat aktif'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SiswaProfilScreen tidak lagi menampilkan Peta Pengalaman (Panduan Demo)',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(414, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(body: SiswaProfilScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pengajuan Sakit / Izin'), findsOneWidget);
    expect(find.text('Laporkan Kendala Absensi'), findsOneWidget);
    expect(find.text('Ubah Kata Sandi'), findsOneWidget);
    expect(find.text('Peta Pengalaman (Panduan Demo)'), findsNothing);
    expect(find.text('Panduan demo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('waliTabIndexFromQuery memetakan parameter tab push notification dengan benar', () {
    expect(waliTabIndexFromQuery('antrean'), 0);
    expect(waliTabIndexFromQuery('foto'), 0);
    expect(waliTabIndexFromQuery('dasbor'), 1);
    expect(waliTabIndexFromQuery('dashboard'), 1);
    expect(waliTabIndexFromQuery('izin'), 2);
    expect(waliTabIndexFromQuery('sakit'), 2);
    expect(waliTabIndexFromQuery('kendala'), 3);
    expect(waliTabIndexFromQuery('gps'), 4);
    expect(waliTabIndexFromQuery('lokasi'), 4);
    expect(waliTabIndexFromQuery('tidak-valid'), 0);
    expect(waliTabIndexFromQuery(null), 0);
  });

  test('WebPushEnvironment mendeteksi kebutuhan Add to Home Screen khusus iOS non-standalone', () {
    const iosSafari = WebPushEnvironment(isIos: true, isStandalone: false);
    const iosStandalone = WebPushEnvironment(isIos: true, isStandalone: true);
    const androidChrome = WebPushEnvironment(isIos: false, isStandalone: false);

    expect(iosSafari.needsIosHomeScreenInstall, isTrue);
    expect(iosStandalone.needsIosHomeScreenInstall, isFalse);
    expect(androidChrome.needsIosHomeScreenInstall, isFalse);
  });

  test('NativeFcmService aman dipanggil di lingkungan test tanpa google-services.json', () async {
    expect(isNativeFcmSupported, isFalse);
    await initializeNativeFcm();
    final res = await syncNativeFcmToken();
    expect(res.supported, isFalse);
    expect(res.tokenRegistered, isFalse);
    expect(consumePendingNativeFcmTab(), isNull);
  });

  testWidgets('ChangePasswordDialog validasi dan submit sukses di Mobile Dark Mode',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    String? sentOld;
    String? sentNew;
    bool? dialogResult;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    dialogResult = await showChangePasswordDialog(
                      context,
                      onSubmit: (o, n) async {
                        sentOld = o;
                        sentNew = n;
                      },
                    );
                  },
                  child: const Text('Buka Sandi'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka Sandi'));
    await tester.pumpAndSettle();

    // Sandi lama kosong
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan sandi'));
    await tester.pumpAndSettle();
    expect(find.text('Kata sandi lama wajib diisi.'), findsOneWidget);

    // Konfirmasi tidak cocok
    await tester.enterText(find.widgetWithText(TextField, 'Kata sandi lama'), 'smp292jakbar');
    await tester.enterText(find.widgetWithText(TextField, 'Kata sandi baru'), 'SandiBaru99');
    await tester.enterText(find.widgetWithText(TextField, 'Ulangi kata sandi baru'), 'Beda9999');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan sandi'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi kata sandi baru tidak sama.'), findsOneWidget);

    // Valid -> submit sukses
    await tester.enterText(find.widgetWithText(TextField, 'Ulangi kata sandi baru'), 'SandiBaru99');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan sandi'));
    await tester.pumpAndSettle();

    expect(sentOld, 'smp292jakbar');
    expect(sentNew, 'SandiBaru99');
    expect(dialogResult, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DesktopSidebarShell menampilkan Ubah kata sandi di desktop & mobile',
      (tester) async {
    int tappedCount = 0;

    // Desktop >= 900
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: DesktopSidebarShell(
            roleHeader: 'Ruang operator',
            userName: 'Operator Utama',
            menuLabels: const ['Master data'],
            activeIndex: 0,
            onSelect: (_) {},
            onChangePassword: () => tappedCount++,
            onLogout: () {},
            body: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ubah kata sandi'), findsOneWidget);
    await tester.tap(find.text('Ubah kata sandi'));
    expect(tappedCount, 1);

    // Mobile < 900
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: DesktopSidebarShell(
            roleHeader: 'Ruang operator',
            userName: 'Operator Utama',
            menuLabels: const ['Master data'],
            activeIndex: 0,
            onSelect: (_) {},
            onChangePassword: () => tappedCount++,
            onLogout: () {},
            body: const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ubah kata sandi'));
    expect(tappedCount, 2);
    expect(tester.takeException(), isNull);
  });
}
