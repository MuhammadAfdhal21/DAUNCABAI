
import 'package:flutter/material.dart';

import '../services/history_service.dart';
import '../services/auth_service.dart';

import 'deteksi.dart';
import 'history_page.dart';
import 'profile_page.dart';

class HomePage extends StatefulWidget {
  final HistoryService history;
  final AuthService authService;

  const HomePage({
    super.key,
    required this.history,
    required this.authService,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;

  // Instance halaman dipertahankan selama HomePage aktif.
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();

    _pages = [
      // Setiap tab memiliki ScaffoldMessenger sendiri.
      ScaffoldMessenger(
        child: BerandaContent(
          onStartDetection: () => _changePage(1),
          onOpenHistory: () => _changePage(2),
          onOpenProfile: () => _changePage(3),
          onLogout: _confirmLogout,
        ),
      ),

      ScaffoldMessenger(
        child: DeteksiPage(
          history: widget.history,
        ),
      ),

      ScaffoldMessenger(
        child: HistoryPage(
          historyService: widget.history,
        ),
      ),

      ScaffoldMessenger(
        child: ProfilePage(
          authService: widget.authService,
        ),
      ),
    ];
  }

  // Mengubah tab halaman.
  void _changePage(int index) {
    if (!mounted || index < 0 || index >= _pages.length) {
      return;
    }

    if (_selectedIndex == index) return;

    setState(() {
      _selectedIndex = index;
    });
  }

  // Konfirmasi sebelum logout.
  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Keluar dari Akun'),
          content: const Text(
            'Apakah kamu yakin ingin keluar dari akun ChiliCare?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true || !mounted) return;

    try {
      await widget.authService.logout();

      // AuthGate akan mendeteksi perubahan status login
      // dan menampilkan LoginPage.
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Gagal logout. Silakan coba kembali.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _changePage,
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
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ChiliCare',
          style: TextStyle(
            color: Colors.green,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: onLogout,
            icon: const Icon(
              Icons.logout,
              color: Colors.red,
            ),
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
                color: Colors.green.shade700,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.eco,
                    color: Colors.white,
                    size: 45,
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    'Selamat Datang di ChiliCare',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Aplikasi untuk mendeteksi penyakit daun '
                    'cabai menggunakan CNN dan mengklasifikasikan '
                    'tingkat keparahannya menggunakan Random Forest.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onStartDetection,
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Mulai Deteksi'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.green.shade800,
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            const Text(
              'Fitur ChiliCare',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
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
                  'Mendapatkan rekomendasi penanganan '
                  'melalui Gemini dan Knowledge Base.',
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
              description:
                  'Melihat dan mengelola informasi akun ChiliCare.',
              onTap: onOpenProfile,
            ),

            const SizedBox(height: 12),

            // INFORMASI SISTEM.
            Card(
              color: Colors.green.shade50,
              child: const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'CNN, Random Forest, dan Knowledge Base '
                  'berjalan secara lokal di perangkat. '
                  'Gemini menggunakan Firebase AI Logic dan '
                  'membutuhkan koneksi internet. Akun dan profil '
                  'pengguna dikelola melalui Firebase Authentication '
                  'dan Firestore. Informasi riwayat disimpan di '
                  'Firestore berdasarkan UID pengguna, sedangkan '
                  'foto riwayat disimpan secara lokal pada perangkat.',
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
          child: Icon(
            icon,
            color: Colors.green.shade800,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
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
