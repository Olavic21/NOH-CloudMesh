/// Écran « Étudiants » pour l'administrateur (maquette : users).
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/ui_kit.dart';

/// Liste des comptes étudiants avec recherche, réinitialisation de mot de
/// passe, activation/suspension et suppression.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final AuthService _auth = AuthService.instance;
  final TextEditingController _searchController = TextEditingController();

  List<User> _users = [];
  String _query = '';
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final users = await _auth.listUsers();
      setState(() => _users = users);
    } catch (e) {
      setState(() => _errorMessage = 'Erreur lors du chargement: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  List<User> get _filtered {
    final students =
        _users.where((u) => u.role == UserRole.student).toList();
    final q = _query.toLowerCase();
    if (q.isEmpty) return students;
    return students
        .where(
          (u) =>
              u.username.toLowerCase().contains(q) ||
              u.email.toLowerCase().contains(q) ||
              (u.fullName ?? '').toLowerCase().contains(q),
        )
        .toList();
  }

  Future<void> _toggleActive(User user) async {
    final success = await _auth.updateUser(
      userId: user.id,
      isActive: !user.isActive,
    );
    if (!mounted) return;
    if (success) {
      _loadUsers();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            user.isActive ? 'Compte suspendu' : 'Compte activé',
          ),
        ),
      );
    }
  }

  Future<void> _resetPassword(User user) async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Réinitialiser le mot de passe'),
        content: TextField(
          controller: controller,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nouveau mot de passe',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );

    final password = controller.text.trim();
    if (confirmed != true || password.length < 6 || !mounted) return;

    final success = await _auth.updateUser(
      userId: user.id,
      password: password,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Mot de passe réinitialisé pour ${user.username}'
              : 'Échec de la réinitialisation',
        ),
      ),
    );
  }

  Future<void> _deleteUser(User user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer l’utilisateur'),
        content: Text(
          'Êtes-vous sûr de vouloir supprimer ${user.username} ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer',
                style: TextStyle(color: AppColors.ko)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await _auth.deleteUser(user.id);
      if (!mounted) return;
      if (success) {
        _loadUsers();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Utilisateur supprimé')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _auth.currentUser;
    if (currentUser?.role != UserRole.admin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Accès refusé')),
        body: const Center(
          child: Text('Vous n’avez pas les droits pour accéder à cette page.'),
        ),
      );
    }

    final filtered = _filtered;

    return Scaffold(
      body: Column(
        children: [
          const PageHeader(title: 'Étudiants'),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? Center(child: Text(_errorMessage!))
                    : RefreshIndicator(
                        onRefresh: _loadUsers,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            SearchFilterBar(
                              controller: _searchController,
                              onChanged: (v) =>
                                  setState(() => _query = v),
                              hint: 'Rechercher un étudiant',
                            ),
                            if (filtered.isEmpty)
                              const ListCard(
                                children: [
                                  EmptyState(
                                    message: 'Aucun étudiant trouvé.',
                                  ),
                                ],
                              )
                            else
                              ListCard(
                                children: [
                                  for (final user in filtered)
                                    _StudentRow(
                                      user: user,
                                      onResetPassword: () =>
                                          _resetPassword(user),
                                      onToggleActive: () =>
                                          _toggleActive(user),
                                      onDelete: () => _deleteUser(user),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.user,
    required this.onResetPassword,
    required this.onToggleActive,
    required this.onDelete,
  });

  final User user;
  final VoidCallback onResetPassword;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final name = user.fullName ?? user.username;
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((p) => p.isNotEmpty ? p[0].toUpperCase() : '')
        .join();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.navy,
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: AppColors.text,
                  ),
                ),
                Text(
                  '${user.username} • ${user.email}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.key_outlined, size: 20),
            tooltip: 'Réinitialiser le mot de passe',
            onPressed: onResetPassword,
          ),
          Switch(
            value: user.isActive,
            activeThumbColor: AppColors.ok,
            onChanged: (_) => onToggleActive(),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (v) {
              if (v == 'delete') onDelete();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'delete',
                child: Text('Supprimer',
                    style: TextStyle(color: AppColors.ko)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
