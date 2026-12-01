import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/welcome_cubit.dart';

class WelcomeIntroPage extends StatefulWidget {
  const WelcomeIntroPage({super.key, required this.onStartDetection});

  final VoidCallback onStartDetection;

  @override
  State<WelcomeIntroPage> createState() => _WelcomeIntroPageState();
}

class _WelcomeIntroPageState extends State<WelcomeIntroPage> {
  final _controller = PageController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _continue(BuildContext context, WelcomeSlide slide) {
    if (slide == WelcomeSlide.brand) {
      context.read<WelcomeCubit>().nextPage();
      _controller.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onStartDetection();
    }
  }

  @override
  Widget build(BuildContext context) {
    final darkGreen = Colors.green.shade900;
    return BlocBuilder<WelcomeCubit, WelcomeSlide>(
      builder: (context, slide) => Scaffold(
        backgroundColor: const Color(0xFFFAFCF9),
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: widget.onStartDetection,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right, size: 19),
                  label: const Text('Lewati'),
                  style: TextButton.styleFrom(foregroundColor: darkGreen),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: context.read<WelcomeCubit>().setPage,
                  children: const [_BrandSlide(), _FeaturesSlide()],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 10, 28, 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        WelcomeSlide.values.length,
                        (index) => AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: index == slide.index ? 22 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: index == slide.index
                                ? Colors.green.shade700
                                : Colors.green.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _continue(context, slide),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: Text(
                          slide == WelcomeSlide.brand
                              ? 'Lanjut'
                              : 'Mulai Sekarang',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: widget.onStartDetection,
                      child: const Text('Saya sudah punya akun? Masuk'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandSlide extends StatelessWidget {
  const _BrandSlide();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(),
          Container(
            width: 250,
            height: 235,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(120),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.green.shade50, Colors.green.shade100],
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: 28,
                  top: 25,
                  child: Icon(
                    Icons.eco,
                    color: Colors.green.shade100,
                    size: 62,
                  ),
                ),
                Positioned(
                  right: 24,
                  bottom: 23,
                  child: Icon(
                    Icons.eco,
                    color: Colors.green.shade200,
                    size: 52,
                  ),
                ),
                Image.asset(
                  'assets/images/chilicare_leaf_logo.png',
                  width: 208,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      Icon(Icons.eco, color: Colors.green.shade700, size: 112),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          Text(
            'Deteksi & Penanganan\nPenyakit Daun Cabai',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.green.shade900,
              fontSize: 21,
              height: 1.3,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Kenali kondisi tanaman cabai dan temukan informasi penanganan dalam satu aplikasi.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, height: 1.5),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _FeaturesSlide extends StatelessWidget {
  const _FeaturesSlide();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(26, 8, 26, 12),
      child: Column(
        children: [
          Container(
            height: 148,
            width: 200,
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.document_scanner,
                  size: 88,
                  color: Colors.green.shade300,
                ),
                Positioned(
                  right: 35,
                  bottom: 30,
                  child: CircleAvatar(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.green.shade800,
                    child: const Icon(Icons.search),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Kenali Kondisi\nDaun Cabai',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.green.shade900,
              fontSize: 22,
              height: 1.2,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Dengan ChiliCare, Anda dapat mengenali kondisi daun cabai dan memperoleh panduan awal dari foto.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, height: 1.4),
          ),
          const SizedBox(height: 16),
          Row(
            children: const [
              Expanded(
                child: _IntroFeature(
                  icon: Icons.camera_alt,
                  title: 'Deteksi\nFoto',
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _IntroFeature(
                  icon: Icons.local_florist,
                  title: 'Rekomendasi\nPenanganan',
                ),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _IntroFeature(
                  icon: Icons.verified_user,
                  title: 'Solusi\nTerbaik',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Hasil merupakan panduan awal, bukan diagnosis laboratorium.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _IntroFeature extends StatelessWidget {
  const _IntroFeature({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 102),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.shade100),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.green.shade800, size: 25),
          const SizedBox(height: 7),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
