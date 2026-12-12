import 'package:client/features/notifications/notification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppNotification', () {
    test('décode une notification JSON', () {
      final notification = AppNotification.fromJson({
        'id': 1,
        'user_id': 7,
        'event_id': 'evt-1',
        'event_type': 'REQUEST_APPROVED',
        'payload': {
          'title': 'Demande approuvée',
          'message': 'Votre demande a été approuvée.',
        },
        'request_id': 42,
        'is_read': false,
        'read_at': null,
        'created_at': '2026-12-12T10:00:00.000Z',
      });

      expect(notification.id, 1);
      expect(notification.userId, 7);
      expect(notification.eventType, 'REQUEST_APPROVED');
      expect(notification.payload['title'], 'Demande approuvée');
      expect(notification.requestId, 42);
      expect(notification.isRead, isFalse);
      expect(notification.readAt, isNull);
      expect(notification.createdAt, DateTime.utc(2026, 12, 12, 10));
    });

    test('décode un payload retourné en chaîne', () {
      final notification = AppNotification.fromJson({
        'id': 2,
        'user_id': 7,
        'event_id': 'evt-2',
        'event_type': 'STATUS_CHANGED',
        'payload': '{"previous_status":"SUBMITTED","new_status":"IN_REVIEW"}',
        'request_id': null,
        'is_read': true,
        'read_at': '2026-12-12T11:00:00.000Z',
        'created_at': '2026-12-12T10:00:00.000Z',
      });

      expect(notification.payload['new_status'], 'IN_REVIEW');
      expect(notification.isRead, isTrue);
      expect(notification.readAt, DateTime.utc(2026, 12, 12, 11));
    });

    test('copyWith met à jour l\'état de lecture', () {
      final notification = AppNotification(
        id: 3,
        userId: 7,
        eventId: 'evt-3',
        eventType: 'STATUS_CHANGED',
        payload: const {},
        isRead: false,
        createdAt: DateTime.utc(2026, 12, 12),
      );

      final read = notification.copyWith(
        isRead: true,
        readAt: DateTime.utc(2026, 12, 12, 11),
      );

      expect(read.isRead, isTrue);
      expect(read.readAt, DateTime.utc(2026, 12, 12, 11));
      expect(notification.isRead, isFalse);
    });

    test('refuse une notification sans date de création', () {
      expect(
        () => AppNotification.fromJson({
          'id': 4,
          'user_id': 7,
          'event_id': 'evt-4',
          'event_type': 'STATUS_CHANGED',
          'payload': <String, dynamic>{},
          'request_id': null,
          'is_read': false,
          'read_at': null,
          'created_at': null,
        }),
        throwsFormatException,
      );
    });
  });

  group('NotificationsPage', () {
    test('décode la liste et le compteur non lu', () {
      final page = NotificationsPage.fromJson({
        'notifications': [
          {
            'id': 1,
            'user_id': 7,
            'event_id': 'evt-1',
            'event_type': 'STATUS_CHANGED',
            'payload': <String, dynamic>{},
            'request_id': null,
            'is_read': false,
            'read_at': null,
            'created_at': '2026-12-12T10:00:00.000Z',
          },
        ],
        'count': 1,
        'unread_count': 1,
      });

      expect(page.notifications, hasLength(1));
      expect(page.unreadCount, 1);
    });

    test('calcule le compteur non lu si absent', () {
      final page = NotificationsPage.fromJson({'notifications': const []});

      expect(page.notifications, isEmpty);
      expect(page.unreadCount, 0);
    });
  });
}
