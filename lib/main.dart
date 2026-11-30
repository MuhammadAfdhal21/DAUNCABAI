import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'firebase_options.dart';
import 'core/di/injection_container.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';
import 'features/auth/presentation/cubit/auth_state.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/home/presentation/pages/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Inisialisasi Firebase.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // 2. Membaca Debug Token App Check.
  const appCheckDebugToken = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');

  // 3. Inisialisasi Firebase App Check.
  await FirebaseAppCheck.instance.activate(
    providerAndroid: kReleaseMode
        ? const AndroidPlayIntegrityProvider()
        : AndroidDebugProvider(
            debugToken: appCheckDebugToken.isEmpty ? null : appCheckDebugToken,
          ),
  );

  debugPrint(
    kReleaseMode
        ? 'Firebase App Check aktif menggunakan Play Integrity.'
        : 'Firebase App Check aktif menggunakan Debug Provider.',
  );

  // 4. Inisialisasi Hive.
  await Hive.initFlutter();

  // 5. Registrasi dependency aplikasi.
  await configureDependencies();

  // 6. Ambil dependency dari GetIt.
  runApp(const ChiliApp());
}

class ChiliApp extends StatelessWidget {
  const ChiliApp({super.key, this.authCubit});

  final AuthCubit? authCubit;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthCubit>(
      create: (_) => authCubit ?? sl<AuthCubit>(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'ChiliCare',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
          useMaterial3: true,
        ),
        home: const AuthGate(),
      ),
    );
  }
}

// Mengatur halaman berdasarkan status autentikasi.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        if (!authState.initialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Colors.green)),
          );
        }

        final user = authState.user;

        if (user == null) {
          return const LoginPage();
        }

        return const HomePage();
      },
    );
  }
}
