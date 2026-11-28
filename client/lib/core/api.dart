import 'dart:convert';
import 'dart:typed_data';

import 'package:client/core/models.dart';
import 'package:client/core/protocol_client.dart';

/// Actions du serveur, typées pour l'interface.
class NohApi {
  NohApi({required String host, int port = 4000})
      : _client = ProtocolClient(host: host, port: port);

  final ProtocolClient _client;

  Future<Session> login(String identifiant, String motDePasse) async {
    final data = await _client.call(
      'auth.login',
      payload: {'username': identifiant, 'password': motDePasse},
    );
    return Session(
      token: data['token'] as String,
      user: UserInfo.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<void> logout(String token) async {
    await _client.call('auth.logout', token: token);
  }

  Future<List<RequestItem>> myRequests(String token) async {
    final data = await _client.call(
      'requests.list_mine',
      token: token,
      payload: {'limit': 100},
    );
    return [
      for (final item in data['requests'] as List)
        RequestItem.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<RequestItem> getRequest(String token, int id) async {
    final data = await _client.call(
      'requests.get',
      token: token,
      payload: {'id': id},
    );
    return RequestItem.fromJson(data['request'] as Map<String, dynamic>);
  }

  Future<int> createRequest(
    String token, {
    required String requestType,
    required String description,
  }) async {
    final data = await _client.call(
      'requests.create',
      token: token,
      payload: {'request_type': requestType, 'description': description},
    );
    return data['id'] as int;
  }

  Future<void> respond(String token, int requestId, String comment) async {
    await _client.call(
      'requests.respond',
      token: token,
      payload: {'id': requestId, 'comment': comment},
    );
  }

  Future<List<HistoryEntry>> history(String token, int requestId) async {
    final data = await _client.call(
      'requests.history',
      token: token,
      payload: {'request_id': requestId},
    );
    return [
      for (final item in data['history'] as List)
        HistoryEntry.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<List<Attachment>> attachments(String token, int requestId) async {
    final data = await _client.call(
      'requests.list_attachments',
      token: token,
      payload: {'request_id': requestId},
    );
    return [
      for (final item in data['attachments'] as List)
        Attachment.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<void> attach(
    String token, {
    required int requestId,
    required String fileName,
    required String contentType,
    required Uint8List bytes,
  }) async {
    await _client.call(
      'requests.attach',
      token: token,
      payload: {
        'request_id': requestId,
        'file_name': fileName,
        'content_type': contentType,
        'data': base64Encode(bytes),
      },
    );
  }

  void dispose() => _client.dispose();
    Future<List<RequestItem>> serviceRequests(String token) async {
    final data = await _client.call(
      'requests.list_service',
      token: token,
      payload: {'limit': 100},
    );
    return [
      for (final item in data['requests'] as List)
        RequestItem.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<void> transitionRequest(
    String token,
    int requestId,
    String toStatus, {
    String? comment,
  }) async {
    await _client.call(
      'requests.transition',
      token: token,
      payload: {
        'id': requestId,
        'to_status': toStatus,
        if (comment != null) 'comment': comment,
      },
    );
  }

  Future<Uint8List> downloadAttachment(String token, int attachmentId) async {
    final data = await _client.call(
      'requests.download_attachment',
      token: token,
      payload: {'id': attachmentId},
    );
    return base64Decode(data['data'] as String);
  }
}