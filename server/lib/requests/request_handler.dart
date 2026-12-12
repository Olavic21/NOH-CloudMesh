/// Handler pour les actions du module Gestion des Demandes.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import '../auth/auth_service.dart';
import 'request_service.dart';

/// Handler pour les demandes administratives.
class RequestHandler {
  RequestHandler._();

  static final RequestHandler _instance = RequestHandler._();
  static RequestHandler get instance => _instance;

  final AuthService _auth = AuthService.instance;
  final RequestService _requests = RequestService.instance;

  /// Traite une requête du module demandes.
  Future<Response> handle(Request request) async {
    // Toutes les actions exigent un token valide
    final token = request.token;
    if (token == null || token.isEmpty) {
      return Response.unauthorized(request.requestId);
    }

    final user = await _auth.getUserByToken(token);
    if (user == null) {
      return Response.unauthorized(request.requestId);
    }

    try {
      switch (request.action) {
        case RequestAction.getServices:
          return await _handleGetServices(request);
        case RequestAction.submitRequest:
          return await _handleSubmitRequest(request, user);
        case RequestAction.getMyRequests:
          return await _handleGetMyRequests(request, user);
        case RequestAction.getServiceRequests:
          return await _handleGetServiceRequests(request, user);
        case RequestAction.getRequestDetails:
          return await _handleGetRequestDetails(request, user);
        case RequestAction.updateRequestStatus:
          return await _handleUpdateRequestStatus(request, user);
        case RequestAction.uploadAttachment:
          return await _handleUploadAttachment(request, user);
        case RequestAction.downloadAttachment:
          return await _handleDownloadAttachment(request, user);
        case RequestAction.updateService:
          return await _handleUpdateService(request, user);
        default:
          return Response.error(
            request.requestId,
            'Invalid action for RequestHandler',
          );
      }
    } on RequestException catch (e) {
      return Response.error(request.requestId, e.message);
    } catch (e) {
      return Response.error(request.requestId, 'Server error: $e');
    }
  }

  /// GET_SERVICES : liste les services disponibles.
  Future<Response> _handleGetServices(Request request) async {
    final services = await _requests.listServices();
    return Response.success(request.requestId, data: {'services': services});
  }

  /// SUBMIT_REQUEST : crée une demande.
  Future<Response> _handleSubmitRequest(Request request, User user) async {
    if (user.role != UserRole.student && user.role != UserRole.admin) {
      return Response.error(
        request.requestId,
        'Seuls les étudiants peuvent soumettre des demandes',
      );
    }

    final payload = request.payload;
    if (payload == null) {
      return Response.error(request.requestId, 'Missing payload');
    }

    final requestTypeStr = payload['request_type'] as String?;
    final description = payload['description'] as String?;
    final serviceId = payload['service_id'] as int?;

    if (requestTypeStr == null || description == null || serviceId == null) {
      return Response.error(
        request.requestId,
        'Missing required fields: request_type, description, service_id',
      );
    }

    final created = await _requests.submitRequest(
      userId: user.id,
      requestType: RequestType.fromString(requestTypeStr),
      description: description,
      serviceId: serviceId,
    );

    return Response.success(
      request.requestId,
      data: {'request': created.toJson()},
    );
  }

  /// GET_MY_REQUESTS : demandes de l'utilisateur connecté.
  Future<Response> _handleGetMyRequests(Request request, User user) async {
    final requests = await _requests.getUserRequests(user.id);
    return Response.success(
      request.requestId,
      data: {
        'requests': requests.map((r) => r.toJson()).toList(),
      },
    );
  }

  /// GET_SERVICE_REQUESTS : demandes du service de l'agent (ou toutes pour admin).
  Future<Response> _handleGetServiceRequests(
    Request request,
    User user,
  ) async {
    final requests = await _requests.getServiceRequests(user);
    return Response.success(
      request.requestId,
      data: {
        'requests': requests.map((r) => r.toJson()).toList(),
      },
    );
  }

