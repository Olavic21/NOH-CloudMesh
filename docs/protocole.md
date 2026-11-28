# Protocole JSON v1 — N.O.H. CloudMesh

**Statut :** proposition, en attente de relecture par les trois membres (règle R5) avant fusion.
**Domaine :** `common/`
**Source :** `docs/atelier-protocole.md`
**Auteur :** Olama

---

## 1. Principe

Le client Flutter et le serveur Dart échangent des messages **JSON** sur une connexion **TCP**. TCP transporte un flux d'octets : le protocole définit donc où commence et où finit chaque message.

---

## 2. Délimitation des messages

- Un message est un objet JSON **compact sur une seule ligne**, terminé par `LF` (`0x0A`).
- L'émetteur n'écrit jamais de saut de ligne brut dans un message. Les sauts de ligne des textes sont échappés (`\n`). `jsonEncode` respecte cette règle.
- Le récepteur accumule les octets jusqu'au `LF`. Un message peut arriver en plusieurs morceaux, ou plusieurs messages dans un même morceau.
- Un `\r` juste avant le `LF` est retiré (compatibilité Windows).
- Encodage : **UTF-8** uniquement.
- **Taille maximale d'une trame : 1 Mo** (1 048 576 octets), `LF` non compris. Au-delà : erreur `FRAME_TOO_LARGE`, puis fermeture de la connexion.

---

## 3. Structure d'un message

La racine de chaque message est un **objet** JSON.

### 3.1 Requête (client → serveur)

```json
{"id": 42, "type": "auth.login", "token": "...", "payload": {"username": "...", "password": "..."}}
```

| Champ | Type | Obligatoire | Rôle |
|---|---|---|---|
| `id` | entier | oui | Relie la réponse à la requête. Unique **par connexion**. |
| `type` | chaîne | oui | Action demandée, convention `domaine.action` |
| `token` | chaîne | oui sauf `auth.login` | Jeton de session, au niveau de l'enveloppe |
| `payload` | objet | non | Données propres à l'action |

### 3.2 Réponse (serveur → client)

Succès :

```json
{"id": 42, "ok": true, "payload": {"token": "..."}}
```

Échec :

```json
{"id": 42, "ok": false, "error": {"code": "AUTH_INVALID", "message": "Identifiants incorrects"}}
```

**Règle de sécurité :** `error.message` est destiné à l'utilisateur. Il ne contient jamais de détail interne : requête SQL, nom de table, trace d'exception.

### 3.3 Corrélation

Plusieurs requêtes peuvent être envoyées sans attendre les réponses. Le client relie chaque réponse à sa requête grâce à `id`.

---

## 4. Délais

- **Délai côté client :** 15 secondes sans réponse. Au-delà, la requête est considérée comme échouée.

---

## 5. Comportements du serveur

| Cas | Comportement |
|---|---|
| JSON invalide | Réponse `BAD_REQUEST`, connexion conservée |
| Requête sans `id` | Code à trancher (voir section 9, point ouvert), connexion conservée |
| Type inconnu | Réponse `UNKNOWN_TYPE`, connexion conservée |
| Action protégée sans `token` | Réponse `AUTH_REQUIRED`, connexion conservée |
| Trame au-delà de 1 Mo | Réponse `FRAME_TOO_LARGE`, puis fermeture |
| Plusieurs clients simultanés | Chaque connexion est traitée indépendamment |

---

## 6. Notifications serveur

**Non implémentées en v1.** Le format est réservé : un message envoyé par le serveur sans requête préalable, avec `"id": null` et un type préfixé `event.` :

```json
{"id": null, "type": "event.update", "payload": {}}
```

Côté client, tout message dont `id` est `null` est traité comme un événement, et non comme une réponse. Dans l'application, les notifications sont dérivées de l'historique des demandes (`requests.history`), sans événement serveur.

---

## 7. Authentification

### 7.1 Jeton

