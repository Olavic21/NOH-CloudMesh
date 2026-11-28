import 'package:flutter/material.dart';

import 'package:client/core/format.dart';
import 'package:client/core/models.dart';
import 'package:client/core/protocol_client.dart';
import 'package:client/ui/app_theme.dart';

Color statusColor(StatusGroup group) => switch (group) {
      StatusGroup.pending => NohColors.warn,
      StatusGroup.info => NohColors.warn,
      StatusGroup.approved => NohColors.ok,
      StatusGroup.rejected => NohColors.ko,
    };

IconData iconForType(String code) => switch (code) {
      'RELEVE_NOTES' => Icons.description_outlined,
      'ATTESTATION_SCOLARITE' => Icons.workspace_premium_outlined,
      'CERTIFICAT_SCOLARITE' => Icons.verified_outlined,
      'RECLAMATION_ADMINISTRATIVE' => Icons.report_outlined,
      'CHANGEMENT_FILIERE' => Icons.swap_horiz,
      _ => Icons.article_outlined,
    };

String messageOf(Object? erreur) {
  if (erreur is ApiException) {
    return erreur.message;
  }
  return 'Une erreur est survenue.';
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final group = statusGroupOf(status);
    final color = statusColor(group);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        groupLabel(group),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class RequestTile extends StatelessWidget {
  const RequestTile({super.key, required this.item, required this.onTap});

  final RequestItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: NohColors.iconBg,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(iconForType(item.requestType), color: NohColors.blue),
      ),
      title: Text(
        requestTypeLabel(item.requestType),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text('${item.reference} · ${formatDate(item.createdAt)}'),
      trailing: StatusChip(status: item.status),
    );
  }
}

class ErreurChargement extends StatelessWidget {
  const ErreurChargement({
    super.key,
    required this.erreur,
    required this.onReessayer,
  });

  final Object? erreur;
  final VoidCallback onReessayer;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(messageOf(erreur), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onReessayer,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}