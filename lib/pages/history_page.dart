import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../services/history_service.dart';

class HistoryPage extends StatelessWidget {
  final HistoryService historyService;

  const HistoryPage({super.key, required this.historyService});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Deteksi'), centerTitle: true),
      body: ValueListenableBuilder<Box<Map>>(
        valueListenable: historyService.listenable,
        builder: (context, box, child) {
          final keys = box.keys.toList().reversed.toList();

          if (keys.isEmpty) {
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
                    'Hasil deteksi akan tersimpan di sini.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: keys.length,
            itemBuilder: (context, index) {
              final key = keys[index] as int;
              final rawData = box.get(key);

              if (rawData == null) {
                return const SizedBox.shrink();
              }

              final data = Map<String, dynamic>.from(rawData);

              final imagePath = data['imagePath']?.toString() ?? '';

              final disease =
                  data['diseaseLabel']?.toString() ?? 'Tidak diketahui';

              final severity = data['severityLabel']?.toString() ?? '-';

              final confidence = data['diseaseConfidence']?.toString() ?? '-';

              final createdAt = DateTime.tryParse(
                data['createdAt']?.toString() ?? '',
              );

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(10),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: imagePath.isEmpty
                        ? const Icon(Icons.image_not_supported, size: 55)
                        : Image.file(
                            File(imagePath),
                            width: 65,
                            height: 65,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return const SizedBox(
                                width: 65,
                                height: 65,
                                child: Icon(Icons.broken_image),
                              );
                            },
                          ),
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
                    ],
                  ),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'delete') {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) {
                            return AlertDialog(
                              title: const Text('Hapus Riwayat'),
                              content: const Text(
                                'Apakah kamu yakin ingin menghapus '
                                'riwayat deteksi ini?',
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

                        if (confirmed == true) {
                          await historyService.deleteAt(key);
                        }
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Hapus riwayat'),
                      ),
                    ],
                  ),
                  onTap: () {
                    _showDetail(context, data);
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showDetail(BuildContext context, Map<String, dynamic> data) {
    final imagePath = data['imagePath']?.toString() ?? '';
    final knowledge = data['knowledge'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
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

                if (imagePath.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(imagePath),
                      width: double.infinity,
                      height: 220,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Text('Gambar tidak tersedia');
                      },
                    ),
                  ),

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
