import 'package:absensi_smpn292/core/theme/app_theme.dart';
import 'package:absensi_smpn292/core/widgets/smpn_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpNav(
    WidgetTester tester, {
    required List<String> labels,
    required List<IconData> icons,
    required double textScale,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: const SizedBox.shrink(),
            bottomNavigationBar: FigmaBottomNav(
              currentIndex: 0,
              labels: labels,
              icons: icons,
              onTap: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final scale in [1.0, 1.3]) {
    testWidgets('FigmaBottomNav 3 tab (Operator) tidak overflow pada scale $scale',
        (tester) async {
      await pumpNav(
        tester,
        labels: const ['Data lokasi GPS', 'Monitoring sekolah', 'Master data'],
        icons: const [
          Icons.location_on_rounded,
          Icons.analytics_rounded,
          Icons.settings_rounded,
        ],
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('FigmaBottomNav 4 tab (Siswa) tidak overflow pada scale $scale',
        (tester) async {
      await pumpNav(
        tester,
        labels: const ['Beranda', 'Absensi', 'Riwayat', 'Profil'],
        icons: const [
          Icons.home_rounded,
          Icons.location_on_rounded,
          Icons.history_rounded,
          Icons.person_rounded,
        ],
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('FigmaBottomNav 5 tab (Wali) tidak overflow pada scale $scale',
        (tester) async {
      await pumpNav(
        tester,
        labels: const ['Antrean', 'Dasbor', 'Izin', 'Kendala', 'GPS'],
        icons: const [
          Icons.pending_actions_rounded,
          Icons.dashboard_rounded,
          Icons.event_note_rounded,
          Icons.report_problem_rounded,
          Icons.location_on_rounded,
        ],
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
