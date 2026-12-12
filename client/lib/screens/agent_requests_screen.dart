/// Écran de traitement des demandes pour les agents et admins.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import '../widgets/ui_kit.dart';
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
  final TextEditingController _searchController = TextEditingController();

  List<AdminRequest> _requests = [];
  String _query = '';
  String? _statusFilter;
  bool _isLoading = true;
  String? _errorMessage;
  StreamSubscription<Event>? _eventSub;

  static const Map<String, String> _statusLabels = {
    'SUBMITTED': 'En attente',
    'IN_REVIEW': 'En cours',
    'NEEDS_INFO': 'Pièces demandées',
    'APPROVED': 'Validée',
    'REJECTED': 'Rejetée',
  };

  @override
  void initState() {
    super.initState();
    _fetchRequests();
    // Rafraîchissement temps réel sur événement serveur
    _eventSub = AuthService.instance.eventStream.listen((event) {
      if (event.event == 'NOTIFICATION' ||
          event.event == 'REQUEST_SUBMITTED') {
        _fetchRequests(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchRequests({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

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
      if (!mounted || silent) return;
      setState(() {
        _errorMessage = 'Erreur: $e';
        _isLoading = false;
      });
    }
  }

  List<AdminRequest> get _filtered {
    final q = _query.toLowerCase();
    return _requests.where((r) {
      if (_statusFilter != null && r.status.name != _statusFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return requestTypeLabel(r.requestType).toLowerCase().contains(q) ||
          r.description.toLowerCase().contains(q) ||
          (r.username ?? '').toLowerCase().contains(q) ||
          '#${r.id}'.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          PageHeader(
            title: widget.processedOnly
                ? 'Demandes traitées'
                : 'Demandes à traiter',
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
            OutlinedButton(
              onPressed: _fetchRequests,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    final filtered = _filtered;

    return RefreshIndicator(
      onRefresh: _fetchRequests,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SearchFilterBar(
            controller: _searchController,
            onChanged: (v) => setState(() => _query = v),
            statusFilter: _statusFilter,
            onStatusChanged: (v) => setState(() => _statusFilter = v),
            statuses: _statusLabels,
          ),
          if (filtered.isEmpty)
            ListCard(
              children: [
                EmptyState(
                  message: widget.processedOnly
                      ? 'Aucune demande traitée'
                      : 'Aucune demande dans votre service',
                ),
              ],
            )
          else
            ...filtered.map(
              (request) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  decoration: AppDecorations.card(),
                  clipBehavior: Clip.antiAlias,
                  child: ListRow(
                    icon: requestTypeIcon(request.requestType),
                    title: requestTypeLabel(request.requestType),
                    subtitle: [
                      '#${request.id}',
                      ?request.username,
                      if (request.serviceName != null)
                        request.serviceName!,
                      if (request.createdAt != null)
                        _formatDate(request.createdAt!),
                    ].join(' • '),
                    trailing: StatusBadge(status: request.status),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RequestDetailsScreen(
                            requestId: request.id,
                          ),
                        ),
                      );
                      _fetchRequests();
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
  }
}
