/// Écran de consultation des notifications.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:noh_common/protocol.dart';

import '../../services/auth_service.dart';
import 'notification.dart';
import 'notification_service.dart';

/// Écran listant les notifications de l'utilisateur connecté.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.service});

  /// Service injectable pour les tests.
  final NotificationsService? service;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationsService _service =
      widget.service ?? NotificationsService.instance;

  List<AppNotification> _notifications = [];
  int _unreadCount = 0;
  bool _isLoading = true;
  String? _errorMessage;
  StreamSubscription<Event>? _eventSub;

  @override
  void initState() {
    super.initState();
    _load();
    // Rafraîchissement temps réel quand une notification arrive
    _eventSub = AuthService.instance.eventStream.listen((event) {
      if (event.event == 'NOTIFICATION') {
        _load(showSpinner: false);
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  /// Charge les notifications depuis le serveur.
  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final page = await _service.fetch();
      if (!mounted) return;
      setState(() {
        _notifications = page.notifications;
        _unreadCount = page.unreadCount;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e is NotificationsException
            ? e.message
            : 'Impossible de charger les notifications.';
      });
    }
  }

  /// Marque une notification comme lue.
  Future<void> _acknowledge(AppNotification notification) async {
    if (notification.isRead) return;

    try {
      final updated = await _service.acknowledge(notification.id);
      if (!mounted) return;

      setState(() {
        _notifications = _notifications
            .map((item) => item.id == updated.id ? updated : item)
            .toList();
        if (_unreadCount > 0) _unreadCount--;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification marquée comme lue')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is NotificationsException
                ? e.message
                : 'Impossible de mettre à jour la notification.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: Colors.blue[900],
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
            onPressed: _isLoading ? null : () => _load(),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _notifications.isEmpty) {
      return _buildErrorState();
    }

    if (_notifications.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(showSpinner: false),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [_buildEmptyState()],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(showSpinner: false),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: _notifications.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final notification = _notifications[index];
          return _buildNotificationCard(notification);
        },
      ),
    );
  }

  Widget _buildNotificationCard(AppNotification notification) {
    return Card(
      margin: EdgeInsets.zero,
      color: notification.isRead ? null : Colors.blue.shade50,
      child: ListTile(
        onTap: notification.isRead ? null : () => _acknowledge(notification),
        leading: CircleAvatar(
          backgroundColor: _typeColor(notification.eventType).shade100,
          child: Icon(
            _typeIcon(notification.eventType),
            color: _typeColor(notification.eventType).shade900,
          ),
        ),
        title: Text(
          _titleFor(notification),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: notification.isRead
                ? FontWeight.normal
                : FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              _bodyFor(notification),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              _formatDate(notification.createdAt),
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        trailing: notification.isRead
            ? null
            : Icon(
                Icons.mark_email_unread,
                color: Colors.blue.shade700,
                size: 20,
              ),
        isThreeLine: true,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 96),
      child: Column(
        children: [
          Icon(Icons.notifications_none, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          const Text(
            'Aucune notification',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Vous serez informé ici des changements concernant vos demandes.',
            style: TextStyle(color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _load(),
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }

  /// Titre affiché pour une notification.
  String _titleFor(AppNotification notification) {
    final title = notification.payload['title'];
    if (title is String && title.trim().isNotEmpty) {
      return title;
    }
    return _typeLabel(notification.eventType);
  }

  /// Corps affiché pour une notification.
  String _bodyFor(AppNotification notification) {
    final message = notification.payload['message'];
    if (message is String && message.trim().isNotEmpty) {
      return message;
    }

    final previous = notification.payload['previous_status'];
    final next = notification.payload['new_status'];
    if (previous is String || next is String) {
      return 'Statut : ${previous ?? '—'} → ${next ?? '—'}';
    }

    final comment = notification.payload['comment'];
    if (comment is String && comment.trim().isNotEmpty) {
      return comment;
    }

    if (notification.requestId != null) {
      return 'Demande #${notification.requestId}';
    }

    return 'Aucun détail supplémentaire.';
  }

  /// Libellé lisible du type d'événement.
  String _typeLabel(String eventType) {
    switch (eventType) {
      case 'STATUS_CHANGED':
        return 'Changement de statut';
      case 'INFORMATION_REQUESTED':
        return 'Informations complémentaires';
      case 'REQUEST_APPROVED':
        return 'Demande approuvée';
      case 'REQUEST_REJECTED':
        return 'Demande rejetée';
      case 'ATTACHMENT_ADDED':
        return 'Nouvelle pièce jointe';
      case 'REQUEST_SUBMITTED':
        return 'Nouvelle demande';
      default:
        return 'Notification';
    }
  }

  /// Icône associée au type d'événement.
  IconData _typeIcon(String eventType) {
    switch (eventType) {
      case 'STATUS_CHANGED':
        return Icons.sync_alt;
      case 'INFORMATION_REQUESTED':
        return Icons.help_outline;
      case 'REQUEST_APPROVED':
        return Icons.check_circle_outline;
      case 'REQUEST_REJECTED':
        return Icons.cancel_outlined;
      case 'ATTACHMENT_ADDED':
        return Icons.attach_file;
      case 'REQUEST_SUBMITTED':
        return Icons.note_add_outlined;
      default:
        return Icons.notifications;
    }
  }

  /// Couleur associée au type d'événement.
  MaterialColor _typeColor(String eventType) {
    switch (eventType) {
      case 'REQUEST_APPROVED':
        return Colors.green;
      case 'REQUEST_REJECTED':
        return Colors.red;
      case 'INFORMATION_REQUESTED':
        return Colors.orange;
      case 'ATTACHMENT_ADDED':
        return Colors.purple;
      case 'REQUEST_SUBMITTED':
        return Colors.teal;
      default:
        return Colors.blue;
    }
  }

  /// Formate une date en `jj/mm/aaaa hh:mm`.
  String _formatDate(DateTime date) {
    final local = date.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}
