/// Composants UI inspirés des maquettes N.O.H. CloudMesh.
///
/// Reproduit le design system de `noh-cloudmesh-mockups/css/style.css` :
/// - fond #F4F6FA, cartes blanches bordées #E2E8F0, rayon 10
/// - primaire #2563EB, navy #0F1F3D, succès #16A34A, erreur #DC2626,
///   avertissement #EA580C
/// - badges pilules, rangées avec icône, chronologie à points,
///   grille de types, zone de dépôt pointillée, chips fichiers.
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';

/// Palette et constantes du design system.
abstract final class AppColors {
  static const Color navy = Color(0xFF0F1F3D);
  static const Color blue = Color(0xFF2563EB);
  static const Color blueDark = Color(0xFF1D4ED8);
  static const Color blueLight = Color(0xFFEFF6FF);
  static const Color blueBorder = Color(0xFF93C5FD);
  static const Color iconBg = Color(0xFFE0E7FF);
  static const Color ok = Color(0xFF16A34A);
  static const Color ko = Color(0xFFDC2626);
  static const Color orange = Color(0xFFEA580C);
  static const Color bg = Color(0xFFF4F6FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);
  static const Color text = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);
  static const Color hover = Color(0xFFF1F5F9);
  static const double radius = 10;
}

/// Décorations de cartes partagées.
abstract final class AppDecorations {
  static BoxDecoration card() => BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppColors.radius),
      );
}

/// En-tête de page façon maquette : titre + actions.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.actions = const [],
  });

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Carte de statistique (icône colorée + valeur + libellé).
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppDecorations.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 6),
          Text(
            '$value',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
        ],
      ),
    );
  }
}

/// Bloc « Bonjour … » avec bouton d'action (maquette `.hello`).
class HelloHeader extends StatelessWidget {
  const HelloHeader({
    super.key,
    required this.greeting,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String greeting;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add, size: 18),
              label: Text(actionLabel!),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
              ),
            ),
        ],
      ),
    );
  }
}

/// Rangée de liste façon maquette : boîte icône + titre/sous-titre + badge.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.unread = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: unread ? AppColors.blueLight : null,
          border: const Border(
            bottom: BorderSide(color: AppColors.border),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.iconBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: AppColors.blue, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: AppColors.text,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Conteneur « card list » : carte blanche contenant des [ListRow].
class ListCard extends StatelessWidget {
  const ListCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: AppDecorations.card(),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

/// Barre de recherche + filtre de statut (maquette `.bar`).
class SearchFilterBar extends StatelessWidget {
  const SearchFilterBar({
    super.key,
    required this.controller,
    required this.onChanged,
    this.statusFilter,
    this.onStatusChanged,
    this.statuses = const {},
    this.hint = 'Rechercher',
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? statusFilter;
  final ValueChanged<String?>? onStatusChanged;

  /// Libellés des statuts proposés dans le filtre.
  final Map<String, String> statuses;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                decoration: InputDecoration(
                  hintText: hint,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                ),
              ),
            ),
          ),
          if (onStatusChanged != null) ...[
            const SizedBox(width: 10),
            DropdownButton<String?>(
              value: statusFilter,
              hint: const Text('Tous les statuts'),
              underline: Container(
                height: 1,
                color: AppColors.border,
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Tous les statuts'),
                ),
                ...statuses.entries.map(
                  (e) => DropdownMenuItem<String?>(
                    value: e.key,
                    child: Text(e.value),
                  ),
                ),
              ],
              onChanged: onStatusChanged,
            ),
          ],
        ],
      ),
    );
  }
}

/// Carte « type de demande » sélectionnable (maquette `.type`).
class TypeCard extends StatelessWidget {
  const TypeCard({
    super.key,
    required this.icon,
    required this.label,
    required this.service,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String service;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppColors.radius),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.blueLight : AppColors.surface,
          border: Border.all(
            color: selected ? AppColors.blue : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(AppColors.radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.blue, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.text,
              ),
            ),
            Text(
              service,
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zone de dépôt de fichiers pointillée (maquette `.drop`).
class DropZone extends StatelessWidget {
  const DropZone({
    super.key,
    required this.onTap,
    this.child,
  });

  final VoidCallback onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppColors.radius),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.muted, style: BorderStyle.solid),
          borderRadius: BorderRadius.circular(AppColors.radius),
        ),
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: const Color(0xFF94A3B8)),
          borderRadius: BorderRadius.circular(AppColors.radius),
        ),
        child: child ??
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.upload_file, color: AppColors.blue, size: 20),
                SizedBox(width: 8),
                Text(
                  'Ajouter des fichiers',
                  style: TextStyle(
                    color: AppColors.blue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
      ),
    );
  }
}

/// Chip de fichier joint (maquette `.chip`).
class FileChip extends StatelessWidget {
  const FileChip({
    super.key,
    required this.name,
    this.onRemove,
    this.onTap,
  });

  final String name;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.attach_file, size: 14, color: AppColors.muted),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            if (onRemove != null) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onRemove,
                child: const Icon(Icons.close, size: 14, color: AppColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Chronologie verticale à points (maquette `.tl` / `.ev`).
class TimelineView extends StatelessWidget {
  const TimelineView({
    super.key,
    required this.entries,
  });

  final List<TimelineEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < entries.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 26,
                  child: Column(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        margin: const EdgeInsets.only(top: 3),
                        decoration: BoxDecoration(
                          color: entries[i].color,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: entries[i].color.withValues(alpha: 0.4),
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                      if (i < entries.length - 1)
                        Expanded(
                          child: Container(width: 2, color: AppColors.border),
                        ),
                    ],
                  ),
                ),
                Expanded(child: _TimelineItem(entry: entries[i])),
              ],
            ),
          ),
      ],
    );
  }
}

class _TimelineItem extends StatefulWidget {
  const _TimelineItem({required this.entry});

  final TimelineEntry entry;

  @override
  State<_TimelineItem> createState() => _TimelineItemState();
}

class _TimelineItemState extends State<_TimelineItem> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return GestureDetector(
      onTap: () => setState(() => _open = !_open),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
            Text(
              entry.date,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            if (_open && entry.note != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(entry.note!, style: const TextStyle(fontSize: 13.5)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Une entrée de chronologie.
class TimelineEntry {
  const TimelineEntry({
    required this.title,
    required this.date,
    this.note,
    required this.color,
  });

  final String title;
  final String date;
  final String? note;
  final Color color;
}

/// État vide centré (maquette `.empty`).
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted),
        ),
      ),
    );
  }
}

/// Pastille de statut aux couleurs de la maquette.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});

  final RequestStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      RequestStatus.submitted => ('En attente', AppColors.orange),
      RequestStatus.inReview => ('En cours', AppColors.blue),
      RequestStatus.needsInfo => ('Pièces demandées', AppColors.orange),
      RequestStatus.approved => ('Validée', AppColors.ok),
      RequestStatus.rejected => ('Rejetée', AppColors.ko),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}
