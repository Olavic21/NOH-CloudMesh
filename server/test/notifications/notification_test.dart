import 'package:noh_server/notifications/notification.dart';
import 'package:test/test.dart';

void main() {
  group('Notification', () {
    test('construit une notification depuis une ligne PostgreSQL', () {
      final createdAt = DateTime.utc(2026, 12, 12, 10, 30);
      final readAt = DateTime.utc(2026, 12, 12, 11);

      final notification = Notification.fromRow({
        'id': 1,
        'user_id': 7,
        'event_id': 'evt-1',
        'event_type': 'REQUEST_APPROVED',
        'payload': {
          'title': 'Demande approuvée',
          'message': 'Votre demande a été approuvée.',
        },
        'request_id': 42,
        'is_read': true,
        'read_at': readAt,
        'created_at': createdAt,
      });

      expect(notification.id, 1);
      expect(notification.userId, 7);
      expect(notification.eventId, 'evt-1');
      expect(notification.eventType, 'REQUEST_APPROVED');
      expect(notification.payload['title'], 'Demande approuvée');
      expect(notification.requestId, 42);
      expect(notification.isRead, isTrue);
      expect(notification.readAt, readAt);
      expect(notification.createdAt, createdAt);
    });

    test('décode un payload JSONB retourné en chaîne', () {
      final notification = Notification.fromRow({
        'id': 2,
        'user_id': 3,
        'event_id': 'evt-2',
        'event_type': 'STATUS_CHANGED',
        'payload': '{"previous_status":"SUBMITTED","new_status":"IN_REVIEW"}',
        'request_id': null,
        'is_read': false,
        'read_at': null,
        'created_at': '2026-12-12T09:00:00.000Z',
      });

      expect(notification.payload['previous_status'], 'SUBMITTED');
      expect(notification.payload['new_status'], 'IN_REVIEW');
      expect(notification.requestId, isNull);
      expect(notification.isRead, isFalse);
      expect(notification.readAt, isNull);
      expect(notification.createdAt, DateTime.utc(2026, 12, 12, 9));
    });

    test('accepte un payload absent', () {
      final notification = Notification.fromRow({
        'id': 3,
        'user_id': 3,
        'event_id': 'evt-3',
        'event_type': 'ATTACHMENT_ADDED',
        'payload': null,
        'request_id': null,
        'is_read': false,
        'read_at': null,
        'created_at': DateTime.utc(2026, 12, 12),
      });

      expect(notification.payload, isEmpty);
    });

    test('sérialise les dates en ISO8601', () {
      final notification = Notification(
        id: 4,
        userId: 9,
        eventId: 'evt-4',
        eventType: 'REQUEST_REJECTED',
        payload: const {'message': 'Refusée'},
        isRead: false,
        createdAt: DateTime.utc(2026, 12, 12, 8, 15),
      );

      final json = notification.toJson();

      expect(json['created_at'], '2026-12-12T08:15:00.000Z');
      expect(json['read_at'], isNull);
      expect(json['request_id'], isNull);
      expect(json['is_read'], isFalse);
    });

    test('refuse une ligne sans date de création', () {
      expect(
        () => Notification.fromRow({
          'id': 5,
          'user_id': 9,
          'event_id': 'evt-5',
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
}
