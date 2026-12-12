/// Écran de détails d'une demande (étudiant et agent) — style maquette.
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import '../widgets/ui_kit.dart';

/// Affiche le détail complet d'une demande : informations, historique,
/// pièces jointes et actions de traitement (agent/admin).
class RequestDetailsScreen extends StatefulWidget {
  const RequestDetailsScreen({super.key, required this.requestId});

  final int requestId;

  @override
  State<RequestDetailsScreen> createState() => _RequestDetailsScreenState();
}

class _RequestDetailsScreenState extends State<RequestDetailsScreen> {
  final AuthService _auth = AuthService.instance;

  Map<String, dynamic>? _details;
  bool _isLoading = true;
  bool _isActing = false;
  String? _errorMessage;

  static const Map<RequestStatus, Set<RequestStatus>> _allowedTransitions = {
    RequestStatus.submitted: {RequestStatus.inReview},
    RequestStatus.inReview: {
      RequestStatus.needsInfo,
      RequestStatus.approved,
      RequestStatus.rejected,
    },
    RequestStatus.needsInfo: {RequestStatus.inReview},
    RequestStatus.approved: {},
    RequestStatus.rejected: {},
  };

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final details = await _auth.getRequestDetails(widget.requestId);
      if (!mounted) return;
      setState(() {
        _details = details;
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

  AdminRequest? get _request {
    final data = _details?['request'] as Map<String, dynamic>?;
    return data != null ? AdminRequest.fromJson(data) : null;
  }

  List<Map<String, dynamic>> get _history =>
      (_details?['history'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _attachments =>
      (_details?['attachments'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();

  bool get _canAct {
    final user = _auth.currentUser;
    final request = _request;
    if (user == null || request == null) return false;
    if (user.role == UserRole.admin) return true;
    return user.role == UserRole.agent && user.serviceId == request.serviceId;
  }

  /// L'étudiant peut ajouter une pièce quand des infos sont demandées.
  bool get _canAddPiece {
    final user = _auth.currentUser;
    final request = _request;
    return user != null &&
        request != null &&
        user.role == UserRole.student &&
        user.id == request.userId &&
        request.status == RequestStatus.needsInfo;
  }

  Set<RequestStatus> get _possibleTransitions {
    final request = _request;
    if (request == null) return {};
    return _allowedTransitions[request.status] ?? {};
  }

  /// Applique un changement de statut après saisie du commentaire.
  Future<void> _applyStatus(RequestStatus newStatus, String? comment) async {
    setState(() {
      _isActing = true;
      _errorMessage = null;
    });

    try {
      final success = await _auth.updateRequestStatus(
        requestId: widget.requestId,
        newStatus: newStatus,
        comment: comment,
      );

      if (!mounted) return;

      if (success) {
        await _loadDetails();
      } else {
        setState(() {
          _isActing = false;
          _errorMessage = 'Échec du changement de statut';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isActing = false;
        _errorMessage = 'Erreur: $e';
      });
    }
  }

  /// Ouvre la boîte de dialogue de traitement (commentaire + confirmation).
  Future<void> _promptAction(RequestStatus target) async {
    final needsComment =
        target == RequestStatus.needsInfo || target == RequestStatus.rejected;
    final controller = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(switch (target) {
          RequestStatus.approved => 'Valider la demande ?',
          RequestStatus.rejected => 'Rejeter la demande',
          RequestStatus.needsInfo => 'Demander des pièces complémentaires',
          _ => 'Confirmer',
        }),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (needsComment)
              TextField(
                controller: controller,
                maxLines: 3,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: target == RequestStatus.rejected
                      ? 'Motif du rejet'
                      : 'Pièces à fournir',
                  hintText: 'Expliquez clairement à l’étudiant',
                ),
              )
            else
              const Text(
                'L’étudiant sera notifié du changement de statut.',
                style: TextStyle(color: AppColors.muted),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: switch (target) {
                RequestStatus.approved => AppColors.ok,
                RequestStatus.rejected => AppColors.ko,
                _ => AppColors.orange,
              },
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(switch (target) {
              RequestStatus.approved => 'Valider',
              RequestStatus.rejected => 'Rejeter',
              RequestStatus.needsInfo => 'Demander les pièces',
              _ => 'Confirmer',
            }),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final comment = controller.text.trim();
    if (needsComment && comment.length < 5) {
      setState(() => _errorMessage =
          'Saisissez au moins 5 caractères pour informer l’étudiant.');
      return;
    }

    await _applyStatus(target, comment.isEmpty ? null : comment);
  }

  Future<void> _downloadAttachment(Map<String, dynamic> attachment) async {
    final id = attachment['id'] as int;
    final name = attachment['original_name'] as String;

    final result = await _auth.downloadAttachment(id);
    if (result == null || !mounted) return;

    final contentBase64 = result['content_base64'] as String;
    final bytes = base64Decode(contentBase64);
    final mimeType =
        (result['attachment'] as Map<String, dynamic>?)?['mime_type'] as String? ??
        'application/octet-stream';

    // Propose l'enregistrement du fichier (web : déclenche un téléchargement)
    await FilePicker.saveFile(
      fileName: name,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  /// L'étudiant ajoute une pièce demandée par le service.
  Future<void> _addPiece() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (files.isEmpty || !mounted) return;

    final file = files.first;
    final ext = file.extension?.toLowerCase() ?? '';
    final mime = switch (ext) {
      'pdf' => 'application/pdf',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      _ => 'application/octet-stream',
    };

    setState(() => _isActing = true);
    try {
      final bytes = await file.readAsBytes();
      final uploaded = await _auth.uploadAttachment(
        requestId: widget.requestId,
        fileName: file.name,
        mimeType: mime,
        bytes: bytes,
      );
      if (!mounted) return;
      if (uploaded != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pièce envoyée')),
        );
        await _loadDetails();
      } else {
        setState(() {
          _isActing = false;
          _errorMessage = "Échec de l'envoi de la pièce";
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isActing = false;
        _errorMessage = 'Erreur: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Détails de la demande')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _details == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, style: const TextStyle(color: AppColors.ko)),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _loadDetails,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    final request = _request;
    if (request == null) {
      return const EmptyState(message: 'Demande introuvable');
    }

    return RefreshIndicator(
      onRefresh: _loadDetails,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Carte principale
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: AppDecorations.card(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        requestTypeLabel(request.requestType),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    StatusPill(status: request.status),
                  ],
                ),
                const SizedBox(height: 14),
                // Grille d'infos (maquette dl)
                Wrap(
                  spacing: 24,
                  runSpacing: 10,
                  children: [
                    _InfoItem('Étudiant',
                        request.username ?? '#${request.userId}'),
                    _InfoItem(
                        'Service', request.serviceName ?? '—'),
                    _InfoItem(
                        'Déposée le', _formatDate(request.createdAt)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  request.description,
                  style: const TextStyle(fontSize: 14, height: 1.45),
                ),
                if (_attachments.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _attachments.map((a) {
                      return FileChip(
                        name: a['original_name'] as String,
                        onTap: () => _downloadAttachment(a),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),

          // Actions agent — style maquette (.acts)
          if (_canAct && _possibleTransitions.isNotEmpty) ...[
            _ActionBar(
              transitions: _possibleTransitions,
              isActing: _isActing,
              onAction: _promptAction,
            ),
          ],

          // Ajout de pièce par l'étudiant
          if (_canAddPiece) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FilledButton.icon(
                onPressed: _isActing ? null : _addPiece,
                icon: const Icon(Icons.upload_file, size: 18),
                label: const Text('Ajouter la pièce demandée'),
              ),
            ),
          ],

          // Chronologie
          const Padding(
            padding: EdgeInsets.only(top: 6, bottom: 8),
            child: Text(
              'Chronologie',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: AppDecorations.card(),
            child: _history.isEmpty
                ? const Text('Aucun événement',
                    style: TextStyle(color: AppColors.muted))
                : TimelineView(
                    entries: _history.reversed.map(_toTimelineEntry).toList(),
                  ),
          ),

          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(_errorMessage!,
                  style: const TextStyle(color: AppColors.ko)),
            ),
        ],
      ),
    );
  }

  TimelineEntry _toTimelineEntry(Map<String, dynamic> entry) {
    final newStatus = RequestStatus.fromString(
        entry['new_status'] as String? ?? '');
    final previous = entry['previous_status'] as String?;
    final actor = entry['actor_name'] as String?;
    final comment = entry['comment'] as String?;
    final date = _formatDateStr(entry['created_at'] as String?);

    final color = switch (newStatus) {
      RequestStatus.approved => AppColors.ok,
      RequestStatus.rejected => AppColors.ko,
      RequestStatus.needsInfo => AppColors.orange,
      _ => AppColors.blue,
    };

    final title = previous == null
        ? 'Demande soumise'
        : '${_statusLabel(RequestStatus.fromString(previous))} → '
            '${_statusLabel(newStatus)}';

    final note = [
      if (actor != null) 'par $actor',
      ?comment,
      date,
    ].join(' • ');

    return TimelineEntry(
      title: title,
      date: date,
      note: note.isEmpty ? null : note,
      color: color,
    );
  }

  String _statusLabel(RequestStatus status) {
    return switch (status) {
      RequestStatus.submitted => 'En attente',
      RequestStatus.inReview => 'En cours',
      RequestStatus.needsInfo => 'Pièces demandées',
      RequestStatus.approved => 'Validée',
      RequestStatus.rejected => 'Rejetée',
    };
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '—';
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year}';
  }

  String _formatDateStr(String? iso) {
    if (iso == null) return '';
    final date = DateTime.tryParse(iso);
    if (date == null) return '';
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        Text(value,
            style: const TextStyle(
                fontWeight: FontWeight.w600, fontSize: 13.5)),
      ],
    );
  }
}

/// Boutons d'action de l'agent, comme dans la maquette :
/// Prise en charge / Valider / Rejeter / Demander des pièces.
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.transitions,
    required this.isActing,
    required this.onAction,
  });

  final Set<RequestStatus> transitions;
  final bool isActing;
  final void Function(RequestStatus) onAction;

  @override
  Widget build(BuildContext context) {
    Widget? btn(RequestStatus target, String label, Color color,
        IconData icon) {
      if (!transitions.contains(target)) return null;
      return Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 8),
        child: OutlinedButton.icon(
          onPressed: isActing ? null : () => onAction(target),
          icon: Icon(icon, size: 16, color: color),
          label: Text(label, style: TextStyle(color: color)),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: color.withValues(alpha: 0.5)),
            foregroundColor: color,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        children: [
          btn(RequestStatus.inReview, 'Prise en charge', AppColors.blue,
              Icons.play_arrow),
          btn(RequestStatus.approved, 'Valider', AppColors.ok,
              Icons.check),
          btn(RequestStatus.rejected, 'Rejeter', AppColors.ko,
              Icons.close),
          btn(RequestStatus.needsInfo, 'Demander des pièces',
              AppColors.orange, Icons.attach_file),
        ].whereType<Widget>().toList(),
      ),
    );
  }
}
