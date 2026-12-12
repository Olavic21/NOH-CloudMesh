/// Écran « Agents » pour l'administrateur (maquette : agents).
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/ui_kit.dart';

/// Liste des agents avec ajout, activation/suspension et suppression.
class AgentsScreen extends StatefulWidget {
  const AgentsScreen({super.key});

  @override
  State<AgentsScreen> createState() => _AgentsScreenState();
}

class _AgentsScreenState extends State<AgentsScreen> {
  final AuthService _auth = AuthService.instance;

  List<User> _agents = [];
  List<Map<String, dynamic>> _services = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        _auth.listUsers(),
        _auth.getServices(),
      ]);
      if (!mounted) return;
      final users = results[0] as List<User>;
      setState(() {
        _agents =
            users.where((u) => u.role == UserRole.agent).toList();
        _services = results[1] as List<Map<String, dynamic>>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Erreur: $e';
        _isLoading = false;
      });
    }
  }

  String _serviceName(int? serviceId) {
    if (serviceId == null) return '—';
    for (final s in _services) {
      if (s['id'] == serviceId) return s['name'] as String;
    }
    return '—';
  }

  Future<void> _toggleActive(User agent) async {
    final success = await _auth.updateUser(
      userId: agent.id,
      isActive: !agent.isActive,
    );
    if (!mounted) return;
    if (success) {
      _load();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            agent.isActive ? 'Agent suspendu' : 'Agent activé',
          ),
        ),
      );
    }
  }

  Future<void> _deleteAgent(User agent) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer l’agent'),
        content: Text('Supprimer le compte de ${agent.username} ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child:
                const Text('Supprimer', style: TextStyle(color: AppColors.ko)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final success = await _auth.deleteUser(agent.id);
      if (success && mounted) _load();
    }
  }

  Future<void> _showAddAgentDialog() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => _AgentFormDialog(services: _services),
    );
    if (created == true && mounted) {
      _load();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Agent ajouté')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          PageHeader(
            title: 'Agents',
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilledButton.icon(
                  onPressed: _isLoading ? null : _showAddAgentDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Ajouter un agent'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                  ),
                ),
              ),
            ],
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, style: const TextStyle(color: AppColors.ko)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _load, child: const Text('Réessayer')),
          ],
        ),
      );
    }
    if (_agents.isEmpty) {
      return const EmptyState(message: 'Aucun agent');
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _agents.length,
        itemBuilder: (context, index) {
          final agent = _agents[index];
          final name = agent.fullName ?? agent.username;
          final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: AppDecorations.card(),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.navy,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        color: Colors.white,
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
                          '${agent.username} • ${_serviceName(agent.serviceId)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(
                      color: (agent.isActive ? AppColors.ok : AppColors.ko)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      agent.isActive ? 'Actif' : 'Suspendu',
                      style: TextStyle(
                        color: agent.isActive
                            ? AppColors.ok
                            : AppColors.ko,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Switch(
                    value: agent.isActive,
                    activeThumbColor: AppColors.ok,
                    onChanged: (_) => _toggleActive(agent),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, size: 20),
                    onSelected: (v) {
                      if (v == 'delete') _deleteAgent(agent);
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
            ),
          );
        },
      ),
    );
  }
}

/// Modale « Ajouter un agent » (maquette `agentModal`).
class _AgentFormDialog extends StatefulWidget {
  const _AgentFormDialog({required this.services});

  final List<Map<String, dynamic>> services;

  @override
  State<_AgentFormDialog> createState() => _AgentFormDialogState();
}

class _AgentFormDialogState extends State<_AgentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _fullNameController = TextEditingController();
  int? _serviceId;
  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _fullNameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_serviceId == null) {
      setState(() => _error = 'Choisissez un service');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    final success = await AuthService.instance.createUser(
      username: _usernameController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text,
      role: UserRole.agent,
      fullName: _fullNameController.text.trim().isEmpty
          ? null
          : _fullNameController.text.trim(),
      serviceId: _serviceId,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      Navigator.pop(context, true);
    } else {
      setState(() => _error = 'Création impossible (identifiant déjà pris ?)');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ajouter un agent'),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _usernameController,
                  decoration: const InputDecoration(
                    labelText: 'Nom d’utilisateur',
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Requis' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(labelText: 'Email'),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => v == null || !v.contains('@')
                      ? 'Email invalide'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Mot de passe',
                  ),
                  obscureText: true,
                  validator: (v) => v == null || v.length < 6
                      ? '6 caractères minimum'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _fullNameController,
                  decoration:
                      const InputDecoration(labelText: 'Nom complet'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _serviceId,
                  decoration:
                      const InputDecoration(labelText: 'Service'),
                  items: widget.services
                      .map(
                        (s) => DropdownMenuItem(
                          value: s['id'] as int,
                          child: Text(s['name'] as String),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _serviceId = v),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!,
                      style: const TextStyle(color: AppColors.ko)),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _isLoading ? null : _save,
          child: _isLoading
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Ajouter'),
        ),
      ],
    );
  }
}
