/// Modèles de l'application, construits à partir des réponses du serveur (protocole v1).
/// Modèles de l'application, construits à partir des réponses du serveur (protocole v1).
library;
class Session {
  const Session({required this.token, required this.user});

  final String token;
  final UserInfo user;
}

class UserInfo {
  const UserInfo({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    this.fullName,
    this.service,
  });

  factory UserInfo.fromJson(Map<String, dynamic> json) => UserInfo(
        id: json['id'] as int,
        username: json['username'] as String,
        email: (json['email'] as String?) ?? '',
        role: json['role'] as String,
        fullName: json['full_name'] as String?,
        service: json['service'] as String?,
      );

  final int id;
  final String username;
  final String email;
  final String role;
  final String? fullName;
  final String? service;

  bool get isStudent => role == 'STUDENT';
  bool get isAgent => role == 'AGENT';
  String get displayName => fullName ?? username;

  String get initials => displayName
      .replaceAll('.', '')
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part[0].toUpperCase())
      .join();
}

String roleLabel(String role) => switch (role) {
      'STUDENT' => 'Étudiant',
      'AGENT' => 'Agent',
      'ADMIN' => 'Administrateur',
      _ => role,
    };

/// Libellés et codes de service, alignés sur la maquette.
String serviceLabel(String code) => switch (code) {
      'SCOLARITE' => 'Scolarité',
      'RECLAMATIONS' => 'Examens',
      _ => code,
    };

class RequestType {
  const RequestType(this.code, this.label);

  final String code;
  final String label;
}

/// Types proposés à la création. Le serveur n'a pas encore d'action `requests.types` :
/// cette liste reprend le seed, à remplacer par l'action quand elle existera.
const requestTypes = <RequestType>[
  RequestType('RELEVE_NOTES', 'Relevé de notes'),
  RequestType('ATTESTATION_SCOLARITE', 'Attestation de scolarité'),
  RequestType('CERTIFICAT_SCOLARITE', 'Certificat de réussite'),
  RequestType('RECLAMATION_ADMINISTRATIVE', 'Réclamation de note'),
  RequestType('CHANGEMENT_FILIERE', 'Changement de filière'),
];

String requestTypeLabel(String code) {
  for (final type in requestTypes) {
    if (type.code == code) {
      return type.label;
    }
  }
  return code;
}

/// Regroupement des cinq statuts serveur en quatre états affichés.
enum StatusGroup { pending, info, approved, rejected }

StatusGroup statusGroupOf(String status) => switch (status) {
      'NEEDS_INFO' => StatusGroup.info,
      'APPROVED' => StatusGroup.approved,
      'REJECTED' => StatusGroup.rejected,
      _ => StatusGroup.pending,
    };

String groupLabel(StatusGroup group) => switch (group) {
      StatusGroup.pending => 'En attente',
      StatusGroup.info => 'Pièces demandées',
      StatusGroup.approved => 'Validées',
      StatusGroup.rejected => 'Rejetées',
    };

class RequestItem {
  const RequestItem({
    required this.id,
    required this.reference,
    required this.requestType,
    required this.description,
    required this.status,
    required this.service,
    required this.createdAt,
    this.updatedAt,
    this.student,
  });

  factory RequestItem.fromJson(Map<String, dynamic> json) => RequestItem(
        id: json['id'] as int,
        reference: json['reference'] as String,
        requestType: json['request_type'] as String,
        description: json['description'] as String,
        status: json['status'] as String,
        service: (json['service'] as String?) ?? '',
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: json['updated_at'] == null
            ? null
            : DateTime.parse(json['updated_at'] as String),
                  student: json['student'] as String?,
      );

  final int id;
  final String reference;
  final String requestType;
  final String description;
  final String status;
  final String service;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? student;
}

class HistoryEntry {
  const HistoryEntry({
    required this.fromStatus,
    required this.toStatus,
    required this.comment,
    required this.actor,
    required this.createdAt,
  });

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
        fromStatus: json['from_status'] as String?,
        toStatus: json['to_status'] as String,
        comment: json['comment'] as String?,
        actor: json['actor'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );

  final String? fromStatus;
  final String toStatus;
  final String? comment;
  final String? actor;
  final DateTime createdAt;
}

/// Titre d'un événement de la chronologie, à partir du changement de statut.
String historyTitle(HistoryEntry entry) => switch (entry.toStatus) {
      'SUBMITTED' => 'Demande soumise',
      'IN_REVIEW' => entry.fromStatus == 'NEEDS_INFO'
          ? 'Réponse envoyée'
          : 'Prise en charge',
      'NEEDS_INFO' => 'Pièces demandées',
      'APPROVED' => 'Demande validée',
      'REJECTED' => 'Demande rejetée',
      _ => entry.toStatus,
    };

class Attachment {
  const Attachment({
    required this.id,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
    required this.createdAt,
  });

  factory Attachment.fromJson(Map<String, dynamic> json) => Attachment(
        id: json['id'] as int,
        fileName: json['file_name'] as String,
        contentType: json['content_type'] as String,
        sizeBytes: json['size_bytes'] as int,
        createdAt: DateTime.parse(json['created_at'] as String),
      );

  final int id;
  final String fileName;
  final String contentType;
  final int sizeBytes;
  final DateTime createdAt;
}