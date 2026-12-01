import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../cubit/home_cubit.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';

import '../../../detection/presentation/pages/deteksi_page.dart';
import '../../../history/presentation/pages/history_page.dart';
import '../../../auth/presentation/pages/profile_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocProvider(create: (_) => sl<HomeCubit>(), child: const _HomeShell());
}

class _HomeShell extends StatelessWidget {
  const _HomeShell();

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Akun'),
        content: const Text(
          'Apakah kamu yakin ingin keluar dari akun ChiliCare?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (shouldLogout != true || !context.mounted) return;
    try {
      await context.read<AuthCubit>().logout();
      if (!context.mounted) return;
      final error = context.read<AuthCubit>().state.error;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), backgroundColor: Colors.red),
        );
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal logout. Silakan coba kembali.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      // Setiap tab memiliki ScaffoldMessenger sendiri.
      ScaffoldMessenger(
        child: BerandaContent(
          onStartDetection: () =>
              context.read<HomeCubit>().selectTab(HomeTab.detection),
          onOpenHistory: () =>
              context.read<HomeCubit>().selectTab(HomeTab.history),
          onOpenProfile: () =>
              context.read<HomeCubit>().selectTab(HomeTab.profile),
          onLogout: () => _confirmLogout(context),
        ),
      ),

      ScaffoldMessenger(child: const DeteksiPage()),

      const ScaffoldMessenger(child: HistoryPage()),

      const ScaffoldMessenger(child: ProfilePage()),
    ];

    return BlocBuilder<HomeCubit, HomeTab>(
      builder: (context, selectedTab) => Scaffold(
        body: IndexedStack(index: selectedTab.index, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedTab.index,
          onDestinationSelected: (index) {
            if (index >= 0 && index < HomeTab.values.length) {
              context.read<HomeCubit>().selectTab(HomeTab.values[index]);
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.document_scanner_outlined),
              selectedIcon: Icon(Icons.document_scanner),
              label: 'Deteksi',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history),
              label: 'Riwayat',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// BERANDA CONTENT
// ============================================================

class BerandaContent extends StatelessWidget {
  final VoidCallback onStartDetection;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenProfile;
  final VoidCallback onLogout;

  const BerandaContent({
    super.key,
    required this.onStartDetection,
    required this.onOpenHistory,
    required this.onOpenProfile,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final displayName = context.watch<AuthCubit>().state.user?.displayName;
    final normalizedName = displayName?.trim() ?? '';
    final greetingName = normalizedName.isNotEmpty
        ? normalizedName.split(' ').first
        : 'Pengguna';
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Halo, $greetingName!',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: onLogout,
            icon: const Icon(Icons.logout, color: Colors.red),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER BERANDA.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x160E3A22),
                    blurRadius: 16,
                    offset: Offset(0, 7),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  children: [
                    Positioned(
                      right: -25,
                      top: -20,
                      bottom: -25,
                      child: Icon(
                        Icons.eco,
                        size: 210,
                        color: Colors.green.shade50,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          Text(
                            'Mari jaga kesehatan daun cabai bersama ChiliCare.',
                            style: TextStyle(
                              color: Colors.green.shade900,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.tonalIcon(
                            onPressed: onStartDetection,
                            icon: const Icon(
                              Icons.camera_alt_outlined,
                              size: 18,
                            ),
                            label: const Text('Mulai Deteksi'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.green.shade800,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 42),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'MobileNetV2 mengenali kondisi daun, Random Forest memperkirakan kelas keparahan, dan ChiliCare menyediakan penjelasan penanganan.',
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: Colors.green.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'Fitur ChiliCare',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 15),

            _featureCard(
              icon: Icons.document_scanner,
              title: 'Deteksi Penyakit',
              description:
                  'Identifikasi penyakit daun cabai melalui '
                  'foto dari kamera atau galeri.',
              onTap: onStartDetection,
            ),

            _featureCard(
              icon: Icons.analytics_outlined,
              title: 'Klasifikasi Keparahan',
              description:
                  'Menentukan tingkat keparahan penyakit '
                  'menggunakan Random Forest.',
              onTap: onStartDetection,
            ),

            _featureCard(
              icon: Icons.auto_awesome,
              title: 'Rekomendasi Penanganan',
              description:
                  'Mendapatkan rekomendasi dari Gemini yang '
                  'mengacu pada Knowledge Base backend.',
              onTap: onStartDetection,
            ),

            _featureCard(
              icon: Icons.history,
              title: 'Riwayat Deteksi',
              description:
                  'Melihat hasil deteksi yang tersimpan '
                  'di akun Firebase berdasarkan identitas pengguna.',
              onTap: onOpenHistory,
            ),

            _featureCard(
              icon: Icons.person_outline,
              title: 'Profil Pengguna',
              description: 'Melihat dan mengelola informasi akun ChiliCare.',
              onTap: onOpenProfile,
            ),

            const SizedBox(height: 12),

            // INFORMASI SISTEM.
            Card(
              color: Colors.green.shade50,
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Foto deteksi dikirim ke backend ChiliCare. Backend '
                  'menjalankan klasifikasi MobileNetV2, estimasi '
                  'keparahan Random Forest, pencarian Knowledge Base, '
                  'dan pembuatan rekomendasi Gemini. Deteksi memerlukan '
                  'koneksi ke backend. Fitur akun dan riwayat Firebase '
                  'masih tersedia sebagai fitur tambahan aplikasi.',
                  style: TextStyle(height: 1.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Kartu fitur beranda.
  Widget _featureCard({
    required IconData icon,
    required String title,
    required String description,
    required VoidCallback onTap,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          backgroundColor: Colors.green.shade50,
          child: Icon(icon, color: Colors.green.shade800),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(description),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
