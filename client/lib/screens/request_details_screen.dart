/// Écran de détails d'une demande (étudiant et agent).
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';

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

  // Action agent : nouveau statut + commentaire
  RequestStatus _newStatus = RequestStatus.inReview;
  final TextEditingController _commentController = TextEditingController();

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

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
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

  Set<RequestStatus> get _possibleTransitions {
    final request = _request;
    if (request == null) return {};
    return _allowedTransitions[request.status] ?? {};
  }

  Future<void> _applyStatus() async {
    final comment = _commentController.text.trim();

    if ((_newStatus == RequestStatus.needsInfo ||
            _newStatus == RequestStatus.rejected) &&
        comment.isEmpty) {
      setState(() =>
          _errorMessage = 'Un commentaire est obligatoire pour ce statut');
      return;
    }

    setState(() {
      _isActing = true;
      _errorMessage = null;
    });

    try {
      final success = await _auth.updateRequestStatus(
        requestId: widget.requestId,
        newStatus: _newStatus,
        comment: comment.isEmpty ? null : comment,
      );

      if (!mounted) return;

      if (success) {
        _commentController.clear();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Détail de la demande')),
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
            Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadDetails,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    final request = _request;
    if (request == null) {
      return const Center(child: Text('Demande introuvable'));
    }

    return RefreshIndicator(
      onRefresh: _loadDetails,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // En-tête
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _typeLabel(request.requestType),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      StatusBadge(status: request.status),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(request.description),
                  const SizedBox(height: 12),
                  Text(
                    'Soumise le ${_formatDate(request.createdAt)}'
                    '${request.serviceName != null ? ' • Service : ${request.serviceName}' : ''}'
                    '${request.username != null ? ' • Par : ${request.username}' : ''}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),

          // Actions agent
          if (_canAct && _possibleTransitions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Traiter la demande',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<RequestStatus>(
                      initialValue: _newStatus,
                      decoration: const InputDecoration(
                        labelText: 'Nouveau statut',
                        border: OutlineInputBorder(),
                      ),
                      items: _possibleTransitions
                          .map(
                            (status) => DropdownMenuItem(
                              value: status,
                              child: Text(_statusLabel(status)),
                            ),
                          )
                          .toList(),
                      onChanged: _isActing
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _newStatus = value);
                              }
                            },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _commentController,
                      maxLines: 3,
                      enabled: !_isActing,
                      decoration: InputDecoration(
                        labelText: _newStatus == RequestStatus.needsInfo ||
                                _newStatus == RequestStatus.rejected
                            ? 'Commentaire (obligatoire)'
                            : 'Commentaire (optionnel)',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _isActing ? null : _applyStatus,
                      child: _isActing
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Appliquer'),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Pièces jointes
          const SizedBox(height: 16),
          const Text(
            'Pièces jointes',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          if (_attachments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Aucune pièce jointe',
                  style: TextStyle(color: Colors.grey)),
            )
          else
            ..._attachments.map(
              (attachment) => ListTile(
                leading: const Icon(Icons.attach_file),
                title: Text(attachment['original_name'] as String),
                subtitle: Text(
                  '${((attachment['file_size'] as int) / 1024).toStringAsFixed(1)} Ko',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.download),
                  onPressed: () => _downloadAttachment(attachment),
                ),
              ),
            ),

          // Historique
          const SizedBox(height: 16),
          const Text(
            'Historique',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          if (_history.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Aucun historique',
                  style: TextStyle(color: Colors.grey)),
            )
          else
            ..._history.map(
              (entry) => ListTile(
                dense: true,
                leading: const Icon(Icons.history, size: 20),
                title: Text(
                  '${entry['previous_status'] != null ? '${_statusLabelName(entry['previous_status'] as String)} → ' : ''}'
                  '${_statusLabelName(entry['new_status'] as String)}',
                ),
                subtitle: Text(
                  [
                    if (entry['actor_name'] != null)
                      'par ${entry['actor_name']}',
                    if (entry['comment'] != null) '${entry['comment']}',
                    _formatDateStr(entry['created_at'] as String?),
                  ].join(' • '),
                ),
              ),
            ),
          const SizedBox(height: 16),
          if (_errorMessage != null)
            Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
        ],
      ),
    );
  }

  String _typeLabel(RequestType type) {
    return switch (type) {
      RequestType.attestationScolarite => 'Attestation de scolarité',
      RequestType.certificatScolarite => 'Certificat de scolarité',
      RequestType.releveNotes => 'Relevé de notes',
      RequestType.reclamationAdministrative =>
        'Réclamation administrative',
    };
  }

  String _statusLabel(RequestStatus status) {
    return switch (status) {
      RequestStatus.submitted => 'Soumise',
      RequestStatus.inReview => 'En cours de traitement',
      RequestStatus.needsInfo => 'Informations requises',
      RequestStatus.approved => 'Approuvée',
      RequestStatus.rejected => 'Rejetée',
    };
  }

  String _statusLabelName(String value) {
    return _statusLabel(RequestStatus.fromString(value));
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '';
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
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}
