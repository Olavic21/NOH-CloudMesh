import 'dart:async';
import 'dart:io';

import 'package:noh_common/framing.dart';
import 'package:noh_server/src/dispatch/router.dart';
import 'package:noh_server/src/protocol/error_codes.dart';
import 'package:noh_server/src/protocol/request.dart';
import 'package:noh_server/src/protocol/request_codec.dart';
import 'package:noh_server/src/protocol/response.dart';

/// Une connexion client : découpe les lignes et traite les requêtes dans l'ordre.
class ClientConnection {
  ClientConnection(
    this._socket,
    this._router, {
    int maxFrameLength = 1048576,
  }) : _framer = LineFramer(maxLength: maxFrameLength);

  final Socket _socket;
  final Router _router;
  final LineFramer _framer;

  /// Chaîne des traitements : les réponses suivent l'ordre des requêtes.
  Future<void> _queue = Future<void>.value();
  bool _closing = false;

  /// Traite la connexion jusqu'à sa fermeture.
  Future<void> run() {
    final finished = Completer<void>();

    _socket.listen(
      _onData,
      onError: (Object error, StackTrace stack) {
        stderr.writeln('Erreur réseau : $error');
      },
      onDone: () {
        _queue.whenComplete(() {
          _socket.destroy();
          if (!finished.isCompleted) {
            finished.complete();
          }
        });
      },
    );

    return finished.future;
  }

  void _onData(List<int> bytes) {
    if (_closing) {
      return;
    }

    try {
      for (final line in _framer.add(bytes)) {
        _queue = _queue.then((_) => _handleLine(line));
      }
    } on FrameTooLargeException {
      _closing = true;
      _queue = _queue
          .then((_) => _send(encodeError(
                code: ErrorCode.frameTooLarge,
                message: 'Message trop volumineux',
              )))
          .then((_) => _socket.close());
    }
  }

  Future<void> _handleLine(List<int> line) async {
    final result = decodeRequest(line);

    if (result is DecodeFailure) {
      await _send(encodeError(
        id: result.id,
        code: result.code,
        message: result.message,
      ));
    } else if (result is DecodedRequest) {
      await _send(await _router.dispatch(result.request));
    }
  }

  Future<void> _send(String line) async {
    try {
      _socket.write('$line\n');
      await _socket.flush();
    } on SocketException {
      // Le client a déjà fermé la connexion.
    } on StateError {
      // Le socket est déjà fermé côté serveur.
    }
  }
}
