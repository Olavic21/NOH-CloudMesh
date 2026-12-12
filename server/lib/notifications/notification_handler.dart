/// Handler des requêtes GET_NOTIFICATIONS et ACKNOWLEDGE_NOTIFICATION.
library;

import 'dart:math' as math;

import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';

import '../auth/auth_service.dart';
import 'notification_service.dart';

/// Handler pour les actions liées aux notifications.
class NotificationHandler {
  NotificationHandler({
    NotificationsService? service,
    Future<User?> Function(String token)? authenticate,
  })  : _service = service ?? NotificationsService.instance,
        _authenticate = authenticate ?? AuthService.instance.getUserByToken;

  static final NotificationHandler instance = NotificationHandler();

  final NotificationsService _service;
  final Future<User?> Function(String token) _authenticate;

  /// Traite une requête de notification.
  Future<Response> handle(Request request) async {
    switch (request.action) {
      case RequestAction.getNotifications:
        return _handleGetNotifications(request);
      case RequestAction.acknowledgeNotification:
        return _handleAcknowledgeNotification(request);
      default:
        return Response.error(
          request.requestId,
          'Invalid action for NotificationHandler',
        );
    }
  }

  /// GET_NOTIFICATIONS : liste les notifications de l'utilisateur connecté.
  ///
  /// Payload optionnel :
  /// - `unread_only` (bool) : ne retourner que les notifications non lues
  /// - `limit` (int, 1..100) : nombre maximum de résultats (50 par défaut)
  /// - `offset` (int >= 0) : décalage de pagination
  Future<Response> _handleGetNotifications(Request request) async {
    final user = await _authenticateRequest(request);
    if (user == null) {
      return Response.unauthorized(request.requestId);
    }

    final payload = request.payload ?? const <String, dynamic>{};

    final unreadOnly = payload['unread_only'];
    if (unreadOnly != null && unreadOnly is! bool) {
      return Response.error(
        request.requestId,
        'unread_only must be a boolean',
      );
    }

    final limit = _readInt(
      payload['limit'],
      defaultValue: NotificationsService.defaultLimit,
    );
    if (limit == null || limit < 1) {
      return Response.error(
        request.requestId,
        'limit must be a positive integer',
      );
    }

    final offset = _readInt(payload['offset'], defaultValue: 0);
    if (offset == null || offset < 0) {
      return Response.error(
        request.requestId,
        'offset must be a positive integer or zero',
      );
    }

    try {
      final notifications = await _service.listForUser(
        user.id,
        unreadOnly: unreadOnly as bool? ?? false,
        limit: math.min(limit, NotificationsService.maxLimit),
        offset: offset,
      );
      final unreadCount = await _service.countUnread(user.id);

      return Response.success(
        request.requestId,
        data: {
          'notifications': notifications.map((n) => n.toJson()).toList(),
          'count': notifications.length,
          'unread_count': unreadCount,
        },
      );
    } catch (e) {
      // Détail technique journalisé côté serveur, jamais renvoyé au client.
      print('GET_NOTIFICATIONS failed for user ${user.id}: $e');
      return Response.error(
        request.requestId,
        'Unable to load notifications',
      );
    }
  }

  /// ACKNOWLEDGE_NOTIFICATION : marque une notification comme lue.
  ///
  /// Payload obligatoire : `notification_id` (int > 0).
  Future<Response> _handleAcknowledgeNotification(Request request) async {
    final user = await _authenticateRequest(request);
    if (user == null) {
      return Response.unauthorized(request.requestId);
    }

    final payload = request.payload;
    if (payload == null) {
      return Response.error(request.requestId, 'Missing payload');
    }

    final notificationId = payload['notification_id'];
    if (notificationId is! int || notificationId < 1) {
      return Response.error(
        request.requestId,
        'notification_id must be a positive integer',
      );
    }

    try {
      final notification = await _service.acknowledge(
        userId: user.id,
        notificationId: notificationId,
      );

      if (notification == null) {
        return Response(
          requestId: request.requestId,
          status: ResponseStatus.notFound,
          error: 'Notification not found',
        );
      }

      return Response.success(
        request.requestId,
        data: {'notification': notification.toJson()},
      );
    } catch (e) {
      print('ACKNOWLEDGE_NOTIFICATION failed for user ${user.id}: $e');
      return Response.error(
        request.requestId,
        'Unable to acknowledge notification',
      );
    }
  }

  /// Vérifie le jeton et retourne l'utilisateur associé, ou `null`.
  Future<User?> _authenticateRequest(Request request) async {
    final token = request.token;
    if (token == null || token.isEmpty) return null;

    try {
      return await _authenticate(token);
    } catch (e) {
      print('Notification authentication failed: $e');
      return null;
    }
  }

  /// Lit un entier optionnel du payload.
  ///
  /// Retourne la valeur par défaut si le champ est absent, `null` si le type
  /// est invalide.
  int? _readInt(dynamic value, {required int defaultValue}) {
    if (value == null) return defaultValue;
    return value is int ? value : null;
  }
}
