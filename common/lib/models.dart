/// Modèles de données partagés entre client et serveur.

/// Rôles possibles pour un utilisateur.
enum UserRole {
  student('STUDENT'),
  agent('AGENT'),
  admin('ADMIN');

  final String value;
  const UserRole(this.value);

  static UserRole fromString(String value) {
    return UserRole.values.firstWhere(
      (role) => role.value == value,
      orElse: () => throw ArgumentError('Invalid role: $value'),
    );
  }
}

/// Modèle représentant un utilisateur du système.
class User {
  User({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    this.fullName,
    this.serviceId,
    this.isActive = true,
    this.createdAt,
  });

  /// Identifiant unique de l'utilisateur en base de données.
  final int id;

  /// Nom d'utilisateur pour la connexion.
  final String username;

  /// Adresse email de l'utilisateur.
  final String email;

  /// Rôle de l'utilisateur (STUDENT, AGENT, ADMIN).
  final UserRole role;

  /// Nom complet de l'utilisateur (optionnel).
  final String? fullName;

  /// Identifiant du service pour les agents (optionnel).
  final int? serviceId;

  /// Compte actif (peut se connecter) ou suspendu.
  final bool isActive;

  /// Date de création du compte (optionnel).
  final DateTime? createdAt;

  /// Crée un User depuis une Map (typiquement depuis JSON ou PostgreSQL).
  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as int,
      username: json['username'] as String,
      email: json['email'] as String,
      role: UserRole.fromString(json['role'] as String),
      fullName: json['full_name'] as String?,
      serviceId: json['service_id'] as int?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  /// Convertit le User en Map (pour JSON ou PostgreSQL).
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'email': email,
      'role': role.value,
      'full_name': fullName,
      'service_id': serviceId,
      'is_active': isActive,
      'created_at': createdAt?.toIso8601String(),
    };
  }

  /// Crée un User depuis une ligne de base de données.
  ///
  /// Gère les dates stockées en TEXT (SQLite) ou retournées en DateTime (PostgreSQL).
  factory User.fromPostgresRow(Map<String, dynamic> row) {
    return User(
      id: row['id'] as int,
      username: row['username'] as String,
      email: row['email'] as String,
      role: UserRole.fromString(row['role'] as String),
      fullName: row['full_name'] as String?,
      serviceId: row['service_id'] as int?,
      isActive: row['is_active'] as bool? ?? true,
      createdAt: _parseDate(row['created_at']),
    );
  }

  /// Copie le User avec certains champs modifiés.
  User copyWith({
    int? id,
    String? username,
    String? email,
    UserRole? role,
    String? fullName,
    int? serviceId,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return User(
      id: id ?? this.id,
      username: username ?? this.username,
      email: email ?? this.email,
      role: role ?? this.role,
      fullName: fullName ?? this.fullName,
      serviceId: serviceId ?? this.serviceId,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'User(id: $id, username: $username, email: $email, role: ${role.value})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is User && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Modèle représentant une session utilisateur.
class Session {
  Session({
    required this.id,
    required this.userId,
    required this.token,
    required this.createdAt,
    this.expiresAt,
  });

  /// Identifiant unique de la session.
  final int id;

  /// Identifiant de l'utilisateur associé.
  final int userId;

  /// Jeton de session (token).
  final String token;

  /// Date de création de la session.
  final DateTime createdAt;

  /// Date d'expiration de la session (optionnel).
  final DateTime? expiresAt;

  /// Crée une Session depuis une Map.
  factory Session.fromJson(Map<String, dynamic> json) {
    return Session(
      id: json['id'] as int,
      userId: json['user_id'] as int,
      token: json['token'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      expiresAt: json['expires_at'] != null
          ? DateTime.parse(json['expires_at'] as String)
          : null,
    );
  }

  /// Convertit la Session en Map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'token': token,
      'created_at': createdAt.toIso8601String(),
      'expires_at': expiresAt?.toIso8601String(),
    };
  }

  /// Crée une Session depuis une ligne de base de données.
  ///
  /// Gère les dates stockées en TEXT (SQLite) ou retournées en DateTime (PostgreSQL).
  factory Session.fromPostgresRow(Map<String, dynamic> row) {
    return Session(
      id: row['id'] as int,
      userId: row['user_id'] as int,
      token: row['token'] as String,
      createdAt: _parseDate(row['created_at'])!,
      expiresAt: _parseDate(row['expires_at']),
    );
  }

  /// Vérifie si la session est expirée.
  bool isExpired() {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  @override
  String toString() {
    return 'Session(id: $id, userId: $userId, token: $token, expiresAt: $expiresAt)';
  }
}

/// Types de demandes administratives.
enum RequestType {
  attestationScolarite('ATTESTATION_SCOLARITE'),
  certificatScolarite('CERTIFICAT_SCOLARITE'),
  releveNotes('RELEVE_NOTES'),
  reclamationAdministrative('RECLAMATION_ADMINISTRATIVE');

  final String value;
  const RequestType(this.value);

  static RequestType fromString(String value) {
    return RequestType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => throw ArgumentError('Invalid request type: $value'),
    );
  }
}

/// Statuts d'une demande administrative.
enum RequestStatus {
  submitted('SUBMITTED'),
  inReview('IN_REVIEW'),
  needsInfo('NEEDS_INFO'),
  approved('APPROVED'),
  rejected('REJECTED');

  final String value;
  const RequestStatus(this.value);

  static RequestStatus fromString(String value) {
    return RequestStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => throw ArgumentError('Invalid request status: $value'),
    );
  }
}

/// Modèle représentant une demande administrative.
class AdminRequest {
  AdminRequest({
    required this.id,
    required this.userId,
    required this.requestType,
    required this.description,
    required this.status,
    required this.serviceId,
    this.createdAt,
    this.updatedAt,
    this.username,
    this.serviceName,
  });

  final int id;
  final int userId;
  final RequestType requestType;
  final String description;
  final RequestStatus status;
  final int serviceId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Rempli uniquement pour les vues agent (jointure users).
  final String? username;

  /// Rempli uniquement pour les vues agent (jointure services).
  final String? serviceName;

  factory AdminRequest.fromJson(Map<String, dynamic> json) {
    return AdminRequest(
      id: json['id'] as int,
      userId: json['user_id'] as int,
      requestType: RequestType.fromString(json['request_type'] as String),
      description: json['description'] as String,
      status: RequestStatus.fromString(json['status'] as String),
      serviceId: json['service_id'] as int,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'] as String)
          : null,
      username: json['username'] as String?,
      serviceName: json['service_name'] as String?,
    );
  }

  factory AdminRequest.fromPostgresRow(Map<String, dynamic> row) {
    return AdminRequest(
      id: row['id'] as int,
      userId: row['user_id'] as int,
      requestType: RequestType.fromString(row['request_type'] as String),
      description: row['description'] as String,
      status: RequestStatus.fromString(row['status'] as String),
      serviceId: row['service_id'] as int,
      createdAt: _parseDate(row['created_at']),
      updatedAt: _parseDate(row['updated_at']),
      username: row['username'] as String?,
      serviceName: row['service_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'request_type': requestType.value,
      'description': description,
      'status': status.value,
      'service_id': serviceId,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'username': username,
      'service_name': serviceName,
    };
  }
}

/// Entrée de l'historique des transitions de statut.
class RequestHistoryEntry {
  RequestHistoryEntry({
    required this.id,
    required this.requestId,
    this.previousStatus,
    required this.newStatus,
    required this.actorId,
    this.comment,
    this.createdAt,
    this.actorName,
  });

  final int id;
  final int requestId;
  final RequestStatus? previousStatus;
  final RequestStatus newStatus;
  final int actorId;
  final String? comment;
  final DateTime? createdAt;
  final String? actorName;

  factory RequestHistoryEntry.fromPostgresRow(Map<String, dynamic> row) {
    return RequestHistoryEntry(
      id: row['id'] as int,
      requestId: row['request_id'] as int,
      previousStatus: row['previous_status'] != null
          ? RequestStatus.fromString(row['previous_status'] as String)
          : null,
      newStatus: RequestStatus.fromString(row['new_status'] as String),
      actorId: row['actor_id'] as int,
      comment: row['comment'] as String?,
      createdAt: _parseDate(row['created_at']),
      actorName: row['actor_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'request_id': requestId,
      'previous_status': previousStatus?.value,
      'new_status': newStatus.value,
      'actor_id': actorId,
      'comment': comment,
      'created_at': createdAt?.toIso8601String(),
      'actor_name': actorName,
    };
  }
}

/// Pièce jointe à une demande.
class AttachmentInfo {
  AttachmentInfo({
    required this.id,
    required this.requestId,
    required this.originalName,
    required this.mimeType,
    required this.fileSize,
    this.uploadedAt,
  });

  final int id;
  final int requestId;
  final String originalName;
  final String mimeType;
  final int fileSize;
  final DateTime? uploadedAt;

  factory AttachmentInfo.fromJson(Map<String, dynamic> json) {
    return AttachmentInfo(
      id: json['id'] as int,
      requestId: json['request_id'] as int,
      originalName: json['original_name'] as String,
      mimeType: json['mime_type'] as String,
      fileSize: json['file_size'] as int,
      uploadedAt: json['uploaded_at'] != null
          ? DateTime.parse(json['uploaded_at'] as String)
          : null,
    );
  }

  factory AttachmentInfo.fromPostgresRow(Map<String, dynamic> row) {
    return AttachmentInfo(
      id: row['id'] as int,
      requestId: row['request_id'] as int,
      originalName: row['original_name'] as String,
      mimeType: row['mime_type'] as String,
      fileSize: row['file_size'] as int,
      uploadedAt: _parseDate(row['uploaded_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'request_id': requestId,
      'original_name': originalName,
      'mime_type': mimeType,
      'file_size': fileSize,
      'uploaded_at': uploadedAt?.toIso8601String(),
    };
  }
}

/// Parse une date depuis une valeur de base de données.
///
/// Gère les cas où la valeur est :
/// - une String ISO8601 (SQLite TEXT)
/// - un DateTime (PostgreSQL timestamp)
/// - null
DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.parse(value);
  throw ArgumentError('Cannot parse date from: $value (${value.runtimeType})');
}
