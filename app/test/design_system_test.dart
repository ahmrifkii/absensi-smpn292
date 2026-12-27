import 'package:absensi_smpn292/core/config/app_config.dart';
import 'package:absensi_smpn292/core/theme/app_theme.dart';
import 'package:absensi_smpn292/core/theme/theme_provider.dart';
import 'package:absensi_smpn292/core/widgets/liquid_navigation.dart';
import 'package:absensi_smpn292/core/widgets/liquid_theme_switcher.dart';
import 'package:absensi_smpn292/core/widgets/smpn_logo_crest.dart';
import 'package:absensi_smpn292/core/widgets/smpn_widgets.dart';
import 'package:absensi_smpn292/features/auth/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Token warna Light & Dark sesuai DESIGN.md', () {
    expect(AppBrandColors.crestNavy, const Color(0xFF02457D));
    expect(AppBrandColors.crestGold, const Color(0xFFFCC220));
    expect(AppBrandColors.crestAmber, const Color(0xFFF3831C));
    expect(AppBrandColors.logoMedallionDarkBg, const Color(0xFFF5F7FA));

    expect(AppPalette.light.primary, const Color(0xFF02457D));
    expect(AppPalette.light.background, const Color(0xFFF3F6FA));
    expect(AppPalette.light.onBackground, const Color(0xFF0B1F33));
    expect(AppPalette.light.success, const Color(0xFF0D7A56));
    expect(AppPalette.light.error, const Color(0xFFB4232C));

    expect(AppPalette.dark.primary, const Color(0xFF60B2FF));
    expect(AppPalette.dark.background, const Color(0xFF071321));
    expect(AppPalette.dark.onBackground, const Color(0xFFE8F0FA));
    expect(AppPalette.dark.secondary, const Color(0xFFFCC220));
    expect(AppPalette.dark.error, const Color(0xFFFDA4AF));
  });

  test('Skala ukuran LogoCrestBadge memenuhi batas minimum >= 28px', () {
    const hero = LogoCrestBadge.loginHero();
    expect(hero.containerSize, 80);
    expect(hero.crestSize, 64);
    expect(hero.crestSize >= 28, isTrue);

    const desktop = LogoCrestBadge.desktopHeader();
    expect(desktop.containerSize, 44);
    expect(desktop.crestSize, 34);
    expect(desktop.crestSize >= 28, isTrue);

    const mobile = LogoCrestBadge.mobileHeader();
    expect(mobile.containerSize, 40);
    expect(mobile.crestSize, 30);
    expect(mobile.crestSize >= 28, isTrue);
  });

  testWidgets('LiquidThemeSwitcher mengganti Light Mode dan Dark Mode', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: mode,
              home: const Scaffold(body: Center(child: LiquidThemeSwitcher())),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(container.read(themeModeProvider), ThemeMode.light);

    final switcherSize = tester.getSize(find.byType(LiquidThemeSwitcher));
    expect(switcherSize.width, 78);
    expect(switcherSize.height, 42);

    await tester.tap(find.byType(LiquidThemeSwitcher));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.dark);

    await tester.tap(find.byType(LiquidThemeSwitcher));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.light);
  });

  testWidgets('DesktopSidebarShell menampilkan Logo, Nama Role, dan Theme Switcher di kanan atas',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: DesktopSidebarShell(
            roleHeader: 'Ruang operator',
            userName: 'Operator Utama',
            menuLabels: const ['Data lokasi GPS', 'Monitoring sekolah', 'Master data'],
            menuIcons: const [
              Icons.location_on_rounded,
              Icons.analytics_rounded,
              Icons.storage_rounded,
            ],
            activeIndex: 0,
            onSelect: (_) {},
            onLogout: () {},
            body: const Center(child: Text('Konten')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LiquidDesktopNav), findsOneWidget);
    expect(find.byType(LiquidThemeSwitcher), findsOneWidget);
    expect(find.byType(LogoCrestBadge), findsNWidgets(2));
    expect(find.text('Operator Utama'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LogoCrestBadge tampil menyatu tanpa pinggiran putih dengan ambient glow di Dark Mode',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(body: Center(child: LogoCrestBadge.mobileHeader())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final glowContainer = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
    final deco = glowContainer.decoration! as BoxDecoration;
    expect(deco.shape, BoxShape.circle);
    expect(deco.border, isNull);
    expect(deco.gradient, isA<RadialGradient>());
    expect(find.byType(Smpn292CrestArtwork), findsOneWidget);
  });

  testWidgets('FigmaBottomNav berjalan baik di Dark Mode tanpa overflow pada 5 tab',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: const SizedBox.shrink(),
              bottomNavigationBar: FigmaBottomNav(
                currentIndex: 1,
                labels: const ['Antrean', 'Dasbor', 'Izin', 'Kendala', 'GPS'],
                icons: const [
                  Icons.pending_actions_rounded,
                  Icons.dashboard_rounded,
                  Icons.event_note_rounded,
                  Icons.report_problem_rounded,
                  Icons.location_on_rounded,
                ],
                onTap: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LiquidMobileTabBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Branding MyAbsensi 292 dan default asset logo sesuai permintaan', () {
    expect(AppConfig.appTitle, 'MyAbsensi 292');
    expect(Smpn292CrestArtwork.defaultAssetPath, 'assets/images/logo_smpn292.png');
  });

  testWidgets('LoginScreen menampilkan MyAbsensi 292 dan Portal Absensi siswa', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MyAbsensi 292'), findsOneWidget);
    expect(find.text('Portal Absensi siswa'), findsOneWidget);
    expect(find.byType(LogoCrestBadge), findsOneWidget);
    expect(find.text('Geofence GPS'), findsNothing);
    expect(find.text('Foto Alternatif'), findsNothing);
    expect(find.text('Audit Log Aman'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
