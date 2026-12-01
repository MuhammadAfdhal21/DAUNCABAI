import 'package:flutter/material.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, required this.onStartDetection});

  final VoidCallback onStartDetection;

  @override
  Widget build(BuildContext context) {
    final green = Colors.green.shade800;

    return Scaffold(
      backgroundColor: Colors.green.shade50,
      appBar: AppBar(
        backgroundColor: Colors.green.shade50,
        title: const Text(
          'ChiliCare',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton(
            onPressed: onStartDetection,
            child: const Text('Masuk'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.green.shade700, Colors.green.shade900],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Image.asset(
                            'assets/images/chilicare_leaf_logo.png',
                            height: 92,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  Icons.eco,
                                  color: Colors.white,
                                  size: 76,
                                ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Kenali kondisi daun cabai lebih mudah',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 27,
                            height: 1.15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'ChiliCare membantu mengidentifikasi penyakit atau '
                          'gangguan pada daun cabai dari foto, memperkirakan '
                          'tingkat keparahan, dan memberikan informasi '
                          'penanganan yang mudah dipahami.',
                          style: TextStyle(
                            color: Colors.white,
                            height: 1.5,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: onStartDetection,
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: const Text('Mulai Deteksi'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: green,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        const Center(
                          child: Text(
                            'Anda akan diminta masuk atau membuat akun untuk melanjutkan.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Fitur yang tersedia',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: green,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const _FeatureTile(
                    icon: Icons.document_scanner_outlined,
                    title: 'Deteksi dari foto',
                    description:
                        'Ambil foto daun dengan kamera atau pilih gambar dari galeri.',
                  ),
                  const _FeatureTile(
                    icon: Icons.spa_outlined,
                    title: 'Klasifikasi kondisi daun',
                    description:
                        'Mengenali enam kelas kondisi daun cabai menggunakan model MobileNetV2.',
                  ),
                  const _FeatureTile(
                    icon: Icons.monitor_heart_outlined,
                    title: 'Estimasi keparahan',
                    description:
                        'Untuk daun yang terindikasi sakit, Random Forest memperkirakan kelas Ringan, Sedang, atau Berat.',
                  ),
                  const _FeatureTile(
                    icon: Icons.auto_awesome_outlined,
                    title: 'Informasi dan saran penanganan',
                    description:
                        'Penjelasan memakai knowledge base pertanian dan dapat dilengkapi Gemini.',
                  ),
                  const _FeatureTile(
                    icon: Icons.history_outlined,
                    title: 'Riwayat dan profil',
                    description:
                        'Setelah masuk, hasil deteksi tersimpan di akun dan dapat dilihat kembali.',
                  ),
                  const SizedBox(height: 10),
                  Card(
                    color: Colors.amber.shade50,
                    child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Hasil ChiliCare merupakan panduan awal berdasarkan foto, '
                        'bukan diagnosis laboratorium. Pastikan foto daun fokus '
                        'dan mendapat pencahayaan yang cukup.',
                        style: TextStyle(height: 1.45),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: Colors.green.shade100,
          foregroundColor: Colors.green.shade800,
          child: Icon(icon),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(description),
        ),
      ),
    );
  }
}
