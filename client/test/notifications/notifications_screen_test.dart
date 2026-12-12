import 'package:client/features/notifications/notification.dart';
import 'package:client/features/notifications/notification_service.dart';
import 'package:client/features/notifications/notifications_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('affiche les notifications et les acquitte au clic', (
    tester,
  ) async {
    final service = _FakeNotificationsService([_notification(id: 1)]);

    await tester.pumpWidget(
      MaterialApp(home: NotificationsScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Demande approuvée'), findsOneWidget);
    expect(find.text('Votre demande a été approuvée.'), findsOneWidget);
    expect(find.byIcon(Icons.mark_email_unread), findsOneWidget);

    await tester.tap(find.text('Demande approuvée'));
    await tester.pumpAndSettle();

    expect(service.acknowledgedIds, [1]);
    expect(find.byIcon(Icons.mark_email_unread), findsNothing);
  });

  testWidgets('affiche l\'état vide', (tester) async {
    final service = _FakeNotificationsService([]);

    await tester.pumpWidget(
      MaterialApp(home: NotificationsScreen(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aucune notification'), findsOneWidget);
  });
}

AppNotification _notification({required int id, bool isRead = false}) {
  return AppNotification(
    id: id,
    userId: 7,
    eventId: 'evt-$id',
    eventType: 'REQUEST_APPROVED',
    payload: const {
      'title': 'Demande approuvée',
      'message': 'Votre demande a été approuvée.',
    },
    requestId: 42,
    isRead: isRead,
    readAt: isRead ? DateTime.utc(2026, 12, 12, 11) : null,
    createdAt: DateTime.utc(2026, 12, 12, 10),
  );
}

class _FakeNotificationsService implements NotificationsService {
  _FakeNotificationsService(this._notifications);

  List<AppNotification> _notifications;
  final List<int> acknowledgedIds = [];
  int _unreadCount = 1;

  @override
  Future<NotificationsPage> fetch({
    bool unreadOnly = false,
    int limit = 50,
    int offset = 0,
  }) async {
    return NotificationsPage(
      notifications: _notifications,
      unreadCount: _unreadCount,
    );
  }

  @override
  Future<AppNotification> acknowledge(int notificationId) async {
    acknowledgedIds.add(notificationId);
    final index = _notifications.indexWhere(
      (notification) => notification.id == notificationId,
    );
    final updated = _notifications[index].copyWith(
      isRead: true,
      readAt: DateTime.utc(2026, 12, 12, 11),
    );
    _notifications = [..._notifications]..[index] = updated;
    _unreadCount = 0;
    return updated;
  }
}
