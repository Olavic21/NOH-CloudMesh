/// Service d'authentification côté client.
library;

import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math';

import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import 'tcp_client.dart';

/// Service d'authentification côté client.
class AuthService {
  AuthService._();

  static final AuthService _instance = AuthService._();
  static AuthService get instance => _instance;

  // Sur émulateur Android, 10.0.2.2 pointe vers le localhost du PC hôte.
  // Sur desktop/autres, on utilise localhost directement.
  static String get _host =>
      Platform.isAndroid ? '10.0.2.2' : 'localhost';

  final TcpClient _tcpClient = TcpClient(host: _host, port: 4000);

  /// État de connexion.
  bool get isConnected => _tcpClient.isConnected;

  /// Utilisateur actuellement connecté.
  User? _currentUser;
  User? get currentUser => _currentUser;

  /// Jeton de session actuel.
  String? _token;
  String? get token => _token;

  /// Stream des événements du serveur.
  Stream<Event> get eventStream => _tcpClient.eventStream;

  /// Connecte au serveur.
  Future<void> connect() async {
    await _tcpClient.connect();
  }

  /// Envoie une requête sur la connexion TCP active.
  ///
  /// Point d'intégration pour les modules qui disposent de leur propre service
  /// (ex. notifications) sans dupliquer la gestion de la connexion.
  Future<Response> sendRequest(Request request) {
    return _tcpClient.sendRequest(request);
  }

  /// Déconnecte du serveur.
  void disconnect() {
    _tcpClient.disconnect();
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
    final response = await _tcpClient.sendRequest(request);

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
      await _tcpClient.sendRequest(request);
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

    final response = await _tcpClient.sendRequest(request);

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

    final response = await _tcpClient.sendRequest(request);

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

    final response = await _tcpClient.sendRequest(request);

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
      },
    );

    final response = await _tcpClient.sendRequest(request);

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
      },
    );

    final response = await _tcpClient.sendRequest(request);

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

    final response = await _tcpClient.sendRequest(request);

    if (response.status != ResponseStatus.success) {
      developer.log('DeleteUser failed: ${response.error}');
      return false;
    }

    return true;
  }

  /// Génère un ID de requête aléatoire.
  String _generateRequestId() {
    final random = Random();
    return (random.nextInt(1000000)).toString();
  }

  /// Libère les ressources.
  void dispose() {
    _tcpClient.dispose();
  }
}
