/// Service client de gestion des notifications.
library;

import 'dart:math';

import 'package:noh_common/protocol.dart';

import '../../services/auth_service.dart';
import 'notification.dart';

/// Envoie une requête sur la connexion TCP active.
typedef RequestSender = Future<Response> Function(Request request);

/// Fournit le jeton de session courant.
typedef TokenProvider = String? Function();

/// Erreur métier destinée à l'interface utilisateur.
class NotificationsException implements Exception {
  const NotificationsException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Service d'accès aux notifications de l'utilisateur connecté.
class NotificationsService {
  NotificationsService({RequestSender? sender, TokenProvider? tokenProvider})
    : _send = sender ?? _defaultSender,
      _tokenProvider = tokenProvider ?? _defaultTokenProvider;

  /// Instance partagée utilisée par l'application.
  static final NotificationsService instance = NotificationsService();

  final RequestSender _send;
  final TokenProvider _tokenProvider;

  /// Récupère les notifications de l'utilisateur connecté.
  Future<NotificationsPage> fetch({
    bool unreadOnly = false,
    int limit = 50,
    int offset = 0,
  }) async {
    final token = _requireToken();

    final request = Request(
      requestId: _generateRequestId(),
      action: RequestAction.getNotifications,
      token: token,
      payload: {'unread_only': unreadOnly, 'limit': limit, 'offset': offset},
    );

    final response = await _send(request);

    if (response.status != ResponseStatus.success) {
      throw NotificationsException(
        response.error ?? 'Impossible de charger les notifications.',
      );
    }

    final data = response.data;
    if (data == null) {
      throw const NotificationsException('Réponse du serveur invalide.');
    }

    try {
      return NotificationsPage.fromJson(data);
    } catch (_) {
      throw const NotificationsException('Réponse du serveur invalide.');
    }
  }

  /// Marque une notification comme lue.
  Future<AppNotification> acknowledge(int notificationId) async {
    final token = _requireToken();

    final request = Request(
      requestId: _generateRequestId(),
      action: RequestAction.acknowledgeNotification,
      token: token,
      payload: {'notification_id': notificationId},
    );

    final response = await _send(request);

    if (response.status == ResponseStatus.notFound) {
      throw const NotificationsException('Notification introuvable.');
    }

    if (response.status != ResponseStatus.success) {
      throw NotificationsException(
        response.error ?? 'Impossible de mettre à jour la notification.',
      );
    }

    final raw = response.data?['notification'];
    if (raw is! Map) {
      throw const NotificationsException('Réponse du serveur invalide.');
    }

    try {
      return AppNotification.fromJson(Map<String, dynamic>.from(raw));
    } catch (_) {
      throw const NotificationsException('Réponse du serveur invalide.');
    }
  }

  String _requireToken() {
    final token = _tokenProvider();
    if (token == null || token.isEmpty) {
      throw const NotificationsException(
        'Vous devez être connecté pour consulter vos notifications.',
      );
    }
    return token;
  }

  static Future<Response> _defaultSender(Request request) {
    return AuthService.instance.sendRequest(request);
  }

  static String? _defaultTokenProvider() {
    return AuthService.instance.token;
  }

  String _generateRequestId() {
    final random = Random();
    return 'req-${random.nextInt(1000000)}';
  }
}
