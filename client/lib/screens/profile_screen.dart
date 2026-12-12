/// Écran de profil utilisateur.
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/ui_kit.dart';

/// Écran de profil utilisateur.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _auth = AuthService.instance;

  // Contrôleurs pour les champs modifiables
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  bool _isLoading = false;
  bool _isEditing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  /// Charge le profil de l'utilisateur.
  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final user = await _auth.getProfile();
      if (user != null) {
        _fullNameController.text = user.fullName ?? '';
        _emailController.text = user.email;
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Erreur lors du chargement du profil: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Sauvegarde les modifications du profil.
  Future<void> _saveProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final success = await _auth.updateProfile(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
      );

      if (!mounted) return;

      if (success) {
        setState(() {
          _isEditing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil mis à jour avec succès')),
        );
      } else {
        setState(() {
          _errorMessage = 'Erreur lors de la mise à jour du profil';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Erreur: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Déconnecte l'utilisateur.
  Future<void> _logout() async {
    await _auth.logout();
    if (mounted) {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final initials = _initials(user);

    return Scaffold(
      body: Column(
        children: [
          const PageHeader(title: 'Profil et paramètres'),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16.0),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Avatar + identité (maquette .prof)
                            Container(
                              padding: const EdgeInsets.all(16),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: AppDecorations.card(),
                              child: Row(
                                children: [
                                  Container(
                                    width: 52,
                                    height: 52,
                                    decoration: const BoxDecoration(
                                      color: AppColors.navy,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Center(
                                      child: Text(
                                        initials,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          user?.fullName ??
                                              user?.username ??
                                              'Utilisateur',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          user?.email ?? '',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        _getRoleBadge(user?.role.value),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Message d'erreur
                            if (_errorMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius:
                                      BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.error_outline,
                                        color: AppColors.ko, size: 18),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _errorMessage!,
                                        style: const TextStyle(
                                          color: AppColors.ko,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Informations modifiables
                            Container(
                              padding: const EdgeInsets.all(16),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: AppDecorations.card(),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'Informations personnelles',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          setState(() {
                                            _isEditing = !_isEditing;
                                          });
                                        },
                                        child: Text(
                                            _isEditing ? 'Annuler' : 'Modifier'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  TextField(
                                    controller: _fullNameController,
                                    decoration: const InputDecoration(
                                      labelText: 'Nom complet',
                                      prefixIcon:
                                          Icon(Icons.person_outline,
                                              size: 18),
                                    ),
                                    enabled: _isEditing,
                                  ),
                                  const SizedBox(height: 12),

                                  TextField(
                                    controller: _emailController,
                                    decoration: const InputDecoration(
                                      labelText: 'Email',
                                      prefixIcon:
                                          Icon(Icons.email_outlined,
                                              size: 18),
                                    ),
                                    enabled: _isEditing,
                                    keyboardType:
                                        TextInputType.emailAddress,
                                  ),
                                  const SizedBox(height: 12),

                                  TextField(
                                    controller: TextEditingController(
                                        text: user?.username ?? ''),
                                    decoration: const InputDecoration(
                                      labelText: 'Nom d\'utilisateur',
                                      prefixIcon:
                                          Icon(Icons.badge_outlined,
                                              size: 18),
                                    ),
                                    enabled: false,
                                  ),

                                  if (_isEditing) ...[
                                    const SizedBox(height: 16),
                                    FilledButton(
                                      onPressed:
                                          _isLoading ? null : _saveProfile,
                                      child: _isLoading
                                          ? const SizedBox(
                                              height: 20,
                                              width: 20,
                                              child:
                                                  CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor:
                                                    AlwaysStoppedAnimation<
                                                        Color>(Colors.white),
                                              ),
                                            )
                                          : const Text('Sauvegarder'),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            // Liens rapides
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 4, vertical: 4),
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: AppDecorations.card(),
                              child: Column(
                                children: [
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                        Icons.notifications_outlined),
                                    title: const Text('Notifications'),
                                    subtitle: const Text(
                                        'Suivre les changements de vos demandes'),
                                    trailing: const Icon(
                                        Icons.arrow_forward_ios,
                                        size: 14),
                                    onTap: () {
                                      Navigator.of(context)
                                          .pushNamed('/notifications');
                                    },
                                  ),
                                  if (user?.role == UserRole.admin)
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                          Icons.admin_panel_settings_outlined),
                                      title: const Text('Administration'),
                                      subtitle: const Text(
                                          'Gérer les utilisateurs'),
                                      trailing: const Icon(
                                          Icons.arrow_forward_ios,
                                          size: 14),
                                      onTap: () {
                                        Navigator.of(context)
                                            .pushNamed('/admin/users');
                                      },
                                    ),
                                ],
                              ),
                            ),

                            // Déconnexion
                            OutlinedButton.icon(
                              onPressed: _logout,
                              icon: const Icon(Icons.logout, size: 18),
                              label: const Text('Se déconnecter'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.ko,
                                side: const BorderSide(
                                    color: AppColors.ko),
                                padding: const EdgeInsets.symmetric(
                                    vertical: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        ),
    );
  }

  String _initials(User? user) {
    final name = user?.fullName ?? user?.username ?? '';
    if (name.isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  /// Badge de rôle coloré.
  Widget _getRoleBadge(String? role) {
    final (label, color) = switch (role) {
      'ADMIN' => ('Administrateur', AppColors.ko),
      'AGENT' => ('Agent', AppColors.orange),
      'STUDENT' => ('Étudiant', AppColors.ok),
      _ => (role ?? 'Inconnu', AppColors.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
        ),
      ),
    );
  }
}
