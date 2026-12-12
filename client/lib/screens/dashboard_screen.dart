/// Tableau de bord adapté au rôle (maquette : vue « Accueil »).
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import 'request_details_screen.dart';

/// Affiche les statistiques et les dernières demandes selon le rôle.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AuthService _auth = AuthService.instance;

  bool _isLoading = true;
  String? _errorMessage;
  List<AdminRequest> _requests = [];
  int _userCount = 0;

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
      final role = _auth.currentUser?.role;
      if (role == UserRole.admin) {
        final results = await Future.wait([
          _auth.getServiceRequests(),
          _auth.listUsers(),
        ]);
        _requests = results[0] as List<AdminRequest>;
        _userCount = (results[1] as List).length;
      } else if (role == UserRole.agent) {
        _requests = await _auth.getServiceRequests();
      } else {
        _requests = await _auth.getMyRequests();
      }
      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Erreur: $e';
        _isLoading = false;
      });
    }
  }

  int _countWhere(bool Function(AdminRequest) test) =>
      _requests.where(test).length;

  bool _isPending(AdminRequest r) =>
      r.status == RequestStatus.submitted ||
      r.status == RequestStatus.needsInfo;

  bool _isDone(AdminRequest r) =>
      r.status == RequestStatus.approved ||
      r.status == RequestStatus.rejected;

  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser;
    final role = user?.role ?? UserRole.student;

    return Scaffold(
      appBar: AppBar(
        title: Text(switch (role) {
          UserRole.student => 'Accueil',
          UserRole.agent => 'Tableau de bord',
          UserRole.admin => 'Tableau de bord',
        }),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Déconnexion',
            onPressed: () async {
              await _auth.logout();
              if (context.mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil(
                  '/login',
                  (route) => false,
                );
              }
            },
          ),
        ],
      ),
      body: _buildBody(role),
    );
  }

  Widget _buildBody(UserRole role) {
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

    if (role == UserRole.admin) return _adminBody();
    if (role == UserRole.agent) return _agentBody();
    return _studentBody();
  }

  Widget _studentBody() {
    final mine = _requests;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Bonjour, ${_auth.currentUser?.fullName ?? _auth.currentUser?.username ?? ''}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'Suivez vos démarches administratives.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _StatCard(
                label: 'Total',
                value: mine.length,
                icon: Icons.folder,
                color: Colors.blue,
              ),
              _StatCard(
                label: 'En attente',
                value: _countWhere(_isPending),
                icon: Icons.schedule,
                color: Colors.orange,
              ),
              _StatCard(
                label: 'Validées',
                value: _countWhere(
                    (r) => r.status == RequestStatus.approved),
                icon: Icons.check_circle,
                color: Colors.green,
              ),
              _StatCard(
                label: 'Rejetées',
                value: _countWhere(
                    (r) => r.status == RequestStatus.rejected),
                icon: Icons.cancel,
                color: Colors.red,
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Dernières demandes',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (mine.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('Aucune demande',
                    style: TextStyle(color: Colors.grey)),
              ),
            )
          else
            ...mine.take(3).map(
                  (r) => RequestCard(
                    request: r,
                    onTap: () => _openDetails(r.id),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _agentBody() {
    final pending = _countWhere(
        (r) => r.status == RequestStatus.submitted);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Bonjour, ${_auth.currentUser?.fullName ?? _auth.currentUser?.username ?? ''}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            '$pending demande(s) en attente de traitement.',
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _StatCard(
                label: 'À traiter',
                value: pending,
                icon: Icons.inbox,
                color: Colors.orange,
              ),
              _StatCard(
                label: 'Infos demandées',
                value: _countWhere(
                    (r) => r.status == RequestStatus.needsInfo),
                icon: Icons.attach_file,
                color: Colors.deepOrange,
              ),
              _StatCard(
                label: 'Validées',
                value: _countWhere(
                    (r) => r.status == RequestStatus.approved),
                icon: Icons.check_circle,
                color: Colors.green,
              ),
              _StatCard(
                label: 'Rejetées',
                value: _countWhere(
                    (r) => r.status == RequestStatus.rejected),
                icon: Icons.cancel,
                color: Colors.red,
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Prochaines demandes',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ..._requests
              .where(_isPending)
              .take(4)
              .map(
                (r) => RequestCard(
                  request: r,
                  subtitle: r.username,
                  onTap: () => _openDetails(r.id),
                ),
              ),
          if (_requests.where(_isPending).isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('File vide : tout est traité.',
                    style: TextStyle(color: Colors.grey)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _adminBody() {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _StatCard(
                label: 'Utilisateurs',
                value: _userCount,
                icon: Icons.people,
                color: Colors.blue,
              ),
              _StatCard(
                label: 'Demandes',
                value: _requests.length,
                icon: Icons.folder,
                color: Colors.blue,
              ),
              _StatCard(
                label: 'En attente',
                value: _countWhere(_isPending),
                icon: Icons.schedule,
                color: Colors.orange,
              ),
              _StatCard(
                label: 'Traitées',
                value: _countWhere(_isDone),
                icon: Icons.check_circle,
                color: Colors.green,
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Répartition des demandes',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _distributionRow('Soumises', RequestStatus.submitted),
                  _distributionRow('En cours', RequestStatus.inReview),
                  _distributionRow('Infos requises', RequestStatus.needsInfo),
                  _distributionRow('Approuvées', RequestStatus.approved),
                  _distributionRow('Rejetées', RequestStatus.rejected),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _distributionRow(String label, RequestStatus status) {
    final count = _countWhere((r) => r.status == status);
    final total = _requests.isEmpty ? 1 : _requests.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: count / total,
                minHeight: 8,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 28, child: Text('$count')),
        ],
      ),
    );
  }

  void _openDetails(int requestId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RequestDetailsScreen(requestId: requestId),
      ),
    ).then((_) => _load());
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              '$value',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            Text(label, style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
