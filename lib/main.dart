import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'firebase_options.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';
import 'services/auth_service.dart';
import 'services/history_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Inisialisasi Firebase.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // 2. Mengambil Debug Token khusus pengembangan.
  // Token tidak ditulis langsung di dalam source code.
  const appCheckDebugToken = String.fromEnvironment('APP_CHECK_DEBUG_TOKEN');

  // 3. Inisialisasi Firebase App Check.
  // Debug build menggunakan Debug Provider.
  // Release build menggunakan Play Integrity.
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

  // 4. Inisialisasi penyimpanan lokal Hive.
  await Hive.initFlutter();

  // 5. Inisialisasi layanan riwayat.
  final history = HistoryService();
  await history.init();

  // 6. Inisialisasi layanan autentikasi.
  final authService = AuthService();

  // 7. Menjalankan aplikasi.
  runApp(ChiliApp(history: history, authService: authService));
}

class ChiliApp extends StatelessWidget {
  final HistoryService history;
  final AuthService authService;

  const ChiliApp({super.key, required this.history, required this.authService});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ChiliCare',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: AuthGate(history: history, authService: authService),
    );
  }
}

// Mengatur halaman berdasarkan status login pengguna.
class AuthGate extends StatelessWidget {
  final HistoryService history;
  final AuthService authService;

  const AuthGate({super.key, required this.history, required this.authService});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        // Menunggu status autentikasi Firebase.
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator(color: Colors.green)),
          );
        }

        // Menangani kesalahan autentikasi.
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 45,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Gagal memeriksa status akun.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () async {
                        try {
                          await FirebaseAuth.instance.currentUser?.reload();
                        } catch (e) {
                          debugPrint('Gagal memuat ulang akun: $e');
                        }
                      },
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Mengambil pengguna yang sedang aktif.
        final user = snapshot.data;

        // Jika belum login, tampilkan LoginPage.
        if (user == null) {
          return LoginPage(authService: authService);
        }

        // Jika sudah login, tampilkan HomePage.
        return HomePage(history: history, authService: authService);
      },
    );
  }
}
