/// Modèle d'une notification côté client.
library;

import 'dart:convert';

/// Notification destinée à l'utilisateur connecté.
class AppNotification {
  AppNotification({
    required this.id,
    required this.userId,
    required this.eventId,
    required this.eventType,
    required this.payload,
    required this.isRead,
    required this.createdAt,
    this.requestId,
    this.readAt,
  });

  /// Identifiant unique de la notification.
  final int id;

  /// Utilisateur destinataire.
  final int userId;

  /// Identifiant d'événement unique.
  final String eventId;

  /// Type d'événement (STATUS_CHANGED, REQUEST_APPROVED, etc.).
  final String eventType;

  /// Données complémentaires (titre, message, statuts, etc.).
  final Map<String, dynamic> payload;

  /// Demande concernée, si applicable.
  final int? requestId;

  /// Vrai si la notification a été lue.
  final bool isRead;

  /// Date d'acquittement.
  final DateTime? readAt;

  /// Date de création.
  final DateTime createdAt;

  /// Crée une notification depuis le JSON du serveur.
  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final createdAt = _parseDate(json['created_at']);
    if (createdAt == null) {
      throw const FormatException('Notification sans created_at');
    }

    return AppNotification(
      id: json['id'] as int,
      userId: json['user_id'] as int,
      eventId: json['event_id'] as String,
      eventType: json['event_type'] as String,
      payload: _parsePayload(json['payload']),
      requestId: json['request_id'] as int?,
      isRead: json['is_read'] as bool? ?? false,
      readAt: _parseDate(json['read_at']),
      createdAt: createdAt,
    );
  }

  /// Copie la notification avec un état de lecture modifié.
  AppNotification copyWith({bool? isRead, DateTime? readAt}) {
    return AppNotification(
      id: id,
      userId: userId,
      eventId: eventId,
      eventType: eventType,
      payload: payload,
      requestId: requestId,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }
}

/// Page de notifications retournée par `GET_NOTIFICATIONS`.
class NotificationsPage {
  const NotificationsPage({
    required this.notifications,
    required this.unreadCount,
  });

  final List<AppNotification> notifications;
  final int unreadCount;

  factory NotificationsPage.fromJson(Map<String, dynamic> json) {
    final rawList = json['notifications'] as List<dynamic>? ?? const [];
    final notifications = rawList
        .map((item) => AppNotification.fromJson(item as Map<String, dynamic>))
        .toList();

    return NotificationsPage(
      notifications: notifications,
      unreadCount:
          json['unread_count'] as int? ??
          notifications.where((notification) => !notification.isRead).length,
    );
  }
}

/// Parse une date ISO8601 renvoyée par le serveur.
DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.parse(value);
  throw ArgumentError('Cannot parse date from: $value (${value.runtimeType})');
}

/// Parse le payload JSON, éventuellement retourné sous forme de chaîne.
Map<String, dynamic> _parsePayload(dynamic value) {
  if (value == null) return <String, dynamic>{};
  if (value is Map) return Map<String, dynamic>.from(value);
  if (value is String && value.isNotEmpty) {
    final decoded = jsonDecode(value);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  }
  return <String, dynamic>{};
}
