/// Service de gestion des demandes administratives.
///
/// Gère la création, le suivi et le traitement des demandes
/// (attestations, certificats, relevés de notes, réclamations).
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:noh_common/models.dart';
import 'package:postgres/postgres.dart';
import '../database/database.dart';
import '../notifications/notification_service.dart';

/// Erreur métier levée par [RequestService].
class RequestException implements Exception {
  RequestException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Service des demandes administratives.
class RequestService {
  RequestService._();

  static final RequestService _instance = RequestService._();
  static RequestService get instance => _instance;

  final DatabaseService _db = DatabaseService.instance;

  /// Taille maximale d'une pièce jointe (5 Mo).
  static const int maxAttachmentSize = 5 * 1024 * 1024;

  /// Types MIME acceptés pour les pièces jointes.
  static const Set<String> allowedMimeTypes = {
    'application/pdf',
    'image/jpeg',
    'image/png',
  };

  /// Transitions de statut autorisées.
  static const Map<RequestStatus, Set<RequestStatus>> allowedTransitions = {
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

  /// Répertoire de stockage des fichiers.
  Directory get _storageDir {
    final dir = Directory('storage');
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  /// Liste les services disponibles.
  Future<List<Map<String, dynamic>>> listServices() async {
    final rows = await _db.queryAll(
      'SELECT id, name, description, is_active FROM services ORDER BY name',
    );
    return rows;
  }

  /// Active ou désactive un service (admin).
  Future<bool> setServiceActive({
    required int serviceId,
    required bool isActive,
  }) async {
    final updated = await _db.executeUpdate(
      'UPDATE services SET is_active = @is_active WHERE id = @service_id',
      parameters: {'service_id': serviceId, 'is_active': isActive},
    );
    return updated > 0;
  }

  /// Crée une demande administrative pour un étudiant.
  Future<AdminRequest> submitRequest({
    required int userId,
    required RequestType requestType,
    required String description,
    required int serviceId,
  }) async {
    final trimmed = description.trim();
    if (trimmed.isEmpty) {
      throw RequestException('La description est obligatoire');
    }

    // Vérifier que le service existe
    final service = await _db.queryOne(
      'SELECT id FROM services WHERE id = @service_id',
      parameters: {'service_id': serviceId},
    );
    if (service == null) {
      throw RequestException('Service inconnu');
    }

    final now = DateTime.now();

    final created = await _db.runTransaction((tx) async {
      final result = await tx.execute(
        Sql.named(
          'INSERT INTO requests (user_id, request_type, description, status, service_id, created_at) '
          'VALUES (@user_id, @request_type, @description, @status, @service_id, @created_at) '
          'RETURNING id, user_id, request_type, description, status, service_id, created_at, updated_at',
        ),
        parameters: {
          'user_id': userId,
          'request_type': requestType.value,
          'description': trimmed,
          'status': RequestStatus.submitted.value,
          'service_id': serviceId,
          'created_at': now,
        },
      );

      final row = result.first.toColumnMap();
      final requestId = row['id'] as int;

      // Enregistrer la création dans l'historique
      await tx.execute(
        Sql.named(
          'INSERT INTO request_history (request_id, previous_status, new_status, actor_id, comment) '
          'VALUES (@request_id, NULL, @new_status, @actor_id, @comment)',
        ),
        parameters: {
          'request_id': requestId,
          'new_status': RequestStatus.submitted.value,
          'actor_id': userId,
          'comment': 'Demande soumise',
        },
      );

      return AdminRequest.fromPostgresRow(row);
    });

    // Notifier les agents du service (nouvelle demande à traiter)
    await _notifyAgentsNewRequest(created, userId);

    return created;
  }

  /// Envoie une notification REQUEST_SUBMITTED aux agents du service.
  Future<void> _notifyAgentsNewRequest(
    AdminRequest request,
    int studentId,
  ) async {
    final agents = await _db.queryAll(
      'SELECT id FROM users '
      "WHERE role = 'AGENT' AND service_id = @service_id AND is_active",
      parameters: {'service_id': request.serviceId},
    );
    if (agents.isEmpty) return;

    final typeLabel = switch (request.requestType.value) {
      'ATTESTATION_SCOLARITE' => 'Attestation de scolarité',
      'CERTIFICAT_SCOLARITE' => 'Certificat de scolarité',
      'RELEVE_NOTES' => 'Relevé de notes',
      'RECLAMATION_ADMINISTRATIVE' => 'Réclamation administrative',
      _ => request.requestType.value,
    };

    final notifications = NotificationsService.instance;
    for (final agent in agents) {
      final agentId = agent['id'] as int;
      await notifications.create(
        userId: agentId,
        eventId: 'sub-${request.id}-u$agentId',
        eventType: 'REQUEST_SUBMITTED',
        payload: {
          'title': 'Nouvelle demande #${request.id}',
          'message':
              'Nouvelle demande « $typeLabel » de l’étudiant #$studentId.',
          'request_type': request.requestType.value,
          'request_id': request.id,
        },
        requestId: request.id,
      );
    }
  }

  /// Récupère les demandes d'un utilisateur, triées par date décroissante.
  Future<List<AdminRequest>> getUserRequests(int userId) async {
    final rows = await _db.queryAll(
      'SELECT r.*, s.name AS service_name FROM requests r '
      'JOIN services s ON r.service_id = s.id '
      'WHERE r.user_id = @user_id ORDER BY r.created_at DESC',
      parameters: {'user_id': userId},
    );
    return rows.map(AdminRequest.fromPostgresRow).toList();
  }

  /// Récupère les demandes d'un service (agent) ou toutes (admin).
  Future<List<AdminRequest>> getServiceRequests(User user) async {
    if (user.role == UserRole.admin) {
      final rows = await _db.queryAll(
        'SELECT r.*, u.username, s.name AS service_name FROM requests r '
        'JOIN users u ON r.user_id = u.id '
        'JOIN services s ON r.service_id = s.id '
        'ORDER BY r.created_at DESC',
      );
      return rows.map(AdminRequest.fromPostgresRow).toList();
    }

    if (user.role != UserRole.agent || user.serviceId == null) {
      throw RequestException('Seuls les agents et admins peuvent lister les demandes d\'un service');
    }

    final rows = await _db.queryAll(
      'SELECT r.*, u.username, s.name AS service_name FROM requests r '
      'JOIN users u ON r.user_id = u.id '
      'JOIN services s ON r.service_id = s.id '
      'WHERE r.service_id = @service_id ORDER BY r.created_at DESC',
      parameters: {'service_id': user.serviceId},
    );
    return rows.map(AdminRequest.fromPostgresRow).toList();
  }

  /// Récupère une demande avec son historique et ses pièces jointes.
  ///
  /// Vérifie que [user] a le droit de consulter la demande
  /// (propriétaire, agent du même service ou admin).
  Future<Map<String, dynamic>> getRequestDetails(
    int requestId,
    User user,
  ) async {
    final row = await _db.queryOne(
      'SELECT r.*, u.username, s.name AS service_name FROM requests r '
      'JOIN users u ON r.user_id = u.id '
      'JOIN services s ON r.service_id = s.id '
      'WHERE r.id = @request_id',
      parameters: {'request_id': requestId},
    );

    if (row == null) {
      throw RequestException('Demande introuvable');
    }

    _checkReadPermission(row, user);

    final historyRows = await _db.queryAll(
      'SELECT h.*, u.username AS actor_name FROM request_history h '
      'JOIN users u ON h.actor_id = u.id '
      'WHERE h.request_id = @request_id ORDER BY h.created_at ASC',
      parameters: {'request_id': requestId},
    );

    final attachmentRows = await _db.queryAll(
      'SELECT id, request_id, original_name, mime_type, file_size, uploaded_at '
      'FROM attachments WHERE request_id = @request_id ORDER BY uploaded_at ASC',
      parameters: {'request_id': requestId},
    );

    return {
      'request': AdminRequest.fromPostgresRow(row).toJson(),
      'history': historyRows
          .map(RequestHistoryEntry.fromPostgresRow)
          .map((e) => e.toJson())
          .toList(),
      'attachments': attachmentRows
          .map(AttachmentInfo.fromPostgresRow)
          .map((e) => e.toJson())
          .toList(),
    };
  }

  /// Change le statut d'une demande (agent ou admin).
  Future<AdminRequest> updateRequestStatus({
    required int requestId,
    required RequestStatus newStatus,
    required String? comment,
    required User actor,
  }) async {
    final row = await _db.queryOne(
      'SELECT * FROM requests WHERE id = @request_id',
      parameters: {'request_id': requestId},
    );

    if (row == null) {
      throw RequestException('Demande introuvable');
    }

    // Permissions : agent du même service ou admin
    if (actor.role != UserRole.admin &&
        (actor.role != UserRole.agent || actor.serviceId != row['service_id'])) {
      throw RequestException('Accès refusé : vous ne pouvez traiter que les demandes de votre service');
    }

    final currentStatus = RequestStatus.fromString(row['status'] as String);

    // Valider la transition
    if (!allowedTransitions[currentStatus]!.contains(newStatus)) {
      throw RequestException(
        'Transition non autorisée : ${currentStatus.value} → ${newStatus.value}',
      );
    }

    // Commentaire obligatoire pour NEEDS_INFO et REJECTED
    if ((newStatus == RequestStatus.needsInfo ||
            newStatus == RequestStatus.rejected) &&
        (comment == null || comment.trim().isEmpty)) {
      throw RequestException(
        'Un commentaire est obligatoire pour le statut ${newStatus.value}',
      );
    }

    final updated = await _db.runTransaction((tx) async {
      final result = await tx.execute(
        Sql.named(
          'UPDATE requests SET status = @new_status, updated_at = @now '
          'WHERE id = @request_id '
          'RETURNING id, user_id, request_type, description, status, service_id, created_at, updated_at',
        ),
        parameters: {
          'new_status': newStatus.value,
          'now': DateTime.now(),
          'request_id': requestId,
        },
      );

      await tx.execute(
        Sql.named(
          'INSERT INTO request_history (request_id, previous_status, new_status, actor_id, comment) '
          'VALUES (@request_id, @previous_status, @new_status, @actor_id, @comment)',
        ),
        parameters: {
          'request_id': requestId,
          'previous_status': currentStatus.value,
          'new_status': newStatus.value,
          'actor_id': actor.id,
          'comment': comment,
        },
      );

      return AdminRequest.fromPostgresRow(result.first.toColumnMap());
    });

    // Notifier le propriétaire de la demande (sauf s'il est l'acteur)
    final ownerId = row['user_id'] as int;
    if (ownerId != actor.id) {
      await NotificationsService.instance.create(
        userId: ownerId,
        eventId:
            'req-$requestId-${newStatus.value}-${DateTime.now().millisecondsSinceEpoch}',
        eventType: _eventTypeFor(newStatus),
        payload: _statusPayloadMap(
          requestId: requestId,
          requestType: row['request_type'] as String,
          previous: currentStatus,
          next: newStatus,
          comment: comment,
        ),
        requestId: requestId,
      );
    }

    return updated;
  }

  /// Ajoute une pièce jointe à une demande.
  ///
  /// [bytes] contient le contenu du fichier, [checksumSha256] le hash
  /// SHA-256 attendu (optionnel mais recommandé).
  Future<AttachmentInfo> uploadAttachment({
    required int requestId,
    required String fileName,
    required String mimeType,
    required List<int> bytes,
    String? checksumSha256,
    required User user,
  }) async {
    // Vérifier que la demande existe et que l'utilisateur y a droit
    final row = await _db.queryOne(
      'SELECT * FROM requests WHERE id = @request_id',
      parameters: {'request_id': requestId},
    );
    if (row == null) {
      throw RequestException('Demande introuvable');
    }

    final isOwner = row['user_id'] == user.id;
    final isAgent = user.role == UserRole.agent &&
        user.serviceId == row['service_id'];
    final isAdmin = user.role == UserRole.admin;
    if (!isOwner && !isAgent && !isAdmin) {
      throw RequestException('Vous ne pouvez pas joindre de fichier à cette demande');
    }

    // Validations fichier
    if (bytes.isEmpty) {
      throw RequestException('Fichier vide');
    }
    if (bytes.length > maxAttachmentSize) {
      throw RequestException('Fichier trop volumineux (max 5 Mo)');
    }
    if (!allowedMimeTypes.contains(mimeType)) {
      throw RequestException('Type de fichier non accepté (PDF, JPG, PNG uniquement)');
    }

    // Vérifier le checksum si fourni
    if (checksumSha256 != null && checksumSha256.isNotEmpty) {
      final computed = sha256.convert(bytes).toString();
      if (computed != checksumSha256.toLowerCase()) {
        throw RequestException('Checksum SHA-256 invalide');
      }
    }

    final storedName =
        'att_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(1 << 32)}';
    final storagePath = '${_storageDir.path}${Platform.pathSeparator}$storedName';
    await File(storagePath).writeAsBytes(bytes, flush: true);

    final result = await _db.queryOne(
      'INSERT INTO attachments (request_id, original_name, stored_name, mime_type, file_size, storage_path, checksum, upload_status, uploaded_at) '
      'VALUES (@request_id, @original_name, @stored_name, @mime_type, @file_size, @storage_path, @checksum, @upload_status, @uploaded_at) '
      'RETURNING id, request_id, original_name, mime_type, file_size, uploaded_at',
      parameters: {
        'request_id': requestId,
        'original_name': fileName,
        'stored_name': storedName,
        'mime_type': mimeType,
        'file_size': bytes.length,
        'storage_path': storagePath,
        'checksum': checksumSha256 ?? sha256.convert(bytes).toString(),
        'upload_status': 'COMPLETED',
        'uploaded_at': DateTime.now(),
      },
    );

    print('Attachment uploaded: $fileName -> request $requestId');
    final info = AttachmentInfo.fromPostgresRow(result!);

    // Notifier le service (si l'étudiant a déposé) ou l'étudiant
    // (si un agent/admin a ajouté la pièce)
    await _notifyAttachment(
      attachmentId: info.id,
      requestId: requestId,
      fileName: fileName,
      serviceId: row['service_id'] as int,
      ownerId: row['user_id'] as int,
      uploader: user,
    );

    return info;
  }

  /// Insère les notifications ATTACHMENT_ADDED.
  Future<void> _notifyAttachment({
    required int attachmentId,
    required int requestId,
    required String fileName,
    required int serviceId,
    required int ownerId,
    required User uploader,
  }) async {
    final isOwnerUpload = uploader.id == ownerId;
    final recipients = isOwnerUpload
        ? await _db.queryAll(
            'SELECT id FROM users '
            "WHERE role = 'AGENT' AND service_id = @service_id AND is_active",
            parameters: {'service_id': serviceId},
          )
        : [{'id': ownerId}];

    final notifications = NotificationsService.instance;
    for (final recipient in recipients) {
      final recipientId = recipient['id'] as int;
      await notifications.create(
        userId: recipientId,
        eventId: 'att-$attachmentId-u$recipientId',
        eventType: 'ATTACHMENT_ADDED',
        payload: {
          'title': 'Nouvelle pièce jointe',
          'message': isOwnerUpload
              ? 'L’étudiant a ajouté « $fileName » à sa demande #$requestId.'
              : 'Le service a ajouté « $fileName » à votre demande #$requestId.',
          'file_name': fileName,
          'request_id': requestId,
        },
        requestId: requestId,
      );
    }
  }

  /// Type d'événement notification pour un changement de statut.
  String _eventTypeFor(RequestStatus status) {
    return switch (status) {
      RequestStatus.approved => 'REQUEST_APPROVED',
      RequestStatus.rejected => 'REQUEST_REJECTED',
      RequestStatus.needsInfo => 'INFORMATION_REQUESTED',
      _ => 'STATUS_CHANGED',
    };
  }

  /// Payload JSON de la notification de changement de statut.
  Map<String, dynamic> _statusPayloadMap({
    required int requestId,
    required String requestType,
    required RequestStatus previous,
    required RequestStatus next,
    required String? comment,
  }) {
    final typeLabel = switch (requestType) {
      'ATTESTATION_SCOLARITE' => 'Attestation de scolarité',
      'CERTIFICAT_SCOLARITE' => 'Certificat de scolarité',
      'RELEVE_NOTES' => 'Relevé de notes',
      'RECLAMATION_ADMINISTRATIVE' => 'Réclamation administrative',
      _ => requestType,
    };

    return {
      'title': 'Demande #$requestId — ${_statusLabel(next)}',
      'message':
          'Votre demande « $typeLabel » est passée de '
          '${_statusLabel(previous)} à ${_statusLabel(next)}.'
          '${comment != null && comment.isNotEmpty ? ' Motif : $comment' : ''}',
      'request_type': requestType,
      'previous_status': previous.value,
      'new_status': next.value,
      'comment': comment,
    };
  }

  /// Libellé français d'un statut.
  String _statusLabel(RequestStatus status) {
    return switch (status) {
      RequestStatus.submitted => 'En attente',
      RequestStatus.inReview => 'En cours',
      RequestStatus.needsInfo => 'Pièces demandées',
      RequestStatus.approved => 'Validée',
      RequestStatus.rejected => 'Rejetée',
    };
  }

  /// Télécharge une pièce jointe (retourne les métadonnées + contenu base64).
  Future<Map<String, dynamic>> downloadAttachment(
    int attachmentId,
    User user,
  ) async {
    final row = await _db.queryOne(
      'SELECT a.*, r.user_id AS request_owner_id, r.service_id AS request_service_id '
      'FROM attachments a JOIN requests r ON a.request_id = r.id '
      'WHERE a.id = @attachment_id',
      parameters: {'attachment_id': attachmentId},
    );

    if (row == null) {
      throw RequestException('Pièce jointe introuvable');
    }

    final requestRow = {
      'user_id': row['request_owner_id'],
      'service_id': row['request_service_id'],
    };
    _checkReadPermission(requestRow, user);

    final file = File(row['storage_path'] as String);
    if (!file.existsSync()) {
      throw RequestException('Fichier introuvable sur le serveur');
    }

    final bytes = await file.readAsBytes();

    return {
      'attachment': AttachmentInfo.fromPostgresRow({
        'id': row['id'],
        'request_id': row['request_id'],
        'original_name': row['original_name'],
        'mime_type': row['mime_type'],
        'file_size': row['file_size'],
        'uploaded_at': row['uploaded_at'],
      }).toJson(),
      'content_base64': base64Encode(bytes),
    };
  }

  /// Vérifie que [user] peut lire la demande décrite par [requestRow].
  void _checkReadPermission(Map<String, dynamic> requestRow, User user) {
    final isOwner = requestRow['user_id'] == user.id;
    final isAgent = user.role == UserRole.agent &&
        user.serviceId == requestRow['service_id'];
    final isAdmin = user.role == UserRole.admin;

    if (!isOwner && !isAgent && !isAdmin) {
      throw RequestException('Accès refusé à cette demande');
    }
  }
}
