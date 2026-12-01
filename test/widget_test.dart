import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:dauncabai/main.dart';
import 'package:dauncabai/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:dauncabai/features/auth/domain/usecases/auth_use_cases.dart';
import 'package:dauncabai/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:dauncabai/features/auth/data/datasources/firebase_auth_data_source.dart';
import 'package:dauncabai/features/history/data/datasources/history_data_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDirectory;
  late HistoryDataSource history;
  late FirebaseAuthDataSource authService;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp();

    Hive.init(tempDirectory.path);

    history = HistoryDataSource();
    await history.init();

    authService = FirebaseAuthDataSource(
      authStateChangesOverride: Stream.value(null),
    );
  });

  tearDown(() async {
    await history.close();
    await Hive.close();

    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  testWidgets(
    'menampilkan pengenalan sebelum login diminta untuk deteksi',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ChiliApp(
          authCubit: AuthCubit(AuthUseCases(AuthRepositoryImpl(authService))),
        ),
      );

      await tester.pump();

      expect(
        find.text('Deteksi & Penanganan\nPenyakit Daun Cabai'),
        findsOneWidget,
      );
      expect(find.text('Mulai Sekarang'), findsNothing);

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text('Mulai Sekarang'), findsOneWidget);

      await tester.tap(find.text('Mulai Sekarang'));
      await tester.pumpAndSettle();
      expect(find.text('Masuk ke akun ChiliCare'), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Daftar'), findsOneWidget);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
