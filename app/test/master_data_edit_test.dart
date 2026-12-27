import 'package:absensi_smpn292/core/theme/app_theme.dart';
import 'package:absensi_smpn292/features/operator_pejabat/master_data_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sampleKelas = <Map<String, dynamic>>[
    {
      'id': 1,
      'namaKelas': 'VII A',
      'jumlahSiswa': 32,
      'waliKelas': {'id': 10, 'penggunaId': 20, 'nama': 'Siti Rahmawati, S.Pd.', 'username': 'wali.7a'},
    },
    {
      'id': 2,
      'namaKelas': 'VII B',
      'jumlahSiswa': 31,
      'waliKelas': {'id': 11, 'penggunaId': 21, 'nama': 'Ahmad Fauzi, S.Pd.', 'username': 'wali.7b'},
    },
    {
      'id': 3,
      'namaKelas': 'VIII A',
      'jumlahSiswa': 30,
      'waliKelas': null,
    },
  ];

  final sampleSiswa = <Map<String, dynamic>>[
    {
      'id': 101,
      'penggunaId': 40,
      'nama': 'Aditya Pratama',
      'username': '292001',
      'kelasId': 1,
      'namaKelas': 'VII A',
      'isActive': true,
    },
    {
      'id': 102,
      'nama': 'Nadia Putri',
      'username': '292002',
      'kelasId': 2,
      'namaKelas': 'VII B',
      'isActive': true,
    },
  ];

  group('resolveAccountEditTarget', () {
    test('memetakan SISWA berdasarkan penggunaId', () {
      final target = resolveAccountEditTarget(
        user: {
          'id': 40,
          'nama': 'Aditya Pratama',
          'username': '292001',
          'role': 'SISWA',
          'isActive': true,
        },
        kelasList: sampleKelas,
        siswaList: sampleSiswa,
      );

      expect(target.penggunaId, 40);
      expect(target.siswaId, 101);
      expect(target.currentKelasId, 1);
      expect(target.currentNamaKelas, 'VII A');
      expect(target.isActive, isTrue);
    });

    test('memetakan ADMIN dengan adminKelasIds eksplisit dan fallback dari namaKelas', () {
      final explicit = resolveAccountEditTarget(
        user: {
          'id': 3,
          'nama': 'Budi Santoso',
          'username': 'admin.verif',
          'role': 'ADMIN',
          'adminKelas': ['VII A', 'VII B'],
          'adminKelasIds': [2, 1],
          'isActive': true,
        },
        kelasList: sampleKelas,
        siswaList: sampleSiswa,
      );
      expect(explicit.adminKelasIds, [1, 2]);

      final fallback = resolveAccountEditTarget(
        user: {
          'id': 3,
          'nama': 'Budi Santoso',
          'username': 'admin.verif',
          'role': 'ADMIN',
          'adminKelas': ['VIII A', 'VII A'],
          'isActive': true,
        },
        kelasList: sampleKelas,
        siswaList: sampleSiswa,
      );
      expect(fallback.adminKelasIds, [1, 3]);
    });

    test('memetakan WALI_KELAS yang mengampu dan belum mengampu kelas', () {
      final assigned = resolveAccountEditTarget(
        user: {
          'id': 20,
          'nama': 'Siti Rahmawati, S.Pd.',
          'username': 'wali.7a',
          'role': 'WALI_KELAS',
          'waliKelasId': 10,
          'isActive': true,
        },
        kelasList: sampleKelas,
        siswaList: sampleSiswa,
      );
      expect(assigned.waliKelasId, 10);
      expect(assigned.currentKelasId, 1);

      final unassigned = resolveAccountEditTarget(
        user: {
          'id': 25,
          'nama': 'Dewi Lestari, S.Pd.',
          'username': 'wali.cadangan',
          'role': 'WALI_KELAS',
          'waliKelasId': 15,
          'isActive': true,
        },
        kelasList: sampleKelas,
        siswaList: sampleSiswa,
      );
      expect(unassigned.waliKelasId, 15);
      expect(unassigned.currentKelasId, isNull);
    });
  });

  group('validateAccountEditInput', () {
    test('menolak nama pendek, username tidak valid, siswa tanpa kelas, dan alasan < 3', () {
      expect(
        validateAccountEditInput(
          nama: 'A',
          username: 'user.ok',
          role: 'OPERATOR',
          kelasId: null,
          alasan: 'Uji valid',
        ),
        isNotNull,
      );
      expect(
        validateAccountEditInput(
          nama: 'Budi',
          username: 'ada spasi',
          role: 'OPERATOR',
          kelasId: null,
          alasan: 'Uji valid',
        ),
        isNotNull,
      );
      expect(
        validateAccountEditInput(
          nama: 'Aditya',
          username: '292001',
          role: 'SISWA',
          kelasId: null,
          alasan: 'Uji valid',
        ),
        isNotNull,
      );
      expect(
        validateAccountEditInput(
          nama: 'Aditya',
          username: '292001',
          role: 'SISWA',
          kelasId: 1,
          alasan: 'ab',
        ),
        isNotNull,
      );
      expect(
        validateAccountEditInput(
          nama: 'Aditya Pratama',
          username: '292001.ok',
          role: 'SISWA',
          kelasId: 1,
          alasan: 'Rotasi kelas semester baru',
        ),
        isNull,
      );
    });
  });

  group('buildAccountEditRequests', () {
    const siswaAktif = AccountEditTarget(
      penggunaId: 40,
      nama: 'Aditya Pratama',
      username: '292001',
      role: 'SISWA',
      isActive: true,
      siswaId: 101,
      currentKelasId: 1,
      currentNamaKelas: 'VII A',
    );

    const siswaNonaktif = AccountEditTarget(
      penggunaId: 40,
      nama: 'Aditya Pratama',
      username: '292001',
      role: 'SISWA',
      isActive: false,
      siswaId: 101,
      currentKelasId: 1,
      currentNamaKelas: 'VII A',
    );

    const waliAktif = AccountEditTarget(
      penggunaId: 20,
      nama: 'Siti Rahmawati, S.Pd.',
      username: 'wali.7a',
      role: 'WALI_KELAS',
      isActive: true,
      waliKelasId: 10,
      currentKelasId: 1,
      currentNamaKelas: 'VII A',
    );

    const adminAktif = AccountEditTarget(
      penggunaId: 3,
      nama: 'Budi Santoso',
      username: 'admin.verif',
      role: 'ADMIN',
      isActive: true,
      adminKelas: ['VII A', 'VII B'],
      adminKelasIds: [1, 2],
    );

    test('tidak ada perubahan menghasilkan list kosong', () {
      final reqs = buildAccountEditRequests(
        target: siswaAktif,
        newNama: 'Aditya Pratama',
        newUsername: '292001',
        newRole: 'SISWA',
        newIsActive: true,
        newKelasId: 1,
        alasan: 'Tidak berubah',
      );
      expect(reqs, isEmpty);
    });

    test('edit nama, username, dan pindah kelas dikirim dalam 1 PATCH /master/pengguna/:id', () {
      final reqs = buildAccountEditRequests(
        target: siswaAktif,
        newNama: 'Aditya P. Wijaya',
        newUsername: '292001.baru',
        newRole: 'SISWA',
        newIsActive: true,
        newKelasId: 3,
        alasan: 'Koreksi nama dan rotasi kelas',
      );

      expect(reqs.length, 1);
      expect(reqs.first.method, 'PATCH');
      expect(reqs.first.path, '/master/pengguna/40');
      expect(reqs.first.data, {
        'nama': 'Aditya P. Wijaya',
        'username': '292001.baru',
        'kelasId': 3,
        'alasan': 'Koreksi nama dan rotasi kelas',
      });
    });

    test('aktivasi + pindah kelas dikirim atomik dalam 1 PATCH /master/pengguna/:id', () {
      final reqs = buildAccountEditRequests(
        target: siswaNonaktif,
        newIsActive: true,
        newKelasId: 2,
        alasan: 'Aktifkan kembali di kelas VII B',
      );

      expect(reqs.length, 1);
      expect(reqs.first.path, '/master/pengguna/40');
      expect(reqs.first.data['isActive'], isTrue);
      expect(reqs.first.data['kelasId'], 2);
    });

    test('lepas WALI_KELAS mengirim kelasId null', () {
      final reqs = buildAccountEditRequests(
        target: waliAktif,
        newIsActive: true,
        newKelasId: null,
        alasan: 'Cuti semester',
      );

      expect(reqs.length, 1);
      expect(reqs.first.path, '/master/pengguna/20');
      expect(reqs.first.data.containsKey('kelasId'), isTrue);
      expect(reqs.first.data['kelasId'], isNull);
    });

    test('ubah penugasan kelas ADMIN mengirim kelasIds terurut', () {
      final reqs = buildAccountEditRequests(
        target: adminAktif,
        newIsActive: true,
        newKelasId: null,
        newAdminKelasIds: [3, 1],
        alasan: 'Rotasi tugas admin',
      );

      expect(reqs.length, 1);
      expect(reqs.first.path, '/master/pengguna/3');
      expect(reqs.first.data['kelasIds'], [1, 3]);
    });

    test('ganti peran ke ADMIN mengirim role dan kelasIds', () {
      final reqs = buildAccountEditRequests(
        target: waliAktif,
        newRole: 'ADMIN',
        newIsActive: true,
        newKelasId: null,
        newAdminKelasIds: [2],
        alasan: 'Alih tugas menjadi admin',
      );

      expect(reqs.length, 1);
      expect(reqs.first.path, '/master/pengguna/20');
      expect(reqs.first.data['role'], 'ADMIN');
      expect(reqs.first.data['kelasIds'], [2]);
    });
  });

  group('EditAkunDialog widget', () {
    testWidgets('SISWA (Light Mode): edit nama dan rotasi kelas kirim PATCH /master/pengguna/:id',
        (tester) async {
      List<AccountEditRequest>? submitted;
      const target = AccountEditTarget(
        penggunaId: 40,
        nama: 'Aditya Pratama',
        username: '292001',
        role: 'SISWA',
        isActive: true,
        siswaId: 101,
        currentKelasId: 1,
        currentNamaKelas: 'VII A',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    showDialog<List<String>>(
                      context: context,
                      builder: (_) => EditAkunDialog(
                        target: target,
                        kelasList: sampleKelas,
                        onSubmit: (reqs) async {
                          submitted = reqs;
                          return const [];
                        },
                      ),
                    );
                  },
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();

      final saveButton = find.widgetWithText(FilledButton, 'Simpan perubahan');
      expect(tester.widget<FilledButton>(saveButton).onPressed, isNull);

      await tester.enterText(
        find.widgetWithText(TextField, 'Nama lengkap'),
        'Aditya P. Wijaya',
      );
      await tester.tap(find.byType(DropdownButtonFormField<int?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kelas VIII A').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Alasan perubahan (wajib, tercatat di Audit Log)'),
        'Koreksi nama dan rotasi',
      );
      await tester.pumpAndSettle();

      expect(tester.widget<FilledButton>(saveButton).onPressed, isNotNull);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(submitted!.length, 1);
      expect(submitted!.first.method, 'PATCH');
      expect(submitted!.first.path, '/master/pengguna/40');
      expect(submitted!.first.data['nama'], 'Aditya P. Wijaya');
      expect(submitted!.first.data['kelasId'], 3);
      expect(tester.takeException(), isNull);
    });

    testWidgets('WALI_KELAS (Dark Mode): lepas kelas mengirim kelasId null', (tester) async {
      List<AccountEditRequest>? submitted;
      const target = AccountEditTarget(
        penggunaId: 20,
        nama: 'Siti Rahmawati, S.Pd.',
        username: 'wali.7a',
        role: 'WALI_KELAS',
        isActive: true,
        waliKelasId: 10,
        currentKelasId: 1,
        currentNamaKelas: 'VII A',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    showDialog<List<String>>(
                      context: context,
                      builder: (_) => EditAkunDialog(
                        target: target,
                        kelasList: sampleKelas,
                        onSubmit: (reqs) async {
                          submitted = reqs;
                          return const ['Kelas VII A kini tanpa wali kelas.'];
                        },
                      ),
                    );
                  },
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<int?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tanpa Kelas (Lepas Wali Kelas)').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Alasan perubahan (wajib, tercatat di Audit Log)'),
        'Pergantian wali kelas',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Simpan perubahan'));
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(submitted!.length, 1);
      expect(submitted!.first.path, '/master/pengguna/20');
      expect(submitted!.first.data['kelasId'], isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ADMIN (Light Mode): toggle FilterChip kelas mengirim kelasIds terbaru',
        (tester) async {
      List<AccountEditRequest>? submitted;
      const target = AccountEditTarget(
        penggunaId: 3,
        nama: 'Budi Santoso',
        username: 'admin.verif',
        role: 'ADMIN',
        isActive: true,
        adminKelas: ['VII A'],
        adminKelasIds: [1],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    showDialog<List<String>>(
                      context: context,
                      builder: (_) => EditAkunDialog(
                        target: target,
                        kelasList: sampleKelas,
                        onSubmit: (reqs) async {
                          submitted = reqs;
                          return const [];
                        },
                      ),
                    );
                  },
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Kelas VIII A'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Alasan perubahan (wajib, tercatat di Audit Log)'),
        'Penambahan kelas admin',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Simpan perubahan'));
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(submitted!.length, 1);
      expect(submitted!.first.path, '/master/pengguna/3');
      expect(submitted!.first.data['kelasIds'], [1, 3]);
      expect(tester.takeException(), isNull);
    });
  });
}
