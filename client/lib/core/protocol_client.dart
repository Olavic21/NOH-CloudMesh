import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:noh_common/framing.dart';

/// Erreur du serveur ou du réseau, avec son code du protocole.
class ApiException implements Exception {
  const ApiException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Client TCP du protocole v1 : une connexion, requêtes numérotées,
/// réponses appariées par id.
class ProtocolClient {
  ProtocolClient({required this.host, required this.port});

  final String host;
  final int port;

  Socket? _socket;
  int _nextId = 1;
  final Map<int, Completer<Map<String, dynamic>>> _pending = {};

  Future<Map<String, dynamic>> call(
    String type, {
    String? token,
    Map<String, Object?> payload = const {},
  }) async {
    final socket = await _connect();

    final id = _nextId++;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;

    final request = <String, Object?>{
      'id': id,
      'type': type,
      'payload': payload,
      if (token != null) 'token': token,
    };
    socket.write('${jsonEncode(request)}\n');

    final response = await completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        _pending.remove(id);
        throw const ApiException('TIMEOUT', 'Le serveur ne répond pas.');
      },
    );

    if (response['ok'] == true) {
      return (response['payload'] as Map<String, dynamic>?) ??
          <String, dynamic>{};
    }
    final error = response['error'] as Map<String, dynamic>;
    throw ApiException(error['code'] as String, error['message'] as String);
  }

  Future<Socket> _connect() async {
    final existing = _socket;
    if (existing != null) {
      return existing;
    }

    final Socket socket;
    try {
      socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 5),
      );
    } on SocketException {
      throw const ApiException(
        'NETWORK',
        'Serveur injoignable. Vérifiez la connexion.',
      );
    }

    final framer = LineFramer();
    _socket = socket;
    socket.listen(
      (bytes) => _onData(framer, bytes),
      onError: (Object _) => _close('Connexion interrompue.'),
      onDone: () => _close('Connexion fermée par le serveur.'),
    );
    return socket;
  }

  void _onData(LineFramer framer, List<int> bytes) {
    try {
      for (final line in framer.add(bytes)) {
        final json = jsonDecode(utf8.decode(line)) as Map<String, dynamic>;
        final id = json['id'];
        if (id is int) {
          _pending.remove(id)?.complete(json);
        }
      }
    } on FrameTooLargeException {
      _close('Réponse trop volumineuse.');
    } on FormatException {
      _close('Réponse invalide du serveur.');
    }
  }

  void _close(String raison) {
    final socket = _socket;
    _socket = null;
    socket?.destroy();

    final erreur = ApiException('NETWORK', raison);
    for (final completer in _pending.values) {
      if (!completer.isCompleted) {
        completer.completeError(erreur);
      }
    }
    _pending.clear();
  }

  void dispose() => _close('Client fermé.');
}