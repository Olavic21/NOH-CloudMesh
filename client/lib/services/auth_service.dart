/// Service d'authentification côté client.
library;

import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import 'server_client.dart';

/// Service d'authentification côté client.
class AuthService {
  AuthService._();

  static final AuthService _instance = AuthService._();
  static AuthService get instance => _instance;

  // Détermine l'hôte du serveur selon la plateforme :
  // - Web : même hôte que la page (fonctionne en localhost et sur le LAN)
  // - Émulateur Android : 10.0.2.2 pointe vers le localhost du PC hôte
  // - Autres : localhost
  static String get _host {
    if (kIsWeb) {
      final host = Uri.base.host;
      return host.isEmpty ? 'localhost' : host;
    }
    return defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : 'localhost';
  }

  // Port WebSocket du serveur (transport commun à toutes les plateformes)
  static const int _serverPort = 4001;

  final ServerClient _client = ServerClient(host: _host, port: _serverPort);

  /// État de connexion.
  bool get isConnected => _client.isConnected;

  /// Utilisateur actuellement connecté.
  User? _currentUser;
  User? get currentUser => _currentUser;

  /// Jeton de session actuel.
  String? _token;
  String? get token => _token;

  /// Stream des événements du serveur.
  Stream<Event> get eventStream => _client.eventStream;

  /// Connecte au serveur.
  Future<void> connect() async {
    await _client.connect();
  }

  /// Envoie une requête sur la connexion TCP active.
  ///
  /// Point d'intégration pour les modules qui disposent de leur propre service
  /// (ex. notifications) sans dupliquer la gestion de la connexion.
  Future<Response> sendRequest(Request request) {
    return _client.sendRequest(request);
  }

  /// Déconnecte du serveur.
  void disconnect() {
    _client.disconnect();
    _currentUser = null;
    _token = null;
  }

  /// Authentifie un utilisateur avec username et mot de passe.
  ///
  /// Retourne true si l'authentification réussit, false sinon.
  Future<bool> login(String username, String password) async {
    // Générer un ID de requête unique
    final requestId = 'req-${_generateRequestId()}';

    // Créer la requête LOGIN
    final request = Request(
      requestId: requestId,
      action: RequestAction.login,
      token: null, // Pas de token pour LOGIN
      payload: {
        'username': username,
        'password': password,
      },
    );

    // Envoyer la requête et attendre la réponse
    final response = await _client.sendRequest(request);

    // Vérifier le statut de la réponse
    if (response.status != ResponseStatus.success) {
      developer.log('Login failed: ${response.error}');
      return false;
    }

    // Extraire les données de la réponse
    final data = response.data;
    if (data == null) {
      developer.log('Login failed: no data in response');
      return false;
    }

    // Stocker le token et l'utilisateur
    _token = data['token'] as String?;
    final userData = data['user'] as Map<String, dynamic>?;
    if (userData != null) {
      _currentUser = User.fromJson(userData);
    }

    developer.log('Login successful: ${_currentUser?.username}');
    return true;
  }

  /// Déconnecte l'utilisateur.
  Future<void> logout() async {
    if (_token == null) return;

    final requestId = 'req-${_generateRequestId()}';
    final request = Request(
      requestId: requestId,
      action: RequestAction.logout,
      token: _token,
    );

    try {
      await _client.sendRequest(request);
    } catch (e) {
      developer.log('Logout error: $e');
    }

    disconnect();
  }

  /// Récupère le profil de l'utilisateur connecté.
  Future<User?> getProfile() async {
    if (_token == null) return null;

    final requestId = 'req-${_generateRequestId()}';
    final request = Request(
      requestId: requestId,
      action: RequestAction.getProfile,
      token: _token,
    );

    final response = await _client.sendRequest(request);

    if (response.status != ResponseStatus.success) {
      developer.log('GetProfile failed: ${response.error}');
      return null;
    }

    final data = response.data;
    if (data == null) return null;

    final userData = data['user'] as Map<String, dynamic>?;
    if (userData == null) return null;

    _currentUser = User.fromJson(userData);
    return _currentUser;
  }

