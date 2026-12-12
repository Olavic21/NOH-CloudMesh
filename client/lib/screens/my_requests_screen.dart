/// Écran « Mes demandes » pour l'étudiant.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import '../widgets/ui_kit.dart';
import 'new_request_screen.dart';
import 'request_details_screen.dart';

/// Liste des demandes de l'utilisateur connecté.
class MyRequestsScreen extends StatefulWidget {
  const MyRequestsScreen({super.key});

  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> {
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
      final requests = await _auth.getMyRequests();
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

  Future<void> _openNewRequest() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NewRequestScreen()),
    );
    _fetchRequests();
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
          '#${r.id}'.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const PageHeader(title: 'Demandes'),
          Expanded(child: _buildBody()),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewRequest,
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle demande'),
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
            const ListCard(
              children: [
                EmptyState(
                  message:
                      'Aucune demande ne correspond. Modifiez la recherche ou le filtre.',
                ),
              ],
            )
          else
            ...filtered.map(
              (request) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _RequestTile(
                  request: request,
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            RequestDetailsScreen(requestId: request.id),
                      ),
                    );
                    _fetchRequests();
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.request, required this.onTap});

  final AdminRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppDecorations.card(),
      clipBehavior: Clip.antiAlias,
      child: ListRow(
        icon: requestTypeIcon(request.requestType),
        title: requestTypeLabel(request.requestType),
        subtitle: [
          '#${request.id}',
          if (request.serviceName != null) request.serviceName!,
          if (request.createdAt != null)
            _formatDate(request.createdAt!),
        ].join(' • '),
        trailing: StatusBadge(status: request.status),
        onTap: onTap,
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
  }
}
