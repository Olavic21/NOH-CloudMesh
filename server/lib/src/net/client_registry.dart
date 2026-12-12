/// Registre des connexions clients pour les événements temps réel.
///
/// Chaque connexion (TCP ou WebSocket) est identifiée par un ID unique.
/// Après un LOGIN réussi, la connexion est associée à l'utilisateur et
/// peut recevoir des événements JSON `EVENT` poussés par le serveur.
library;

import 'dart:convert';

/// Connexion cliente enregistrée auprès du serveur.
class ClientConnection {
  ClientConnection({
    required this.id,
    required this.sendEvent,
  });

  /// Identifiant unique de la connexion.
  final String id;

  /// Envoie un message JSON brut (EVENT) au client.
  final void Function(String json) sendEvent;
}

/// Registre central des connexions actives.
class ClientRegistry {
  ClientRegistry._();

  static final ClientRegistry instance = ClientRegistry._();

  final Map<String, ClientConnection> _connections = {};
  final Map<int, Set<String>> _userConnections = {};
  int _counter = 0;

  /// Enregistre une nouvelle connexion et retourne son contexte.
  ClientConnection register(void Function(String json) sendEvent) {
    final id = 'conn-${DateTime.now().microsecondsSinceEpoch}-${_counter++}';
    final connection = ClientConnection(id: id, sendEvent: sendEvent);
    _connections[id] = connection;
    return connection;
  }

  /// Assimile une connexion à un utilisateur (après LOGIN).
  void bindUser(String connectionId, int userId) {
    final connection = _connections[connectionId];
    if (connection == null) return;

    // Retirer d'une éventuelle association précédente
    for (final ids in _userConnections.values) {
      ids.remove(connectionId);
    }
    _userConnections.putIfAbsent(userId, () => {}).add(connectionId);
    print('Client $connectionId bound to user $userId');
  }

  /// Dissocie une connexion de son utilisateur (LOGOUT).
  void unbindUser(String connectionId) {
    for (final entry in _userConnections.entries) {
      if (entry.value.remove(connectionId)) {
        if (entry.value.isEmpty) _userConnections.remove(entry.key);
        print('Client $connectionId unbound');
        return;
      }
    }
  }

  /// Supprime une connexion (déconnexion).
  void remove(String connectionId) {
    _connections.remove(connectionId);
    for (final entry in _userConnections.entries.toList()) {
      if (entry.value.remove(connectionId) && entry.value.isEmpty) {
        _userConnections.remove(entry.key);
      }
    }
  }

  /// Pousse un événement JSON à toutes les connexions d'un utilisateur.
  void publishToUser(int userId, String event, Map<String, dynamic> payload) {
    final ids = _userConnections[userId];
    if (ids == null || ids.isEmpty) return;

    final message = jsonEncode({
      'type': 'EVENT',
      'event_id': 'evt-${DateTime.now().microsecondsSinceEpoch}-$userId',
      'event': event,
      'payload': payload,
    });

    for (final id in ids.toList()) {
      final connection = _connections[id];
      if (connection == null) {
        ids.remove(id);
        continue;
      }
      try {
        connection.sendEvent(message);
      } catch (e) {
        print('Failed to push event to $id: $e');
        remove(id);
      }
    }
  }
}
