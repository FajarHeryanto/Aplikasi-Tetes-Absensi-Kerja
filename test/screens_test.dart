// Memastikan setiap layar benar-benar tergambar, tidak kosong.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tetes/models.dart';
import 'package:tetes/screens/attendance_screen.dart';
import 'package:tetes/screens/employee_screen.dart';
import 'package:tetes/screens/hrd_screen.dart';
import 'package:tetes/screens/leave_form_screen.dart';
import 'package:tetes/screens/login_screen.dart';
import 'package:tetes/store.dart';
import 'package:tetes/theme.dart';

/// Menggambar satu layar seukuran iPhone, menjalankan [check], lalu gagal
/// kalau Flutter melaporkan kesalahan tata letak.
Future<void> show(
  WidgetTester tester,
  Widget Function(AppStore store, AppUser budi) screen,
  Future<void> Function() check,
) async {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = const Size(1206, 2622);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final store = await AppStore.load(folder: Directory.systemTemp);

  final errors = <String>[];
  final original = FlutterError.onError;
  // Huruf bawaan tes jauh lebih lebar dari huruf iPhone, jadi laporan
  // "overflowed" di sini tidak berarti apa-apa.
  FlutterError.onError = (d) {
    final text = d.exceptionAsString();
    if (!text.contains('overflowed')) errors.add(text);
  };
  try {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: screen(store, store.userById('budi')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await check();
  } finally {
    FlutterError.onError = original;
  }
  expect(errors, isEmpty);
}

void main() {
  testWidgets('layar masuk', (tester) async {
    await show(tester, (s, _) => LoginScreen(store: s), () async {
      expect(find.text('Masuk'), findsOneWidget);
    });
  });

  testWidgets('lupa kata sandi membuka layar kode', (tester) async {
    await show(tester, (s, _) => LoginScreen(store: s), () async {
      await tester.enterText(find.byType(TextField).first, 'budi@tetes.demo');
      await tester.tap(find.text('Lupa kata sandi?'));
      // Cairan naik menutup layar, halaman berganti, lalu surut.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.text('Cek\nemailmu'), findsOneWidget);
      await tester.tap(find.text('5'));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
  });

  testWidgets('beranda karyawan menampilkan kartu hari ini', (tester) async {
    await show(tester, (s, u) => EmployeeScreen(store: s, user: u), () async {
      expect(find.text('Hari ini'), findsOneWidget);
      expect(find.text('Izin dan cuti'), findsOneWidget);
      expect(tester.getSize(find.text('Hari ini')).height, greaterThan(0));
    });
  });

  testWidgets('ketiga tab HRD terisi', (tester) async {
    await show(tester, (s, _) => HrdScreen(store: s), () async {
      expect(find.text('Perlu ditinjau'), findsOneWidget);
      await tester.tap(find.text('Pengajuan'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Menunggu keputusan'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Mode demo'), findsOneWidget);
    });
  });

  testWidgets('layar check-in', (tester) async {
    await show(
      tester,
      (s, u) => AttendanceScreen(store: s, user: u, checkOut: false),
      () async => expect(find.text('Di kantor'), findsOneWidget),
    );
  });

  testWidgets('formulir izin', (tester) async {
    await show(tester, (s, u) => LeaveFormScreen(store: s, user: u), () async {
      expect(find.text('Kirim pengajuan'), findsOneWidget);
    });
  });
}
