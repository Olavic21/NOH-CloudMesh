import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import 'package:noh_server/notifications/notification.dart';
import 'package:noh_server/notifications/notification_handler.dart';
import 'package:noh_server/notifications/notification_service.dart';
import 'package:test/test.dart';

void main() {
  late _FakeNotificationsService service;
  late User user;
  late NotificationHandler handler;

  setUp(() {
    service = _FakeNotificationsService();
    user = User(
      id: 7,
      username: 'habiba',
      email: 'habiba@noh.edu',
      role: UserRole.student,
    );
    handler = NotificationHandler(
      service: service,
      authenticate: (token) async => token == 'valid' ? user : null,
    );
  });

  group('GET_NOTIFICATIONS', () {
    test('refuse une requête sans jeton', () async {
      final response = await handler.handle(
        _request(RequestAction.getNotifications, token: null),
      );

      expect(response.status, ResponseStatus.unauthorized);
      expect(response.requestId, 'req-1');
      expect(service.lastUserId, isNull);
    });

    test('refuse un jeton invalide', () async {
      final response = await handler.handle(
        _request(RequestAction.getNotifications, token: 'invalid'),
      );

      expect(response.status, ResponseStatus.unauthorized);
      expect(service.lastUserId, isNull);
    });

    test('retourne les notifications avec les valeurs par défaut', () async {
      service.notifications = [_notification(id: 1), _notification(id: 2)];
      service.unreadCount = 1;

      final response = await handler.handle(
        _request(RequestAction.getNotifications),
      );

      expect(response.status, ResponseStatus.success);
      final data = response.data!;
      expect(data['count'], 2);
      expect(data['unread_count'], 1);
      expect((data['notifications'] as List).length, 2);
      expect(service.lastUserId, 7);
      expect(service.lastUnreadOnly, isFalse);
      expect(service.lastLimit, NotificationsService.defaultLimit);
      expect(service.lastOffset, 0);
    });

    test('transmet les filtres et borne la limite à 100', () async {
      final response = await handler.handle(
        _request(
          RequestAction.getNotifications,
          payload: {'unread_only': true, 'limit': 500, 'offset': 2},
        ),
      );

      expect(response.status, ResponseStatus.success);
      expect(service.lastUnreadOnly, isTrue);
      expect(service.lastLimit, NotificationsService.maxLimit);
      expect(service.lastOffset, 2);
    });

    test('refuse une limite non entière', () async {
      final response = await handler.handle(
        _request(RequestAction.getNotifications, payload: {'limit': '10'}),
      );

      expect(response.status, ResponseStatus.error);
      expect(service.lastUserId, isNull);
    });

    test('refuse une limite nulle', () async {
      final response = await handler.handle(
        _request(RequestAction.getNotifications, payload: {'limit': 0}),
      );

      expect(response.status, ResponseStatus.error);
    });

    test('refuse un offset négatif', () async {
      final response = await handler.handle(
        _request(RequestAction.getNotifications, payload: {'offset': -1}),
      );

      expect(response.status, ResponseStatus.error);
    });

    test('refuse un unread_only non booléen', () async {
      final response = await handler.handle(
        _request(RequestAction.getNotifications,
            payload: {'unread_only': 'yes'}),
      );

      expect(response.status, ResponseStatus.error);
    });

    test('ne divulgue pas les erreurs internes', () async {
      service.failure = StateError('boom: relation notifications absente');

      final response = await handler.handle(
        _request(RequestAction.getNotifications),
      );

      expect(response.status, ResponseStatus.error);
      expect(response.error, 'Unable to load notifications');
      expect(response.error, isNot(contains('boom')));
    });
  });

  group('ACKNOWLEDGE_NOTIFICATION', () {
    test('marque la notification comme lue', () async {
      service.acknowledged = _notification(id: 5, isRead: true);

      final response = await handler.handle(
        _request(
          RequestAction.acknowledgeNotification,
          payload: {'notification_id': 5},
        ),
      );

      expect(response.status, ResponseStatus.success);
      final data = response.data!;
      expect((data['notification'] as Map)['id'], 5);
      expect(service.lastUserId, 7);
      expect(service.lastAcknowledgedId, 5);
    });

    test('refuse un payload absent', () async {
      final response = await handler.handle(
        _request(RequestAction.acknowledgeNotification),
      );

      expect(response.status, ResponseStatus.error);
      expect(service.lastAcknowledgedId, isNull);
    });

    test('refuse un identifiant invalide', () async {
      final response = await handler.handle(
        _request(
          RequestAction.acknowledgeNotification,
          payload: {'notification_id': '5'},
        ),
      );

      expect(response.status, ResponseStatus.error);
      expect(service.lastAcknowledgedId, isNull);
    });

    test('retourne NOT_FOUND pour une notification inconnue', () async {
      service.acknowledged = null;

      final response = await handler.handle(
        _request(
          RequestAction.acknowledgeNotification,
          payload: {'notification_id': 999},
        ),
      );

      expect(response.status, ResponseStatus.notFound);
      expect(service.lastAcknowledgedId, 999);
    });

    test('ne divulgue pas les erreurs internes', () async {
      service.failure = StateError('boom');

      final response = await handler.handle(
        _request(
          RequestAction.acknowledgeNotification,
          payload: {'notification_id': 5},
        ),
      );

      expect(response.status, ResponseStatus.error);
      expect(response.error, 'Unable to acknowledge notification');
    });
  });

  test('refuse une action non prise en charge', () async {
    final response = await handler.handle(
      _request(RequestAction.login),
    );

    expect(response.status, ResponseStatus.error);
  });

  test('retourne UNAUTHORIZED si la vérification du jeton échoue', () async {
    final failingHandler = NotificationHandler(
      service: service,
      authenticate: (token) async => throw StateError('database down'),
    );

    final response = await failingHandler.handle(
      _request(RequestAction.getNotifications),
    );

    expect(response.status, ResponseStatus.unauthorized);
  });
}

