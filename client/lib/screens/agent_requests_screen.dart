/// Écran de traitement des demandes pour les agents et admins.
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import 'request_details_screen.dart';

/// Liste des demandes du service de l'agent connecté.
///
/// [processedOnly] filtre sur les demandes déjà traitées
/// (approuvées ou rejetées) pour la vue « Traités ».
class AgentRequestsScreen extends StatefulWidget {
  const AgentRequestsScreen({super.key, this.processedOnly = false});

  final bool processedOnly;

  @override
  State<AgentRequestsScreen> createState() => _AgentRequestsScreenState();
}

class _AgentRequestsScreenState extends State<AgentRequestsScreen> {
  final AuthService _auth = AuthService.instance;
  List<AdminRequest> _requests = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchRequests();
  }

  Future<void> _fetchRequests() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      var requests = await _auth.getServiceRequests();
      if (widget.processedOnly) {
        requests = requests
            .where((r) =>
                r.status == RequestStatus.approved ||
                r.status == RequestStatus.rejected)
            .toList();
      }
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
      appBar: AppBar(
        title: Text(widget.processedOnly
            ? 'Demandes traitées'
            : 'Demandes à traiter'),
      ),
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
            ElevatedButton(
              onPressed: _fetchRequests,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    if (_requests.isEmpty) {
      return Center(
        child: Text(
          widget.processedOnly
              ? 'Aucune demande traitée'
              : 'Aucune demande dans votre service',
          style: const TextStyle(color: Colors.grey, fontSize: 16),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchRequests,
      child: ListView.builder(
        itemCount: _requests.length,
        itemBuilder: (context, index) {
          final request = _requests[index];
          return RequestCard(
            request: request,
            subtitle: request.username,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RequestDetailsScreen(requestId: request.id),
                ),
              );
              _fetchRequests();
            },
          );
        },
      ),
    );
  }
}