- Toute action sauf `auth.login` porte un champ `token` (chaîne) au niveau de l'enveloppe.
- Le serveur génère le jeton : 32 octets aléatoires (`Random.secure()`), encodés en base64url.
- Le serveur ne stocke que le haché SHA-256 (hex) du jeton, dans `sessions.token_hash`.
- Durée de validité : 12 heures (`sessions.expires_at`), vérifiée à chaque requête.
- `auth.logout` supprime la session courante.
- Un changement de mot de passe, ou la désactivation d'un compte (`is_active = false`), supprime toutes les sessions de l'utilisateur.

### 7.2 Mots de passe

- Hachage bcrypt, coût 12, via pgcrypto :
  - écriture : `crypt($mot_de_passe, gen_salt('bf', 12))`
  - vérification : `password_hash = crypt($mot_de_passe, password_hash)`
- Aucun mot de passe en clair dans les journaux ni dans les réponses.

### 7.3 Actions

| Action | Payload entrée | Payload sortie |
|---|---|---|
| `auth.login` | `username` (chaîne, nom d'utilisateur **ou** e-mail), `password` (chaîne) | `token`, `expires_at` (ISO 8601 UTC), `user` |
| `auth.logout` | — | `{}` |
| `auth.me` | — | `user` |

Objet `user` : `id`, `username`, `email`, `role` (`STUDENT`, `AGENT` ou `ADMIN`), `full_name`, `service` (code du service, ou `null`).

`auth.login` renvoie le même message d'erreur que l'identifiant soit inconnu ou que le mot de passe soit faux.

### 7.4 Vérification côté serveur

Le routeur résout le jeton avant d'appeler le handler, qui reçoit un `AuthUser {id, role, service}`. Les actions déclarées sans authentification (`auth.login`) ne reçoivent pas de jeton vérifié.

---

## 8. Demandes administratives (`requests.*`)

Toutes les actions `requests.*` exigent un `token`. Le détail des statuts, des transitions et de la visibilité est dans `docs/requests.md`.

| Action | Rôle | Effet |
|---|---|---|
| `requests.create` | STUDENT | Crée une demande `SUBMITTED` |
| `requests.list_mine` | STUDENT | Liste ses propres demandes |
| `requests.list_service` | AGENT | Liste les demandes de son service, filtrables par statut |
| `requests.get` | STUDENT propriétaire ou AGENT du service | Lit une demande ; `NOT_FOUND` si hors de portée |
| `requests.transition` | AGENT du service | Change le statut selon la table des transitions |
| `requests.respond` | STUDENT propriétaire | Répond à `NEEDS_INFO` et repasse la demande en `IN_REVIEW` |
| `requests.history` | STUDENT propriétaire ou AGENT du service | Chronologie d'une demande |
| `requests.attach` | STUDENT propriétaire | Ajoute une pièce jointe (statut ouvert uniquement) |
| `requests.list_attachments` | STUDENT propriétaire ou AGENT du service | Liste les pièces d'une demande |
| `requests.download_attachment` | STUDENT propriétaire ou AGENT du service | Renvoie le contenu d'une pièce en base64 |

### 8.1 Champs d'une demande

Les réponses de `requests.get`, `requests.list_mine` et `requests.list_service` contiennent : `id`, `reference`, `request_type`, `description`, `status`, `service`, `student` (nom complet de l'étudiant), `created_at`, `updated_at` (ISO 8601 UTC).

### 8.2 Pièces jointes

- Types acceptés : PDF, PNG, JPEG.
- Taille maximale : **512 Ko** (524 288 octets) avant encodage. Le contenu est transporté en base64 dans le JSON, ce qui reste sous la limite de 1 Mo de la trame.
- Le champ `data` de `requests.attach` contient le fichier encodé en base64.

### 8.3 Statuts et transitions

| Statut | Signification |
|---|---|
| `SUBMITTED` | Déposée |
| `IN_REVIEW` | En cours de traitement |
| `NEEDS_INFO` | Pièces demandées à l'étudiant |
| `APPROVED` | Validée |
| `REJECTED` | Rejetée |

Un commentaire est obligatoire pour `NEEDS_INFO` et `REJECTED`. Une transition interdite renvoie `INVALID_TRANSITION`.

---

## 9. Types et codes d'erreur

### 9.1 Types

| Type | Sens | Description | Semaine |
|---|---|---|---|
| `echo` | Client → serveur | Renvoie le `payload` tel quel. Test de connexion. | S1 |
| `auth.login` | Client → serveur | Connexion, retourne un jeton | S3 |
| `auth.logout` | Client → serveur | Déconnexion | S3 |
| `auth.me` | Client → serveur | Identité de la session courante | S3 |
| `requests.*` | Client → serveur | Voir section 8 | S4 |

### 9.2 Codes d'erreur

| Code | Signification | Message utilisateur |
|---|---|---|
| `BAD_REQUEST` | Message mal formé, champ manquant ou valeur invalide | Requête invalide |
| `UNKNOWN_TYPE` | Type de message inconnu | Action non reconnue |
| `AUTH_REQUIRED` | Action réservée à un utilisateur connecté (`token` absent) | Vous devez vous connecter |
| `AUTH_INVALID` | Jeton inconnu ou expiré ; identifiants incorrects à `auth.login` | Identifiants incorrects |
| `FORBIDDEN` | Jeton valide, rôle ou service insuffisant pour l'action | Action non autorisée |
| `NOT_FOUND` | Ressource inexistante ou hors de portée de l'utilisateur | Élément introuvable |
| `CONFLICT` | Ressource déjà existante | Cet élément existe déjà |
| `INVALID_TRANSITION` | Changement de statut interdit depuis le statut courant | Cette action n'est pas possible pour cette demande |
| `FRAME_TOO_LARGE` | Trame au-delà de 1 Mo | Message trop volumineux |
| `INTERNAL` | Erreur interne du serveur | Erreur serveur, réessayez plus tard |

**Règle :** l'application affiche le message utilisateur, jamais le code brut.

---

## 10. Sécurité

- Aucun mot de passe n'est renvoyé dans une réponse.
- Un échec de connexion renvoie toujours `AUTH_INVALID`, sans révéler si l'identifiant existe.
- Le jeton de session est généré par le serveur et ne contient aucune donnée sensible.
- Une demande hors de portée renvoie `NOT_FOUND` : son existence n'est pas révélée.
- TCP ne chiffre pas les échanges. Le prototype fonctionne sur réseau local isolé. TLS est l'étape suivante avant toute mise en production.

---

## 11. Propriété des tables

- `users`, `sessions`, `services` : responsable Abdourahim.
- `request_types`, `requests`, `request_history`, `request_attachments` : responsable Vick. Elles référencent `users(id)`.

---

## 12. Points ouverts

| Point | Décision à prendre |
|---|---|
| Code pour une requête sans `id` | Choisir entre `BAD_REQUEST` (proposé) et un code dédié |
| Délai côté client | Le protocole indique 15 s ; le client Flutter utilise actuellement 10 s. Aligner le client. |
| `sessions.expires_at` | Passer en `TIMESTAMPTZ` pour éviter le décalage d'une heure observé au login |
| Encodage des jetons | Le padding `=` est accepté ; décider s'il est retiré |
| Schéma partagé | Aligner `users.service` / `service_id`, `sessions.token` / `token_hash`, colonnes `email` et `full_name` avec Abdourahim |

---

## 13. Validation

| Élément | Olama | Abdourahim | Habiba |
|---|---|---|---|
| Framing `LF`, limite 1 Mo | ☑ | ☑ | ☐ |
| Structure requête et réponse | ☑ | ☑ | ☐ |
| Délai | ☑ | ☑ | ☐ |
| Notifications (format réservé) | ☑ | ☑ | ☐ |
| Types et codes d'erreur | ☑ | ☑ | ☐ |
| Authentification (section 7) | ☐ | ☐ | ☐ |
| Actions `requests.*` (section 8) | ☐ | ☐ | ☐ |
| Code pour requête sans `id` | ☐ | ☐ | ☐ |

---

## 14. Historique

| Date | Modification |
|---|---|
| 6 nov. 2026 | Décisions de l'atelier, accord d'Abdourahim |
| 28 nov. 2026 | Ajout de l'authentification (login par nom d'utilisateur ou e-mail), des actions `requests.*`, des pièces jointes et des codes `FORBIDDEN` et `INVALID_TRANSITION` |