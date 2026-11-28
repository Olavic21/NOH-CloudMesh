import 'package:flutter/material.dart';

import 'package:client/core/api.dart';
import 'package:client/core/models.dart';
import 'package:client/core/protocol_client.dart';
import 'package:client/features/agent/agent_detail_screen.dart';
import 'package:client/ui/widgets.dart';

/// « À traiter » : demandes ouvertes. « Traitées » : demandes avec une décision ou en attente de l'étudiant.
enum AgentQueue { aTraiter, traitees }

bool appartientALaFile(AgentQueue file, String status) => switch (file) {
      AgentQueue.aTraiter => status == 'SUBMITTED' || status == 'IN_REVIEW',
      AgentQueue.traitees => status == 'NEEDS_INFO' ||
          status == 'APPROVED' ||
          status == 'REJECTED',
    };

class AgentRequestsScreen extends StatefulWidget {
  const AgentRequestsScreen({
    super.key,
    required this.api,
    required this.session,
    required this.queue,
  });

  final NohApi api;
  final Session session;
  final AgentQueue queue;

  @override
  State<AgentRequestsScreen> createState() => _AgentRequestsScreenState();
}

class _AgentRequestsScreenState extends State<AgentRequestsScreen> {
  late Future<List<RequestItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _charger();
  }

  Future<List<RequestItem>> _charger() async {
    final items = await widget.api.serviceRequests(widget.session.token);
    return items
        .where((item) => appartientALaFile(widget.queue, item.status))
        .toList();
  }

  void _recharger() => setState(() => _future = _charger());

  Future<void> _rafraichir() async {
    final suivant = _charger();
    setState(() => _future = suivant);
    await suivant.catchError((_) => <RequestItem>[]);
  }

  void _ouvrir(RequestItem item) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => AgentDetailScreen(
              api: widget.api,
              session: widget.session,
              requestId: item.id,
            ),
          ),
        )
        .then((_) {
      if (mounted) {
        _recharger();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final videMessage = widget.queue == AgentQueue.aTraiter
        ? 'File vide : tout est traité.'
        : 'Aucune demande traitée pour l\'instant.';

    return RefreshIndicator(
      onRefresh: _rafraichir,
      child: FutureBuilder<List<RequestItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErreurChargement(
              erreur: snapshot.error,
              onReessayer: _rafraichir,
            );
          }

          final items = snapshot.requireData;
          if (items.isEmpty) {
            return ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(videMessage, textAlign: TextAlign.center),
                ),
              ],
            );
          }

          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = items[index];
              return RequestTile(item: item, onTap: () => _ouvrir(item));
            },
          );
        },
      ),
    );
  }
}