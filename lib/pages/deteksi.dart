import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/chili_classifier.dart';
import '../services/gemini_service.dart';
import '../services/knowledge_base_service.dart';
import '../services/recommendation_service.dart';
import '../services/history_service.dart';

class DeteksiPage extends StatefulWidget {
  final HistoryService history;

  const DeteksiPage({super.key, required this.history});

  @override
  State<DeteksiPage> createState() => _DeteksiPageState();
}

class _DeteksiPageState extends State<DeteksiPage> {
  final ChiliClassifier _classifier = ChiliClassifier();
  final ImagePicker _picker = ImagePicker();
  final KnowledgeBaseService _knowledgeBase = KnowledgeBaseService();

  late final GeminiService _gemini;
  late final RecommendationService _recommendations;

  File? _selectedImage;
  ChiliApiResult? _result;

  bool _loading = false;
  String? _error;
  String? _localModelError;
  String? _knowledgeBaseError;
  bool? _recommendationFromGemini;
  bool _historySaved = false;

  late final Future<void> _localModelInitialization;

  @override
  void initState() {
    super.initState();

    _gemini = GeminiService(
      apiKey: const String.fromEnvironment('GEMINI_API_KEY'),
    );

    _recommendations = RecommendationService(
      knowledgeBase: _knowledgeBase,
      gemini: _gemini,
    );

    _localModelInitialization = _initializeLocalServices();
  }

  // Memuat model CNN, Random Forest, dan Knowledge Base lokal.
  Future<void> _initializeLocalServices() async {
    try {
      await _classifier.loadModel();
    } catch (e, stackTrace) {
      debugPrint('Gagal memuat model lokal: $e');
      debugPrintStack(stackTrace: stackTrace);
      _localModelError = e.toString();
    }

    try {
      await _knowledgeBase.load();
    } catch (e, stackTrace) {
      debugPrint('Gagal memuat Knowledge Base: $e');
      debugPrintStack(stackTrace: stackTrace);
      _knowledgeBaseError = e.toString();
    }

    if (mounted) {
      setState(() {});
    }
  }

  // Membuka tautan sumber referensi.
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

  // Memilih gambar dari galeri atau kamera.
  Future<void> _pickImage(ImageSource source) async {
    if (_loading) return;

    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 90,
      );

      if (pickedFile == null || !mounted) return;

