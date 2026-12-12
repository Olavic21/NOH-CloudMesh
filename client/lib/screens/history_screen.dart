/// Historique des demandes de l'étudiant (vue « Historique » de la maquette).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import '../widgets/ui_kit.dart';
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
  StreamSubscription<Event>? _eventSub;

  @override
  void initState() {
    super.initState();
    _fetch();
    // Rafraîchissement temps réel sur événement serveur
    _eventSub = AuthService.instance.eventStream.listen((event) {
      if (event.event == 'NOTIFICATION') _fetch(silent: true);
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _fetch({bool silent = false}) async {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const PageHeader(title: 'Historique'),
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
            OutlinedButton(onPressed: _fetch, child: const Text('Réessayer')),
          ],
        ),
      );
    }
    if (_requests.isEmpty) {
      return const EmptyState(message: 'Aucun historique');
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
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${request.id} – ${requestTypeLabel(request.requestType)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              StatusPill(status: request.status),
            ],
          ),
          const SizedBox(height: 10),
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
                    style: TextStyle(color: AppColors.muted, fontSize: 12));
              }
              return TimelineView(
                entries: history.reversed.map(_toEntry).toList(),
              );
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      RequestDetailsScreen(requestId: request.id),
                ),
              ),
              child: const Text('Voir le détail'),
            ),
          ),
        ],
      ),
    );
  }

  TimelineEntry _toEntry(Map<String, dynamic> entry) {
    final newStatus =
        RequestStatus.fromString(entry['new_status'] as String? ?? '');
    final previous = entry['previous_status'] as String?;
    final actor = entry['actor_name'] as String?;
    final comment = entry['comment'] as String?;
    final date = _formatDate(entry['created_at'] as String?);

    final color = switch (newStatus) {
      RequestStatus.approved => AppColors.ok,
      RequestStatus.rejected => AppColors.ko,
      RequestStatus.needsInfo => AppColors.orange,
      _ => AppColors.blue,
    };

    return TimelineEntry(
      title: previous == null
          ? 'Demande soumise'
          : '${_statusName(previous)} → ${_statusName(entry['new_status'] as String)}',
      date: date,
      note: [
        if (actor != null) 'par $actor',
        ?comment,
      ].join(' • '),
      color: color,
    );
  }

  String _statusName(String value) {
    return switch (RequestStatus.fromString(value)) {
      RequestStatus.submitted => 'En attente',
      RequestStatus.inReview => 'En cours',
      RequestStatus.needsInfo => 'Pièces demandées',
      RequestStatus.approved => 'Validée',
      RequestStatus.rejected => 'Rejetée',
    };
  }

  String _formatDate(String? iso) {
    if (iso == null) return '';
    final date = DateTime.tryParse(iso);
    if (date == null) return '';
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
  }
}