  /// GET_REQUEST_DETAILS : détails + historique + pièces jointes.
  Future<Response> _handleGetRequestDetails(Request request, User user) async {
    final payload = request.payload;
    final requestId = payload?['request_id'] as int?;
    if (requestId == null) {
      return Response.error(request.requestId, 'Missing request_id');
    }

    final details = await _requests.getRequestDetails(requestId, user);
    return Response.success(request.requestId, data: details);
  }

  /// UPDATE_REQUEST_STATUS : changement de statut (agent/admin).
  Future<Response> _handleUpdateRequestStatus(
    Request request,
    User user,
  ) async {
    final payload = request.payload;
    if (payload == null) {
      return Response.error(request.requestId, 'Missing payload');
    }

    final requestId = payload['request_id'] as int?;
    final newStatusStr = payload['new_status'] as String?;
    final comment = payload['comment'] as String?;

    if (requestId == null || newStatusStr == null) {
      return Response.error(
        request.requestId,
        'Missing required fields: request_id, new_status',
      );
    }

    final updated = await _requests.updateRequestStatus(
      requestId: requestId,
      newStatus: RequestStatus.fromString(newStatusStr),
      comment: comment,
      actor: user,
    );

    return Response.success(
      request.requestId,
      data: {'request': updated.toJson()},
    );
  }

  /// UPLOAD_ATTACHMENT : upload d'une pièce jointe (contenu base64).
  Future<Response> _handleUploadAttachment(Request request, User user) async {
    final payload = request.payload;
    if (payload == null) {
      return Response.error(request.requestId, 'Missing payload');
    }

    final requestId = payload['request_id'] as int?;
    final fileName = payload['file_name'] as String?;
    final mimeType = payload['mime_type'] as String?;
    final contentBase64 = payload['content_base64'] as String?;
    final checksum = payload['checksum_sha256'] as String?;

    if (requestId == null ||
        fileName == null ||
        mimeType == null ||
        contentBase64 == null) {
      return Response.error(
        request.requestId,
        'Missing required fields: request_id, file_name, mime_type, content_base64',
      );
    }

    List<int> bytes;
    try {
      bytes = base64Decode(contentBase64);
    } catch (_) {
      return Response.error(request.requestId, 'Invalid base64 content');
    }

    final info = await _requests.uploadAttachment(
      requestId: requestId,
      fileName: fileName,
      mimeType: mimeType,
      bytes: bytes,
      checksumSha256: checksum ?? sha256.convert(bytes).toString(),
      user: user,
    );

    return Response.success(
      request.requestId,
      data: {'attachment': info.toJson()},
    );
  }

  /// UPDATE_SERVICE : active/désactive un service (admin).
  Future<Response> _handleUpdateService(Request request, User user) async {
    if (user.role != UserRole.admin) {
      return Response.error(
        request.requestId,
        'Seul un administrateur peut modifier un service',
      );
    }

    final payload = request.payload;
    final serviceId = payload?['service_id'] as int?;
    final isActive = payload?['is_active'] as bool?;

    if (serviceId == null || isActive == null) {
      return Response.error(
        request.requestId,
        'Missing required fields: service_id, is_active',
      );
    }

    final ok = await _requests.setServiceActive(
      serviceId: serviceId,
      isActive: isActive,
    );
    if (!ok) {
      return Response.error(request.requestId, 'Service introuvable');
    }

    return Response.success(
      request.requestId,
      data: {'service_id': serviceId, 'is_active': isActive},
    );
  }

  /// DOWNLOAD_ATTACHMENT : télécharge une pièce jointe (base64).
  Future<Response> _handleDownloadAttachment(
    Request request,
    User user,
  ) async {
    final payload = request.payload;
    final attachmentId = payload?['attachment_id'] as int?;
    if (attachmentId == null) {
      return Response.error(request.requestId, 'Missing attachment_id');
    }

    final result = await _requests.downloadAttachment(attachmentId, user);
    return Response.success(request.requestId, data: result);
  }
}