      setState(() {
        _selectedImage = File(pickedFile.path);
        _result = null;
        _error = null;
        _recommendationFromGemini = null;
        _historySaved = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Gagal memilih gambar: $e';
      });
    }
  }

  // Proses deteksi penyakit dan penyimpanan riwayat.
  Future<void> _detectImage() async {
    if (_selectedImage == null || _loading) return;

    setState(() {
      _loading = true;
      _result = null;
      _error = null;
      _historySaved = false;
    });

    try {
      // Memastikan model dan Knowledge Base sudah siap.
      await _localModelInitialization;

      if (!_classifier.isReady) {
        throw StateError(
          'Model CNN/Random Forest lokal belum siap: '
          '${_localModelError ?? 'status model tidak diketahui.'}',
        );
      }

      if (_knowledgeBaseError != null) {
        throw StateError('Knowledge Base gagal dimuat: $_knowledgeBaseError');
      }

      // 1. Prediksi CNN dan Random Forest secara lokal.
      final imageFile = _selectedImage!;
      final prediction = await _classifier.predict(imageFile);

      final severity =
          prediction.severityLabel ?? 'Tidak berlaku (daun terdeteksi sehat)';

      // 2. Mengambil informasi Knowledge Base dan rekomendasi Gemini.
      // Jika Gemini gagal, RecommendationService menggunakan
      // rekomendasi lokal dari Knowledge Base.
      final recommendation = await _recommendations.getRecommendation(
        predictedLabel: prediction.diseaseLabel,
        diseaseConfidence: prediction.diseaseConfidence,
        predictedSeverity: severity,
        severityScore: prediction.severityConfidence,
      );

      // 3. Menggabungkan hasil klasifikasi dan informasi penyakit.
      final result = ChiliApiResult.fromLocalPredictionWithKnowledge(
        prediction: prediction,
        knowledge: recommendation.knowledge,
        recommendation: recommendation.text,
      );

      // 4. Menyimpan hasil deteksi ke Firestore berdasarkan UID.
      // Foto disalin ke penyimpanan lokal perangkat melalui HistoryService.
      try {
        await widget.history.save(
          imagePath: imageFile.path,
          diseaseLabel: prediction.diseaseLabel,
          diseaseConfidence: prediction.diseaseConfidence,
          severityLabel: severity,
          recommendation: recommendation.text,
          knowledge: result.knowledgeBase,
        );

        _historySaved = true;

        debugPrint('Riwayat berhasil disimpan ke akun Firebase.');
      } catch (historyError, stackTrace) {
        _historySaved = false;

        // Kegagalan penyimpanan tidak membatalkan hasil deteksi.
        debugPrint('Gagal menyimpan riwayat ke Firebase: $historyError');

        debugPrintStack(stackTrace: stackTrace);
      }

      if (!mounted) return;

      setState(() {
        _result = result;
        _recommendationFromGemini = recommendation.fromGemini;
        _loading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('Proses deteksi gagal: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String _formatDisease(String value) {
    return value.replaceAll('_', ' ');
  }

  // Merapikan judul bagian rekomendasi Gemini.
  // Contoh: A. Hasil Klasifikasi menjadi heading Markdown.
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

  // Widget untuk menampilkan informasi penyakit.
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

  // Menampilkan hasil CNN, Random Forest,
  // Knowledge Base, dan rekomendasi Gemini.
  Widget _buildResult(ChiliApiResult result) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),

        // HASIL KLASIFIKASI
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 45),
                const SizedBox(height: 12),

                const Text(
                  'Hasil Klasifikasi',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Penyakit Daun',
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
                  'Confidence CNN: '
                  '${result.diseaseConfidence.toStringAsFixed(2)}%',
                ),

                const Divider(height: 30),

                const Text(
                  'Tingkat Keparahan',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),

                const SizedBox(height: 8),

                if (result.isHealthy)
                  const Text(
                    'Daun terdeteksi sehat. Prediksi tingkat '
                    'keparahan tidak dilakukan.',
                    style: TextStyle(color: Colors.green),
                  )
                else ...[
                  Text(
                    result.severityLabel ?? '-',
                    style: TextStyle(
                      color: _severityColor(result.severityLabel),
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  const Text(
                    'Hasil prediksi Random Forest',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ],
            ),
          ),
        ),

        // INFORMASI PENYAKIT DARI KNOWLEDGE BASE
        const SizedBox(height: 16),

        const Text(
          'Informasi Penyakit',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 12),

        _infoSection(
          title: 'Penyebab Penyakit',
          content: result.cause,
          icon: Icons.biotech,
        ),

        _infoSection(
          title: 'Gejala',
          content: result.symptoms,
          icon: Icons.visibility,
        ),

        _infoSection(
          title: 'Penanganan',
          content: result.treatment,
          icon: Icons.healing,
        ),

        _infoSection(
          title: 'Pencegahan',
          content: result.prevention,
          icon: Icons.shield,
        ),

        _infoSection(
          title: 'Batasan Informasi',
          content: result.limitation,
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
                        'Rekomendasi Penanganan',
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
                  _recommendationFromGemini == true
                      ? 'Dihasilkan oleh Gemini berdasarkan hasil model dan Knowledge Base.'
                      : 'Panduan penanganan menggunakan Knowledge Base lokal ChiliCare.',
                  style: TextStyle(fontSize: 12, color: Colors.green.shade800),
                ),

                const SizedBox(height: 14),

                // Menampilkan jawaban Gemini dalam format Markdown.
                MarkdownBody(
                  data: result.geminiRecommendation.trim().isEmpty
                      ? 'Rekomendasi belum tersedia.'
                      : _formatGeminiMarkdown(result.geminiRecommendation),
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
        if (result.source.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Sumber Referensi',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 10),

                  SelectableText(result.source),

                  if (result.sourceUrl.isNotEmpty) ...[
                    const SizedBox(height: 8),

                    InkWell(
                      onTap: () => _openReferenceUrl(result.sourceUrl),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          result.sourceUrl,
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

        const SizedBox(height: 12),

        // INFORMASI PENYIMPANAN RIWAYAT
        Card(
          color: _historySaved ? Colors.green.shade50 : Colors.orange.shade50,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  _historySaved ? Icons.cloud_done : Icons.cloud_off,
                  color: _historySaved ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _historySaved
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

  @override
  void dispose() {
    _localModelInitialization.whenComplete(() {
      _classifier.close();
      _gemini.close();
    });

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Deteksi Daun Cabai'),
        centerTitle: true,
        backgroundColor: Colors.green.shade100,
      ),

      body: SingleChildScrollView(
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
              'Sistem deteksi menggunakan CNN, Random Forest, '
              'Knowledge Base, dan Gemini AI.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),

            const SizedBox(height: 24),

            // PREVIEW FOTO
            Container(
              height: 280,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: _selectedImage != null
                  ? Image.file(_selectedImage!, fit: BoxFit.contain)
                  : const Icon(Icons.image, size: 90, color: Colors.grey),
            ),

            const SizedBox(height: 20),

            // PILIH DARI GALERI
            ElevatedButton.icon(
              onPressed: _loading
                  ? null
                  : () => _pickImage(ImageSource.gallery),
              icon: const Icon(Icons.photo_library),
              label: const Text('Pilih dari Galeri'),
            ),

            const SizedBox(height: 10),

            // AMBIL DARI KAMERA
            ElevatedButton.icon(
              onPressed: _loading ? null : () => _pickImage(ImageSource.camera),
              icon: const Icon(Icons.camera_alt),
              label: const Text('Ambil Foto Kamera'),
            ),

            const SizedBox(height: 16),

            // TOMBOL DETEKSI
            ElevatedButton.icon(
              onPressed: _selectedImage != null && !_loading
                  ? _detectImage
                  : null,
              icon: const Icon(Icons.search),
              label: const Text('Deteksi Penyakit'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),

            // LOADING
            if (_loading) ...[
              const SizedBox(height: 24),

              const Center(child: CircularProgressIndicator()),

              const SizedBox(height: 12),

              const Text(
                'CNN dan Random Forest memproses gambar di '
                'perangkat. Gemini digunakan untuk menyusun '
                'rekomendasi jika internet tersedia.',
                textAlign: TextAlign.center,
              ),
            ],

            // PESAN ERROR
            if (_error != null) ...[
              const SizedBox(height: 20),

              Card(
                color: Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              ),
            ],

            // HASIL DETEKSI
            if (_result != null) _buildResult(_result!),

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
      ),
    );
  }
}
