
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class ProfilePage extends StatefulWidget {
  final AuthService authService;

  const ProfilePage({
    super.key,
    required this.authService,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late Future<Map<String, dynamic>?> _profileFuture;

  bool _updatingName = false;

  @override
  void initState() {
    super.initState();
    _profileFuture = widget.authService.getUserProfile();
  }

  // ============================================================
  // REFRESH PROFILE
  // ============================================================

  Future<void> _refreshProfile() async {
    final future = widget.authService.getUserProfile();

    if (!mounted) return;

    setState(() {
      _profileFuture = future;
    });

    try {
      await future;
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        AuthService.errorMessage(e),
        isError: true,
      );
    }
  }

  // ============================================================
  // PROFILE AVATAR
  // ============================================================

  Widget _buildAvatar(User user, String nama) {
    final photoUrl = user.photoURL;

    if (photoUrl != null && photoUrl.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          photoUrl,
          width: 90,
          height: 90,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return _defaultAvatar(nama);
          },
        ),
      );
    }

    return _defaultAvatar(nama);
  }

  Widget _defaultAvatar([String nama = 'Pengguna']) {
    final trimmedName = nama.trim();

    final initial = trimmedName.isNotEmpty
        ? trimmedName[0].toUpperCase()
        : 'C';

    return CircleAvatar(
      radius: 45,
      backgroundColor: Colors.green.shade100,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 35,
          fontWeight: FontWeight.bold,
          color: Colors.green.shade800,
        ),
      ),
    );
  }

  // ============================================================
  // EDIT PROFILE NAME
  // ============================================================

  Future<void> _editName(String currentName) async {
    if (_updatingName) return;

    // Controller dikelola oleh _EditNameDialog.
    // Jangan membuat atau dispose controller di sini.
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return _EditNameDialog(
          initialName: currentName,
        );
      },
    );

    if (!mounted || newName == null) return;

    final normalizedName = newName.trim();

    if (normalizedName.isEmpty) {
      _showMessage(
        'Nama tidak boleh kosong.',
        isError: true,
      );
      return;
    }

    if (normalizedName == currentName.trim()) {
      return;
    }

    setState(() {
      _updatingName = true;
    });

    try {
      // Simpan perubahan nama melalui AuthService.
      await widget.authService.updateProfileName(
        normalizedName,
      );

      if (!mounted) return;

      // Ambil data profil terbaru dari Firestore.
      final updatedFuture =
          widget.authService.getUserProfile();

      setState(() {
        _profileFuture = updatedFuture;
      });

      _showMessage(
        'Nama profil berhasil diperbarui.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        AuthService.errorMessage(e),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _updatingName = false;
        });
      }
    }
  }

  // ============================================================
  // SNACKBAR MESSAGE
  // ============================================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError
              ? Colors.red
              : Colors.green.shade700,
        ),
      );
  }

  // ============================================================
  // BUILD PROFILE PAGE
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final user = widget.authService.currentUser;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Profil Pengguna'),
          centerTitle: true,
        ),
        body: const Center(
          child: Text(
            'Silakan login untuk melihat profil.',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Pengguna'),
        centerTitle: true,
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _profileFuture,
        builder: (context, snapshot) {
          // Loading profil.
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(
                color: Colors.green,
              ),
            );
          }

          // Gagal mengambil data profil.
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 42,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Gagal memuat informasi profil.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _refreshProfile,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final profile = snapshot.data ?? {};

          final profileName =
              profile['nama']?.toString().trim() ?? '';

          final authName =
              user.displayName?.trim() ?? '';

          final nama = profileName.isNotEmpty
              ? profileName
              : (authName.isNotEmpty ? authName : 'Pengguna');

          final profileEmail =
              profile['email']?.toString() ?? '';

          final email = profileEmail.isNotEmpty
              ? profileEmail
              : (user.email ?? 'Email tidak tersedia');

          return RefreshIndicator(
            onRefresh: _refreshProfile,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                // HEADER PROFIL.
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        _buildAvatar(user, nama),

                        const SizedBox(height: 15),

                        Text(
                          nama,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 6),

                        Text(
                          email,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.grey,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Chip(
                          avatar: const Icon(
                            Icons.verified_user,
                            size: 18,
                            color: Colors.green,
                          ),
                          label: const Text('Akun aktif'),
                          backgroundColor: Colors.green.shade50,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // INFORMASI AKUN.
                const Text(
                  'Informasi Akun',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 12),

                // NAMA PENGGUNA.
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline),
                    ),
                    title: const Text('Nama Pengguna'),
                    subtitle: Text(nama),
                    trailing: _updatingName
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : IconButton(
                            tooltip: 'Ubah nama',
                            onPressed: () => _editName(nama),
                            icon: const Icon(
                              Icons.edit_outlined,
                            ),
                          ),
                  ),
                ),

                // EMAIL PENGGUNA.
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.email_outlined),
                    ),
                    title: const Text('Alamat Email'),
                    subtitle: Text(email),
                  ),
                ),

                const SizedBox(height: 24),

                // INFORMASI KEAMANAN DATA.
                Card(
                  color: Colors.green.shade50,
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.security,
                          color: Colors.green,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Data akun dikelola melalui Firebase '
                            'Authentication dan Cloud Firestore. '
                            'Riwayat deteksi disimpan berdasarkan '
                            'identitas akun pengguna.',
                            style: TextStyle(height: 1.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// EDIT NAME DIALOG
// ============================================================

class _EditNameDialog extends StatefulWidget {
  final String initialName;

  const _EditNameDialog({
    required this.initialName,
  });

  @override
  State<_EditNameDialog> createState() =>
      _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();

    _controller = TextEditingController(
      text: widget.initialName,
    );
  }

  @override
  void dispose() {
    // Controller hanya dihapus ketika dialog
    // benar-benar dilepas dari widget tree.
    _controller.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Nama Profil'),
      content: TextField(
        controller: _controller,
        textCapitalization: TextCapitalization.words,
        maxLength: 60,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Nama lengkap',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(context).pop(
              _controller.text.trim(),
            );
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