  /// Met à jour le profil de l'utilisateur connecté.
  Future<bool> updateProfile({
    String? fullName,
    String? email,
  }) async {
    if (_token == null) return false;

    final requestId = 'req-${_generateRequestId()}';
    final request = Request(
      requestId: requestId,
      action: RequestAction.updateProfile,
      token: _token,
      payload: {
        'full_name': ?fullName,
        'email': ?email,
      },
    );

    final response = await _client.sendRequest(request);

    if (response.status != ResponseStatus.success) {
      developer.log('UpdateProfile failed: ${response.error}');
      return false;
    }

    final data = response.data;
    if (data == null) return false;

    final userData = data['user'] as Map<String, dynamic>?;
    if (userData != null) {
      _currentUser = User.fromJson(userData);
    }

    return true;
  }

  // ==================== Méthodes Admin ====================

  /// Liste tous les utilisateurs (admin uniquement).
  Future<List<User>> listUsers() async {
    if (_token == null) return [];

    final requestId = 'req-${_generateRequestId()}';
    final request = Request(
      requestId: requestId,
      action: RequestAction.listUsers,
      token: _token,
    );

    final response = await _client.sendRequest(request);

    if (response.status != ResponseStatus.success) {
      developer.log('ListUsers failed: ${response.error}');
      return [];
    }

    final data = response.data;
    if (data == null) return [];

    final usersData = data['users'] as List<dynamic>?;
    if (usersData == null) return [];

    return usersData
        .map((u) => User.fromJson(u as Map<String, dynamic>))
        .toList();
  }

  /// Crée un nouvel utilisateur (admin uniquement).
  Future<bool> createUser({
    required String username,
    required String email,
    required String password,
    required UserRole role,
    String? fullName,
    int? serviceId,
    bool? isActive,
  }) async {
    if (_token == null) return false;

    final requestId = 'req-${_generateRequestId()}';
    final request = Request(
      requestId: requestId,
      action: RequestAction.createUser,
      token: _token,
      payload: {
        'username': username,
        'email': email,
        'password': password,
        'role': role.value,
        'full_name': ?fullName,
        'service_id': ?serviceId,
        'is_active': ?isActive,
      },
    );

    final response = await _client.sendRequest(request);

    if (response.status != ResponseStatus.success) {
      developer.log('CreateUser failed: ${response.error}');
      return false;
    }

    return true;
  }

  /// Met à jour un utilisateur (admin uniquement).
  Future<bool> updateUser({
    required int userId,
    String? username,
    String? email,
    String? password,
    UserRole? role,
    String? fullName,
    int? serviceId,
    bool? isActive,
  }) async {
    if (_token == null) return false;

    final requestId = 'req-${_generateRequestId()}';
    final request = Request(
      requestId: requestId,
      action: RequestAction.updateUser,
      token: _token,
      payload: {
        'user_id': userId,
        'username': ?username,
        'email': ?email,
        'password': ?password,
        if (role != null) 'role': role.value,
        'full_name': ?fullName,
        'service_id': ?serviceId,
        'is_active': ?isActive,
      },
    );

    final response = await _client.sendRequest(request);

    if (response.status != ResponseStatus.success) {
      developer.log('UpdateUser failed: ${response.error}');
      return false;
    }

    return true;
  }

  /// Supprime un utilisateur (admin uniquement).
  Future<bool> deleteUser(int userId) async {
    if (_token == null) return false;

    final requestId = 'req-${_generateRequestId()}';
    final request = Request(
      requestId: requestId,
      action: RequestAction.deleteUser,
      token: _token,
      payload: {'user_id': userId},
    );

    final response = await _client.sendRequest(request);

    if (response.status != ResponseStatus.success) {
      developer.log('DeleteUser failed: ${response.error}');
      return false;
    }

    return true;
  }

  /// Active ou désactive un service (admin uniquement).
  Future<bool> updateService({
    required int serviceId,
    required bool isActive,
  }) async {
    if (_token == null) return false;

    final requestId = 'req-${_generateRequestId()}';
    final request = Request(
      requestId: requestId,
      action: RequestAction.updateService,
      token: _token,
      payload: {'service_id': serviceId, 'is_active': isActive},
    );

    final response = await _client.sendRequest(request);
    return response.status == ResponseStatus.success;
  }

  // ==================== Module Gestion des Demandes ====================

