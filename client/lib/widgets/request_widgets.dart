/// Widgets réutilisables pour le module demandes.
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';

/// Badge coloré affichant le statut d'une demande.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final RequestStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      RequestStatus.submitted => ('Soumise', Colors.blue),
      RequestStatus.inReview => ('En cours', Colors.orange),
      RequestStatus.needsInfo => ('Infos requises', Colors.purple),
      RequestStatus.approved => ('Approuvée', Colors.green),
      RequestStatus.rejected => ('Rejetée', Colors.red),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}

/// Carte d'affichage d'une demande dans une liste.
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
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.description_outlined),
        title: Text(
          request.requestType.value,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              request.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              [
                ?subtitle,
                if (request.createdAt != null)
                  _formatDate(request.createdAt!),
              ].join(' • '),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        trailing: StatusBadge(status: request.status),
      ),
    );
  }

  static String _formatDate(DateTime date) {
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}
