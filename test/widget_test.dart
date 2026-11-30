import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:dauncabai/main.dart';
import 'package:dauncabai/services/auth_service.dart';
import 'package:dauncabai/services/history_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDirectory;
  late HistoryService history;
  late AuthService authService;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp();

    Hive.init(tempDirectory.path);

    history = HistoryService();
    await history.init();

    authService = AuthService(authStateChangesOverride: Stream.value(null));
  });

  tearDown(() async {
    await history.close();
    await Hive.close();

    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  testWidgets(
    'menampilkan halaman login ketika pengguna belum login',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ChiliApp(history: history, authService: authService),
      );

      await tester.pump();

      expect(find.text('ChiliCare'), findsOneWidget);
      expect(find.text('Masuk ke akun ChiliCare'), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Daftar'), findsOneWidget);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
