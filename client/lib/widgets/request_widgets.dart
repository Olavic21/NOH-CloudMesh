/// Widgets réutilisables pour le module demandes.
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import 'ui_kit.dart';

/// Badge coloré affichant le statut d'une demande (style maquette).
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final RequestStatus status;

  @override
  Widget build(BuildContext context) => StatusPill(status: status);
}

/// Icône associée à chaque type de demande.
IconData requestTypeIcon(RequestType type) {
  return switch (type) {
    RequestType.attestationScolarite => Icons.emoji_events_outlined,
    RequestType.certificatScolarite => Icons.verified_outlined,
    RequestType.releveNotes => Icons.description_outlined,
    RequestType.reclamationAdministrative =>
      Icons.report_problem_outlined,
  };
}

/// Libellé français d'un type de demande.
String requestTypeLabel(RequestType type) {
  return switch (type) {
    RequestType.attestationScolarite => 'Attestation de scolarité',
    RequestType.certificatScolarite => 'Certificat de scolarité',
    RequestType.releveNotes => 'Relevé de notes',
    RequestType.reclamationAdministrative =>
      'Réclamation administrative',
  };
}

/// Carte d'affichage d'une demande dans une liste (style maquette :
/// boîte icône + titre + sous-titre + badge).
class RequestCard extends StatelessWidget {
  const RequestCard({
    super.key,
    required this.request,
    this.subtitle,
    required this.onTap,
  });

  final AdminRequest request;

  /// Ligne secondaire optionnelle (ex : nom de l'étudiant pour les agents).
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: AppDecorations.card(),
      clipBehavior: Clip.antiAlias,
      child: ListRow(
        icon: requestTypeIcon(request.requestType),
        title: requestTypeLabel(request.requestType),
        subtitle: [
          '#${request.id}',
          ?subtitle,
          if (request.serviceName != null) request.serviceName!,
          if (request.createdAt != null) _formatDate(request.createdAt!),
        ].join(' • '),
        trailing: StatusBadge(status: request.status),
        onTap: onTap,
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}';
  }
}
