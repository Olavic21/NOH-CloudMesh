import 'package:client/features/notifications/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noh_common/protocol.dart';

void main() {
  group('NotificationsService', () {
    test('envoie GET_NOTIFICATIONS et décode la page', () async {
      Request? captured;

      final service = NotificationsService(
        sender: (request) async {
          captured = request;
          return Response.success(request.requestId, data: _pageData());
        },
        tokenProvider: () => 'token-123',
      );

      final page = await service.fetch(unreadOnly: true, limit: 10, offset: 5);

      expect(page.notifications, hasLength(1));
      expect(page.notifications.first.isRead, isFalse);
      expect(page.unreadCount, 1);
      expect(captured, isNotNull);
      expect(captured!.action, RequestAction.getNotifications);
      expect(captured!.token, 'token-123');
      expect(captured!.payload, {
        'unread_only': true,
        'limit': 10,
        'offset': 5,
      });
    });

    test('refuse une requête sans jeton', () async {
      var called = false;

      final service = NotificationsService(
        sender: (request) async {
          called = true;
          return Response.success(request.requestId);
        },
        tokenProvider: () => null,
      );

      await expectLater(
        service.fetch(),
        throwsA(isA<NotificationsException>()),
      );
      expect(called, isFalse);
    });

    test('remonte le message d\'erreur du serveur', () async {
      final service = NotificationsService(
        sender: (request) async =>
            Response.error(request.requestId, 'Erreur serveur'),
        tokenProvider: () => 'token',
      );

      await expectLater(
        service.fetch(),
        throwsA(
          isA<NotificationsException>().having(
            (error) => error.message,
            'message',
            'Erreur serveur',
          ),
        ),
      );
    });

    test('refuse une réponse sans données', () async {
      final service = NotificationsService(
        sender: (request) async => Response.success(request.requestId),
        tokenProvider: () => 'token',
      );

      await expectLater(
        service.fetch(),
        throwsA(isA<NotificationsException>()),
      );
    });

    test('acquitte une notification', () async {
      Request? captured;

      final service = NotificationsService(
        sender: (request) async {
          captured = request;
          return Response.success(
            request.requestId,
            data: {'notification': _notificationJson(isRead: true)},
          );
        },
        tokenProvider: () => 'token',
      );

      final notification = await service.acknowledge(4);

      expect(notification.id, 4);
      expect(notification.isRead, isTrue);
      expect(captured!.action, RequestAction.acknowledgeNotification);
      expect(captured!.payload, {'notification_id': 4});
    });

    test('signale une notification introuvable', () async {
      final service = NotificationsService(
        sender: (request) async => Response(
          requestId: request.requestId,
          status: ResponseStatus.notFound,
          error: 'Notification not found',
        ),
        tokenProvider: () => 'token',
      );

      await expectLater(
        service.acknowledge(404),
        throwsA(
          isA<NotificationsException>().having(
            (error) => error.message,
            'message',
            'Notification introuvable.',
          ),
        ),
      );
    });
  });
}

Map<String, dynamic> _pageData() {
  return {
    'notifications': [_notificationJson(isRead: false)],
    'count': 1,
    'unread_count': 1,
  };
}

Map<String, dynamic> _notificationJson({required bool isRead}) {
  return {
    'id': 4,
    'user_id': 7,
    'event_id': 'evt-4',
    'event_type': 'REQUEST_APPROVED',
    'payload': {
      'title': 'Demande approuvée',
      'message': 'Votre demande a été approuvée.',
    },
    'request_id': 42,
    'is_read': isRead,
    'read_at': isRead ? '2026-12-12T11:00:00.000Z' : null,
    'created_at': '2026-12-12T10:00:00.000Z',
  };
}
