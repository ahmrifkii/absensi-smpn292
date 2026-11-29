import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:absensi_smpn292/main.dart';

void main() {
  testWidgets('AbsensiApp mounts cleanly without errors', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: AbsensiApp()));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(AbsensiApp), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
