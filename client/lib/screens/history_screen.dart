/// Historique des demandes de l'étudiant (vue « Historique » de la maquette).
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import 'request_details_screen.dart';

/// Affiche chaque demande avec sa chronologie de statuts.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final AuthService _auth = AuthService.instance;
  List<AdminRequest> _requests = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final requests = await _auth.getMyRequests();
      if (!mounted) return;
      setState(() {
        _requests = requests;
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
      appBar: AppBar(title: const Text('Historique')),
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
            ElevatedButton(onPressed: _fetch, child: const Text('Réessayer')),
          ],
        ),
      );
    }
    if (_requests.isEmpty) {
      return const Center(
        child: Text('Aucun historique',
            style: TextStyle(color: Colors.grey)),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetch,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _requests.length,
        itemBuilder: (context, index) =>
            _HistoryCard(request: _requests[index]),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.request});

  final AdminRequest request;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '#${request.id} – ${request.requestType.value}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                StatusBadge(status: request.status),
              ],
            ),
            const SizedBox(height: 8),
            FutureBuilder<Map<String, dynamic>?>(
              future: AuthService.instance.getRequestDetails(request.id),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                }
                final history =
                    (snapshot.data?['history'] as List<dynamic>? ?? [])
                        .cast<Map<String, dynamic>>();
                if (history.isEmpty) {
                  return const Text('Aucun événement',
                      style: TextStyle(color: Colors.grey, fontSize: 12));
                }
                return Column(
                  children: history.reversed.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.circle, size: 8),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${_statusName(entry['previous_status'] as String?)} → '
                              '${_statusName(entry['new_status'] as String)}'
                              '${entry['actor_name'] != null ? ' • ${entry['actor_name']}' : ''}'
                              '${entry['comment'] != null ? '\n${entry['comment']}' : ''}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      RequestDetailsScreen(requestId: request.id),
                ),
              ),
              child: const Text('Voir le détail'),
            ),
          ],
        ),
      ),
    );
  }

  String _statusName(String? value) {
    if (value == null) return '—';
    return switch (RequestStatus.fromString(value)) {
      RequestStatus.submitted => 'Soumise',
      RequestStatus.inReview => 'En cours',
      RequestStatus.needsInfo => 'Infos requises',
      RequestStatus.approved => 'Approuvée',
      RequestStatus.rejected => 'Rejetée',
    };
  }
}