  /// Envoie une action et retourne la réponse brute du serveur.
  Future<Response> _call(RequestAction action, {Map<String, dynamic>? payload}) async {
    if (_token == null) {
      throw StateError('Not authenticated');
    }
    final request = Request(
      requestId: 'req-${_generateRequestId()}',
      action: action,
      token: _token,
      payload: payload,
    );
    return await _client.sendRequest(request);
  }

  /// Liste les services disponibles.
  Future<List<Map<String, dynamic>>> getServices() async {
    final response = await _call(RequestAction.getServices);
    if (response.status != ResponseStatus.success) return [];
    final data = response.data?['services'] as List<dynamic>?;
    return data?.cast<Map<String, dynamic>>() ?? [];
  }

  /// Soumet une nouvelle demande administrative.
  Future<AdminRequest?> submitRequest({
    required RequestType requestType,
    required String description,
    required int serviceId,
  }) async {
    final response = await _call(
      RequestAction.submitRequest,
      payload: {
        'request_type': requestType.value,
        'description': description,
        'service_id': serviceId,
      },
    );
    if (response.status != ResponseStatus.success) {
      developer.log('SubmitRequest failed: ${response.error}');
      return null;
    }
    final data = response.data?['request'] as Map<String, dynamic>?;
    return data != null ? AdminRequest.fromJson(data) : null;
  }

  /// Récupère les demandes de l'utilisateur connecté.
  Future<List<AdminRequest>> getMyRequests() async {
    final response = await _call(RequestAction.getMyRequests);
    if (response.status != ResponseStatus.success) return [];
    final data = response.data?['requests'] as List<dynamic>?;
    return data
            ?.map((r) => AdminRequest.fromJson(r as Map<String, dynamic>))
            .toList() ??
        [];
  }

  /// Récupère les demandes du service (agent) ou toutes (admin).
  Future<List<AdminRequest>> getServiceRequests() async {
    final response = await _call(RequestAction.getServiceRequests);
    if (response.status != ResponseStatus.success) return [];
    final data = response.data?['requests'] as List<dynamic>?;
    return data
            ?.map((r) => AdminRequest.fromJson(r as Map<String, dynamic>))
            .toList() ??
        [];
  }

  /// Récupère le détail d'une demande (historique + pièces jointes).
  Future<Map<String, dynamic>?> getRequestDetails(int requestId) async {
    final response = await _call(
      RequestAction.getRequestDetails,
      payload: {'request_id': requestId},
    );
    if (response.status != ResponseStatus.success) return null;
    return response.data;
  }

  /// Change le statut d'une demande (agent/admin).
  Future<bool> updateRequestStatus({
    required int requestId,
    required RequestStatus newStatus,
    String? comment,
  }) async {
    final response = await _call(
      RequestAction.updateRequestStatus,
      payload: {
        'request_id': requestId,
        'new_status': newStatus.value,
        'comment': ?comment,
      },
    );
    if (response.status != ResponseStatus.success) {
      developer.log('UpdateRequestStatus failed: ${response.error}');
      return false;
    }
    return true;
  }

  /// Upload une pièce jointe sur une demande.
  Future<AttachmentInfo?> uploadAttachment({
    required int requestId,
    required String fileName,
    required String mimeType,
    required List<int> bytes,
  }) async {
    final response = await _call(
      RequestAction.uploadAttachment,
      payload: {
        'request_id': requestId,
        'file_name': fileName,
        'mime_type': mimeType,
        'content_base64': base64Encode(bytes),
      },
    );
    if (response.status != ResponseStatus.success) {
      developer.log('UploadAttachment failed: ${response.error}');
      return null;
    }
    final data = response.data?['attachment'] as Map<String, dynamic>?;
    return data != null ? AttachmentInfo.fromJson(data) : null;
  }

  /// Télécharge une pièce jointe (retourne les métadonnées + contenu base64).
  Future<Map<String, dynamic>?> downloadAttachment(int attachmentId) async {
    final response = await _call(
      RequestAction.downloadAttachment,
      payload: {'attachment_id': attachmentId},
    );
    if (response.status != ResponseStatus.success) return null;
    return response.data;
  }

  /// Génère un ID de requête aléatoire.
  String _generateRequestId() {
    final random = Random();
    return (random.nextInt(1000000)).toString();
  }

  /// Libère les ressources.
  void dispose() {
    _client.dispose();
  }
}
