/// Service de persistance et de lecture des notifications.
library;

import 'dart:convert';

import '../database/database.dart';
import '../src/net/client_registry.dart';
import 'notification.dart';

/// Service d'accès aux notifications en base de données.
class NotificationsService {
  NotificationsService({DatabaseService? database})
      : _db = database ?? DatabaseService.instance;

  static final NotificationsService instance = NotificationsService();

  /// Nombre de notifications retournées par défaut.
  static const int defaultLimit = 50;

  /// Nombre maximal de notifications retournées en une requête.
  static const int maxLimit = 100;

  static const String _columns =
      'id, user_id, event_id, event_type, payload, request_id, '
      'is_read, read_at, created_at';

  final DatabaseService _db;

  /// Récupère les notifications d'un utilisateur, de la plus récente à la plus
  /// ancienne.
  Future<List<Notification>> listForUser(
    int userId, {
    bool unreadOnly = false,
    int limit = defaultLimit,
    int offset = 0,
  }) async {
    final unreadFilter = unreadOnly ? ' AND is_read = FALSE' : '';

    final rows = await _db.queryAll(
      'SELECT $_columns FROM notifications '
      'WHERE user_id = @user_id$unreadFilter '
      'ORDER BY created_at DESC, id DESC '
      'LIMIT @limit OFFSET @offset',
      parameters: {
        'user_id': userId,
        'limit': limit,
        'offset': offset,
      },
    );

    return rows.map(Notification.fromRow).toList();
  }

  /// Insère une notification pour un utilisateur.
  ///
  /// L'`event_id` unique garantit la déduplication : un événement déjà
  /// enregistré retourne `null` sans erreur.
  Future<Notification?> create({
    required int userId,
    required String eventId,
    required String eventType,
    Map<String, dynamic> payload = const {},
    int? requestId,
  }) async {
    final row = await _db.queryOne(
      'INSERT INTO notifications '
      '(user_id, event_id, event_type, payload, request_id) '
      'VALUES (@user_id, @event_id, @event_type, @payload::jsonb, @request_id) '
      'ON CONFLICT (event_id) DO NOTHING '
      'RETURNING $_columns',
      parameters: {
        'user_id': userId,
        'event_id': eventId,
        'event_type': eventType,
        'payload': jsonEncode(payload),
        'request_id': requestId,
      },
    );

    final notification = row == null ? null : Notification.fromRow(row);

    // Pousser l'événement aux connexions de l'utilisateur (temps réel)
    if (notification != null) {
      ClientRegistry.instance.publishToUser(
        userId,
        'NOTIFICATION',
        notification.toJson(),
      );
    }

    return notification;
  }

  /// Compte les notifications non lues d'un utilisateur.
  Future<int> countUnread(int userId) async {
    final row = await _db.queryOne(
      'SELECT COUNT(*) AS count FROM notifications '
      'WHERE user_id = @user_id AND is_read = FALSE',
      parameters: {'user_id': userId},
    );

    return (row?['count'] as num?)?.toInt() ?? 0;
  }

  /// Marque une notification comme lue.
  ///
  /// Retourne la notification mise à jour, ou `null` si elle n'existe pas ou
  /// n'appartient pas à cet utilisateur. L'opération est idempotente : une
  /// notification déjà lue conserve sa date de lecture.
  Future<Notification?> acknowledge({
    required int userId,
    required int notificationId,
  }) async {
    final row = await _db.queryOne(
      'UPDATE notifications '
      'SET is_read = TRUE, read_at = COALESCE(read_at, CURRENT_TIMESTAMP) '
      'WHERE id = @notification_id AND user_id = @user_id '
      'RETURNING $_columns',
      parameters: {
        'notification_id': notificationId,
        'user_id': userId,
      },
    );

    return row == null ? null : Notification.fromRow(row);
  }
}
