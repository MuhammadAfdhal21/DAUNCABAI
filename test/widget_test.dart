import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:dauncabai/main.dart';
import 'package:dauncabai/services/auth_service.dart';
import 'package:dauncabai/services/history_service.dart';

void main() {
  testWidgets('menampilkan halaman login ketika pengguna belum login', (
    WidgetTester tester,
  ) async {
    // Menyiapkan penyimpanan Hive sementara.
    final tempDirectory = await Directory.systemTemp.createTemp();

    Hive.init(tempDirectory.path);

    final history = HistoryService();
    await history.init();

    // Simulasi pengguna yang belum login.
    // Tidak membutuhkan koneksi Firebase sungguhan.
    final authService = AuthService(
      authStateChangesOverride: Stream.value(null),
    );

    addTearDown(() async {
      await history.close();
      await Hive.close();
      await tempDirectory.delete(recursive: true);
    });

    // Menjalankan aplikasi.
    await tester.pumpWidget(
      ChiliApp(history: history, authService: authService),
    );

    // Menunggu perubahan status autentikasi.
    await tester.pump();
    await tester.pump();

    // Memastikan pengguna diarahkan ke halaman Login.
    expect(find.text('ChiliCare'), findsOneWidget);
    expect(find.text('Masuk ke akun ChiliCare'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Daftar'), findsOneWidget);
  });
}
