/// Modèle d'une notification persistée pour un utilisateur.
library;

import 'dart:convert';

/// Notification destinée à un utilisateur unique.
class Notification {
  Notification({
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

  /// Identifiant d'événement unique (permet la déduplication).
  final String eventId;

  /// Type d'événement (STATUS_CHANGED, REQUEST_APPROVED, etc.).
  final String eventType;

  /// Données utiles au client (titre, message, statuts, etc.).
  final Map<String, dynamic> payload;

  /// Demande concernée, si la notification est liée à une demande.
  ///
  /// TODO: ajouter FK vers requests(id) après merge de feature/requests-module.
  final int? requestId;

  /// Vrai si la notification a été lue (acquittée).
  final bool isRead;

  /// Date d'acquittement.
  final DateTime? readAt;

  /// Date de création.
  final DateTime createdAt;

  /// Crée une notification depuis une ligne PostgreSQL.
  factory Notification.fromRow(Map<String, dynamic> row) {
    final createdAt = _parseDate(row['created_at']);
    if (createdAt == null) {
      throw const FormatException('Notification sans created_at');
    }

    return Notification(
      id: row['id'] as int,
      userId: row['user_id'] as int,
      eventId: row['event_id'] as String,
      eventType: row['event_type'] as String,
      payload: _parsePayload(row['payload']),
      requestId: row['request_id'] as int?,
      isRead: row['is_read'] as bool? ?? false,
      readAt: _parseDate(row['read_at']),
      createdAt: createdAt,
    );
  }

  /// Convertit la notification en JSON pour la réponse TCP.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'event_id': eventId,
      'event_type': eventType,
      'payload': payload,
      'request_id': requestId,
      'is_read': isRead,
      'read_at': readAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }
}

/// Parse une date PostgreSQL (DateTime) ou JSON (String ISO8601).
DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.parse(value);
  throw ArgumentError('Cannot parse date from: $value (${value.runtimeType})');
}

/// Parse une colonne JSONB retournée en Map ou en String par le driver.
Map<String, dynamic> _parsePayload(dynamic value) {
  if (value == null) return <String, dynamic>{};
  if (value is Map) return Map<String, dynamic>.from(value);
  if (value is String) {
    if (value.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(value);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  }
  throw FormatException('Invalid notification payload: ${value.runtimeType}');
}
