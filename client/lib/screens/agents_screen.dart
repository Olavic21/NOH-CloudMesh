/// Écran « Agents » pour l'administrateur : liste des comptes agents.
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';

/// Liste des utilisateurs ayant le rôle AGENT.
class AgentsScreen extends StatefulWidget {
  const AgentsScreen({super.key});

  @override
  State<AgentsScreen> createState() => _AgentsScreenState();
}

class _AgentsScreenState extends State<AgentsScreen> {
  final AuthService _auth = AuthService.instance;
  List<User> _agents = [];
  Map<int, String> _serviceNames = {};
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
      final services = results[1] as List<Map<String, dynamic>>;
      setState(() {
        _agents = users.where((u) => u.role == UserRole.agent).toList();
        _serviceNames = {
          for (final s in services) s['id'] as int: s['name'] as String,
        };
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Agents')),
      body: _buildBody(),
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
            Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _load, child: const Text('Réessayer')),
          ],
        ),
      );
    }
    if (_agents.isEmpty) {
      return const Center(
        child: Text('Aucun agent',
            style: TextStyle(color: Colors.grey)),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        itemCount: _agents.length,
        itemBuilder: (context, index) {
          final agent = _agents[index];
          final service = agent.serviceId != null
              ? _serviceNames[agent.serviceId]
              : null;
          return ListTile(
            leading: CircleAvatar(
              child: Text(
                agent.fullName?.isNotEmpty == true
                    ? agent.fullName![0].toUpperCase()
                    : agent.username[0].toUpperCase(),
              ),
            ),
            title: Text(agent.fullName ?? agent.username),
            subtitle: Text(
              [
                agent.username,
                ?service,
              ].join(' • '),
            ),
          );
        },
      ),
    );
  }
}
