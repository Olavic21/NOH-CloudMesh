import 'dart:convert';
import 'dart:io';

// Mini-framer pour décoder les réponses
List<int> _buffer = [];

List<Map<String, dynamic>> _extractMessages(List<int> data) {
  _buffer.addAll(data);
  final messages = <Map<String, dynamic>>[];

  while (_buffer.length >= 4) {
    final length = (_buffer[0] << 24) |
        (_buffer[1] << 16) |
        (_buffer[2] << 8) |
        _buffer[3];

    if (_buffer.length < 4 + length) break;

    final body = _buffer.sublist(4, 4 + length);
    _buffer.removeRange(0, 4 + length);

    final json = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
    messages.add(json);
  }

  return messages;
}

void main() async {
  try {
    final socket = await Socket.connect('localhost', 4000);
    print('Connected to server');

    // Envoyer une requête LOGIN
    final request = {
      'type': 'REQUEST',
      'request_id': 'test-1',
      'action': 'LOGIN',
      'token': null,
      'payload': {
        'username': 'admin',
        'password': 'admin123',
      },
    };

    final json = jsonEncode(request);
    final body = utf8.encode(json);

    // Length-Prefix Framing : 4 octets Big Endian + body
    final frame = <int>[
      (body.length >> 24) & 0xFF,
      (body.length >> 16) & 0xFF,
      (body.length >> 8) & 0xFF,
      body.length & 0xFF,
      ...body,
    ];

    socket.add(frame);
    print('Sent: $json');

    // Écouter les réponses
    socket.listen(
      (data) {
        final messages = _extractMessages(data);
        for (final msg in messages) {
          print('Received: ${jsonEncode(msg)}');
        }
      },
      onDone: () {
        print('Connection closed');
        socket.close();
      },
    );

    // Attendre 5 secondes
    await Future.delayed(Duration(seconds: 5));
    socket.close();
  } catch (e) {
    print('Error: $e');
  }
}