Request _request(
  RequestAction action, {
  String? token = 'valid',
  Map<String, dynamic>? payload,
}) {
  return Request(
    requestId: 'req-1',
    action: action,
    token: token,
    payload: payload,
  );
}

Notification _notification({required int id, bool isRead = false}) {
  return Notification(
    id: id,
    userId: 7,
    eventId: 'evt-$id',
    eventType: 'STATUS_CHANGED',
    payload: {
      'title': 'Notification $id',
      'message': 'Message $id',
    },
    isRead: isRead,
    readAt: isRead ? DateTime.utc(2026, 12, 12, 11) : null,
    createdAt: DateTime.utc(2026, 12, 12, 10),
  );
}

class _FakeNotificationsService implements NotificationsService {
  List<Notification> notifications = [];
  int unreadCount = 0;
  Notification? acknowledged;
  Object? failure;

  int? lastUserId;
  bool? lastUnreadOnly;
  int? lastLimit;
  int? lastOffset;
  int? lastAcknowledgedId;

  @override
  Future<List<Notification>> listForUser(
    int userId, {
    bool unreadOnly = false,
    int limit = NotificationsService.defaultLimit,
    int offset = 0,
  }) async {
    if (failure != null) throw failure!;
    lastUserId = userId;
    lastUnreadOnly = unreadOnly;
    lastLimit = limit;
    lastOffset = offset;
    return notifications;
  }

  @override
  Future<int> countUnread(int userId) async {
    if (failure != null) throw failure!;
    lastUserId = userId;
    return unreadCount;
  }

  @override
  Future<Notification?> create({
    required int userId,
    required String eventId,
    required String eventType,
    Map<String, dynamic> payload = const {},
    int? requestId,
  }) async {
    return null;
  }

  @override
  Future<Notification?> acknowledge({
    required int userId,
    required int notificationId,
  }) async {
    if (failure != null) throw failure!;
    lastUserId = userId;
    lastAcknowledgedId = notificationId;
    return acknowledged;
  }
}
