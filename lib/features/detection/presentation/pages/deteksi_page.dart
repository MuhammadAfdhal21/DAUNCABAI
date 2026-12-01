import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/di/injection_container.dart';

import '../../domain/entities/detection_result.dart';
import '../cubit/scan_cubit.dart';
import '../cubit/scan_state.dart';

class DeteksiPage extends StatelessWidget {
  const DeteksiPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ScanCubit>(
      create: (_) => sl<ScanCubit>(),
      child: const _DeteksiView(),
    );
  }
}

class _DeteksiView extends StatefulWidget {
  const _DeteksiView();

  @override
  State<_DeteksiView> createState() => _DeteksiViewState();
}

class _DeteksiViewState extends State<_DeteksiView> {
  final ImagePicker _picker = ImagePicker();

  // ============================================================
  // MEMILIH GAMBAR
  // ============================================================

  Future<void> _pickImage(ImageSource source) async {
    final cubit = context.read<ScanCubit>();

    if (cubit.isProcessing) return;

    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 90,
      );

      if (pickedFile == null || !mounted) return;

      cubit.selectImage(File(pickedFile.path));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memilih gambar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ============================================================
  // MEMBUKA REFERENSI
  // ============================================================

  Future<void> _openReferenceUrl(String url) async {
    final uri = Uri.tryParse(url.trim());

    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('URL referensi tidak valid.')),
      );

      return;
    }

    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat membuka halaman referensi.'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal membuka referensi: $e')));
    }
  }

  // ============================================================
  // FORMAT TEKS
  // ============================================================

  String _formatDisease(String value) {
    return value.replaceAll('_', ' ');
  }

  String _formatGeminiMarkdown(String text) {
    final normalized = text.replaceAll('\r\n', '\n').trim();

    return normalized.replaceAllMapped(
      RegExp(r'^[ \t]*(\*\*)?([A-I])\.\s+(.+?)(\*\*)?[ \t]*$', multiLine: true),
      (match) {
        return '### ${match.group(2)}. ${match.group(3)!.trim()}';
      },
    );
  }

  Color _severityColor(String? severity) {
    switch (severity) {
      case 'Sehat':
      case 'Ringan':
        return Colors.green;
      case 'Sedang':
        return Colors.orange;
      case 'Berat':
        return Colors.red;
      default:
        return Colors.blueGrey;
    }
  }

  // ============================================================
  // WIDGET INFORMASI PENYAKIT
  // ============================================================

  Widget _infoSection({
    required String title,
    required String content,
    required IconData icon,
  }) {
    if (content.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.green.shade700),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SelectableText(
              content,
              style: const TextStyle(fontSize: 14, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // HASIL DETEKSI
  // ============================================================

  Widget _buildResult({
    required DetectionResult result,
    required bool historySaved,
    File? image,
  }) {
    final knowledge = result.knowledge;
    final isLowConfidence = result.isLowConfidence;
    final hasKnowledgeDetails = [
      knowledge.cause,
      knowledge.symptoms,
      knowledge.treatment,
      knowledge.prevention,
      knowledge.limitation,
      knowledge.source,
    ].any((value) => value.trim().isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),

        // HASIL KLASIFIKASI
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (image != null)
                Image.file(
                  image,
                  height: 155,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      isLowConfidence
                          ? Icons.warning_amber_rounded
                          : Icons.check_circle,
                      color: isLowConfidence ? Colors.orange : Colors.green,
                      size: 45,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Hasil Klasifikasi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 20),

                    Text(
                      isLowConfidence ? 'Prediksi sementara' : 'Penyakit Daun',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 5),

                    Text(
                      _formatDisease(result.diseaseLabel),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),

                    Text(
                      'Confidence MobileNetV2: '
                      '${result.diseaseConfidence.toStringAsFixed(2)}%',
                    ),

                    if (isLowConfidence) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Confidence di bawah 70%. Hasil belum meyakinkan. '
                          'Ambil foto ulang dengan daun terlihat jelas dan '
                          'pencahayaan yang cukup; jangan jadikan prediksi ini '
                          'sebagai diagnosis pasti.',
                          style: TextStyle(height: 1.45),
                        ),
                      ),
                    ],

                    const Divider(height: 30),

                    if (isLowConfidence)
                      const Text(
                        'Tingkat keparahan tidak ditampilkan karena hasil '
                        'klasifikasi penyakit belum meyakinkan.',
                        style: TextStyle(color: Colors.orange),
                      )
                    else ...[
                      const Text(
                        'Tingkat Keparahan',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),

                      if (result.severityLabel == null)
                        const Text('Estimasi keparahan tidak tersedia.')
                      else ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: _severityColor(
                                result.severityLabel,
                              ).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Text(
                              result.severityLabel!,
                              style: TextStyle(
                                color: _severityColor(result.severityLabel),
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          result.isHealthy
                              ? 'Kondisi sehat: RF tidak dijalankan.'
                              : 'Estimasi dari Random Forest',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        if (!isLowConfidence && hasKnowledgeDetails) ...[
          // INFORMASI PENYAKIT
          const SizedBox(height: 16),

          const Text(
            'Informasi Penyakit',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          _infoSection(
            title: 'Penyebab Penyakit',
            content: knowledge.cause,
            icon: Icons.biotech,
          ),

          _infoSection(
            title: 'Gejala',
            content: knowledge.symptoms,
            icon: Icons.visibility,
          ),

          _infoSection(
            title: 'Penanganan',
            content: knowledge.treatment,
            icon: Icons.healing,
          ),

          _infoSection(
            title: 'Pencegahan',
            content: knowledge.prevention,
            icon: Icons.shield,
          ),

          _infoSection(
            title: 'Batasan Informasi',
            content: knowledge.limitation,
            icon: Icons.info_outline,
          ),

          // REKOMENDASI GEMINI ATAU KNOWLEDGE BASE
          Card(
            color: Colors.green.shade50,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.auto_awesome, color: Colors.green),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Penjelasan dan Penanganan',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Text(
                    result.recommendationFromGemini
                        ? 'Dihasilkan oleh Gemini berdasarkan hasil model '
                              'dan Knowledge Base.'
                        : 'Panduan penanganan disediakan backend '
                              'berdasarkan Knowledge Base ChiliCare.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green.shade800,
                    ),
                  ),

                  const SizedBox(height: 14),

                  MarkdownBody(
                    data: result.recommendationText.trim().isEmpty
                        ? 'Rekomendasi belum tersedia.'
                        : _formatGeminiMarkdown(result.recommendationText),
                    selectable: true,
                    styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                        .copyWith(
                          p: const TextStyle(
                            fontSize: 15,
                            height: 1.65,
                            color: Colors.black87,
                          ),
                          h3: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade900,
                            height: 1.5,
                          ),
                          h3Padding: const EdgeInsets.only(top: 12, bottom: 6),
                          pPadding: const EdgeInsets.only(bottom: 8),
                          strong: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                          listBullet: TextStyle(
                            color: Colors.green.shade700,
                            fontSize: 15,
                          ),
                        ),
                  ),
                ],
              ),
            ),
          ),

          // SUMBER REFERENSI
          if (knowledge.source.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sumber Referensi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 10),

                    SelectableText(knowledge.source),

                    if (knowledge.sourceUrl.isNotEmpty) ...[
                      const SizedBox(height: 8),

                      InkWell(
                        onTap: () => _openReferenceUrl(knowledge.sourceUrl),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            knowledge.sourceUrl,
                            style: const TextStyle(
                              color: Colors.blue,
                              decoration: TextDecoration.underline,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],

        const SizedBox(height: 12),

        // STATUS PENYIMPANAN RIWAYAT
        Card(
          color: historySaved ? Colors.green.shade50 : Colors.orange.shade50,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  historySaved ? Icons.cloud_done : Icons.cloud_off,
                  color: historySaved ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    historySaved
                        ? 'Informasi riwayat berhasil disimpan '
                              'ke akun Firebase. Foto disimpan '
                              'secara lokal pada perangkat ini.'
                        : 'Deteksi berhasil, tetapi riwayat belum '
                              'berhasil disimpan ke Firebase. '
                              'Periksa koneksi internet dan akun.',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // MEMBANGUN TAMPILAN BERDASARKAN SCAN STATE
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Deteksi Daun Cabai'),
        centerTitle: true,
        backgroundColor: Colors.green.shade100,
      ),

      body: BlocBuilder<ScanCubit, ScanState>(
        builder: (context, state) {
          // Mengambil gambar dari state.
          File? selectedImage;

          if (state is ScanImageSelected) {
            selectedImage = state.image;
          } else if (state is ScanLoading) {
            selectedImage = state.image;
          } else if (state is ScanSuccess) {
            selectedImage = state.image;
          } else if (state is ScanUncertain) {
            selectedImage = state.image;
          } else if (state is ScanFailure) {
            selectedImage = state.image;
          }

          // Mengambil hasil deteksi.
          DetectionResult? result;
          bool historySaved = false;

          if (state is ScanSuccess) {
            result = state.result;
            historySaved = state.historySaved;
          }

          // Status loading dan error.
          final isLoading = state is ScanLoading;

          final errorMessage = state is ScanFailure ? state.message : null;
          final uncertainMessage = state is ScanUncertain
              ? state.message
              : null;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Klasifikasi Penyakit dan Tingkat Keparahan',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 8),

                const Text(
                  'MobileNetV2, Random Forest, Knowledge Base, dan '
                  'Gemini AI diproses melalui backend ChiliCare.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),

                const SizedBox(height: 24),

                if (result == null) ...[
                  // Pemilihan foto hanya ditampilkan sebelum hasil tersedia.
                  Container(
                    height: 220,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFC8D2DC)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: selectedImage != null
                        ? Image.file(selectedImage, fit: BoxFit.cover)
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 54,
                                color: Colors.blueGrey.shade400,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Unggah foto daun cabai\natau ambil langsung',
                                textAlign: TextAlign.center,
                                style: TextStyle(height: 1.4),
                              ),
                            ],
                          ),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isLoading
                              ? null
                              : () => _pickImage(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Galeri'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.green.shade800,
                            minimumSize: const Size(0, 48),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isLoading
                              ? null
                              : () => _pickImage(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Kamera'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.green.shade800,
                            minimumSize: const Size(0, 48),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  ElevatedButton.icon(
                    onPressed: selectedImage != null && !isLoading
                        ? () => context.read<ScanCubit>().analyze()
                        : null,
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Analisis Daun'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 52),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ],

                // LOADING
                if (isLoading) ...[
                  const SizedBox(height: 24),

                  const Center(child: CircularProgressIndicator()),

                  const SizedBox(height: 12),

                  const Text(
                    'Memeriksa koneksi backend dan mengirim gambar '
                    'untuk dianalisis. Proses dapat memerlukan waktu.',
                    textAlign: TextAlign.center,
                  ),
                ],

                // PESAN ERROR
                if (errorMessage != null) ...[
                  const SizedBox(height: 20),

                  Card(
                    color: Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        errorMessage,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ),
                ],

                if (uncertainMessage != null) ...[
                  const SizedBox(height: 20),
                  Card(
                    color: Colors.orange.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        uncertainMessage,
                        style: TextStyle(color: Colors.orange.shade900),
                      ),
                    ),
                  ),
                ],

                // HASIL DETEKSI
                if (result != null)
                  _buildResult(
                    result: result,
                    historySaved: historySaved,
                    image: selectedImage,
                  ),

                if (result != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.read<ScanCubit>().reset(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Deteksi Foto Lain'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.green.shade800,
                      minimumSize: const Size(0, 48),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                const Text(
                  'Hasil merupakan prediksi model AI dan bukan '
                  'diagnosis pasti. Periksa kondisi tanaman secara '
                  'langsung.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
