import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'firebase_options.dart';
import 'core/di/injection_container.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';
import 'features/auth/presentation/cubit/auth_gate_cubit.dart';
import 'features/auth/presentation/cubit/auth_state.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/home/presentation/pages/home_page.dart';
import 'features/home/presentation/pages/welcome_intro_page.dart';
import 'features/home/presentation/cubit/welcome_cubit.dart';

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
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF188038),
            surface: const Color(0xFFFAFCF9),
          ),
          scaffoldBackgroundColor: const Color(0xFFFAFCF9),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFFFAFCF9),
            foregroundColor: Color(0xFF173E2B),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            centerTitle: false,
          ),
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 1,
            shadowColor: const Color(0x1A17442F),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xFFE6EEE6)),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFDCE7DD)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFDCE7DD)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Color(0xFF188038),
                width: 1.5,
              ),
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF188038),
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: Colors.white,
            indicatorColor: const Color(0xFFDFF2D8),
            elevation: 8,
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? const Color(0xFF187538)
                    : const Color(0xFF66736A),
              );
            }),
          ),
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
  Widget build(BuildContext context) => BlocProvider<AuthGateCubit>(
    create: (_) => AuthGateCubit(),
    child: const _AuthGateView(),
  );
}

class _AuthGateView extends StatelessWidget {
  const _AuthGateView();

  @override
  Widget build(BuildContext context) => BlocListener<AuthCubit, AuthState>(
    listener: (context, state) {
      if (state.user != null) context.read<AuthGateCubit>().showWelcome();
    },
    child: BlocBuilder<AuthCubit, AuthState>(
      builder: (context, authState) {
        if (!authState.initialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Colors.green)),
          );
        }

        final user = authState.user;

        if (user == null) {
          if (context.watch<AuthGateCubit>().state == AuthGateScreen.login) {
            return LoginPage(onBack: context.read<AuthGateCubit>().showWelcome);
          }

          return BlocProvider<WelcomeCubit>(
            create: (_) => WelcomeCubit(),
            child: WelcomeIntroPage(
              onStartDetection: context.read<AuthGateCubit>().showLogin,
            ),
          );
        }

        return const HomePage();
      },
    ),
  );
}
