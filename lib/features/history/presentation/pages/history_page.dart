import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../cubit/history_cubit.dart';
import '../cubit/history_state.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<HistoryCubit>()..watch(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Riwayat Deteksi'), centerTitle: true),
        body: BlocBuilder<HistoryCubit, HistoryState>(
          builder: (context, state) {
            if (state.status == HistoryStatus.failure) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Gagal memuat riwayat: ${state.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (state.status == HistoryStatus.loading ||
                state.status == HistoryStatus.initial) {
              return const Center(child: CircularProgressIndicator());
            }

            final documents = state.items;

            if (documents.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.history, size: 70, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'Belum ada riwayat deteksi',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Hasil deteksi akan tersimpan di akun kamu.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: documents.length,
              itemBuilder: (context, index) {
                final document = documents[index];
                final data = document.data;
                final historyId = document.id;
                final imagePath = document.imagePath;

                final disease =
                    data['diseaseLabel']?.toString() ?? 'Tidak diketahui';

                final severity = data['severityLabel']?.toString() ?? '-';

                final confidence = data['diseaseConfidence']?.toString() ?? '-';

                final createdAt = _parseDate(
                  data['createdAt'],
                  data['createdAtLocal'],
                );

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(10),

                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _buildLocalImage(imagePath, 65, 65),
                    ),

                    title: Text(
                      disease,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),

                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 5),
                        Text('Keparahan: $severity'),
                        Text('Confidence: $confidence'),

                        if (createdAt != null)
                          Text(
                            'Tanggal: ${createdAt.day}-'
                            '${createdAt.month}-${createdAt.year}',
                          ),

                        if (imagePath == null)
                          const Text(
                            'Foto tidak tersedia di perangkat ini.',
                            style: TextStyle(
                              color: Colors.orange,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),

                    isThreeLine: true,

                    trailing: PopupMenuButton<String>(
                      onSelected: (value) async {
                        if (value != 'delete') return;

                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) {
                            return AlertDialog(
                              title: const Text('Hapus Riwayat'),
                              content: const Text(
                                'Apakah kamu yakin ingin '
                                'menghapus riwayat deteksi ini?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(dialogContext, false);
                                  },
                                  child: const Text('Batal'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(dialogContext, true);
                                  },
                                  child: const Text('Hapus'),
                                ),
                              ],
                            );
                          },
                        );

                        if (confirmed != true || !context.mounted) return;

                        try {
                          final historyCubit = context.read<HistoryCubit>();
                          await historyCubit.delete(historyId);
                          if (!context.mounted) return;
                          if (historyCubit.state.error != null) {
                            throw Exception(historyCubit.state.error);
                          }

                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Riwayat berhasil dihapus.'),
                            ),
                          );
                        } catch (e) {
                          if (!context.mounted) return;

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Gagal menghapus riwayat: $e'),
                            ),
                          );
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Hapus riwayat'),
                        ),
                      ],
                    ),

                    onTap: () {
                      _showDetail(context, data, imagePath);
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  DateTime? _parseDate(dynamic timestamp, dynamic localDate) {
    if (timestamp is DateTime) {
      return timestamp;
    }

    return DateTime.tryParse(localDate?.toString() ?? '');
  }

  Widget _buildLocalImage(String? imagePath, double width, double height) {
    if (imagePath == null || imagePath.isEmpty) {
      return _imagePlaceholder(width, height);
    }

    return Image.file(
      File(imagePath),
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return _imagePlaceholder(width, height);
      },
    );
  }

  Widget _imagePlaceholder(double width, double height) {
    return Container(
      width: width,
      height: height,
      color: Colors.grey.shade200,
      child: const Icon(
        Icons.image_not_supported,
        size: 30,
        color: Colors.grey,
      ),
    );
  }

  void _showDetail(
    BuildContext context,
    Map<String, dynamic> data,
    String? imagePath,
  ) {
    final knowledge = data['knowledge'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (bottomContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 45,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Detail Hasil Deteksi',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 16),

                if (imagePath != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(imagePath),
                      width: double.infinity,
                      height: 220,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return _detailImageUnavailable();
                      },
                    ),
                  )
                else
                  _detailImageUnavailable(),

                const SizedBox(height: 16),

                _detailItem('Penyakit', data['diseaseLabel']),

                _detailItem('Confidence', data['diseaseConfidence']),

                _detailItem('Tingkat Keparahan', data['severityLabel']),

                const SizedBox(height: 16),

                const Text(
                  'Rekomendasi Penanganan',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),

                const SizedBox(height: 8),

                Text(
                  data['recommendation']?.toString() ??
                      'Belum ada rekomendasi.',
                ),

                if (knowledge is Map && knowledge.isNotEmpty) ...[
                  const SizedBox(height: 20),

                  const Text(
                    'Informasi Knowledge Base',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),

                  const SizedBox(height: 8),

                  ...knowledge.entries.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('${entry.key}: ${entry.value}'),
                    );
                  }),
                ],

                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailImageUnavailable() {
    return Container(
      width: double.infinity,
      height: 180,
      color: Colors.grey.shade200,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.image_not_supported, size: 45, color: Colors.grey),
          SizedBox(height: 10),
          Text(
            'Foto hanya tersedia di perangkat tempat '
            'deteksi dilakukan.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _detailItem(String title, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 13)),
          Text(
            value?.toString() ?? '-',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ],
      ),
    );
  }
}
