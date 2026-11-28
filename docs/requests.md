# Module demandes administratives

Ce document décrit les actions `requests.*` du serveur N.O.H. CloudMesh (protocole v1, voir `docs/protocole.md`).

## Authentification

Toutes les actions `requests.*` exigent un champ `token` dans l'enveloppe, obtenu par `auth.login` (voir `docs/protocole.md`, section authentification). Sans jeton : `AUTH_REQUIRED`. Jeton inconnu ou expiré : `AUTH_INVALID`.

## Statuts

| Statut | Signification |
|---|---|
| `SUBMITTED` | Demande reçue, pas encore prise en charge |
| `IN_REVIEW` | En cours de traitement par un agent |
| `NEEDS_INFO` | L'agent demande un complément à l'étudiant |
| `APPROVED` | Demande acceptée (statut final) |
| `REJECTED` | Demande refusée (statut final) |

## Transitions autorisées

| De | Vers | Qui | Commentaire |
|---|---|---|---|
| `SUBMITTED` | `IN_REVIEW` | Agent du service | facultatif |
| `IN_REVIEW` | `NEEDS_INFO` | Agent du service | **obligatoire** |
| `IN_REVIEW` | `APPROVED` | Agent du service | facultatif |
| `IN_REVIEW` | `REJECTED` | Agent du service | **obligatoire** |
| `NEEDS_INFO` | `IN_REVIEW` | Étudiant propriétaire (via `requests.respond`) | **obligatoire** |

Toute autre transition répond `INVALID_TRANSITION`. Les statuts finaux n'autorisent aucune transition.

## Visibilité

- Un **étudiant** ne voit que ses propres demandes.
- Un **agent** ne voit que les demandes de son service.
- Une demande hors de portée répond `NOT_FOUND` : son existence n'est pas révélée.
- Un **agent** ne peut pas créer de demande (`FORBIDDEN`).
- Un **étudiant** ne peut pas changer de statut (`FORBIDDEN`).

## Actions

### `requests.create` (étudiant)

Payload : `request_type` (code de type actif, ex. `ATTESTATION_SCOLARITE`), `description` (1 à 500 caractères après suppression des espaces).

Réponse : `id`, `reference` (format `DEM-AAAA-000001`), `status` (`SUBMITTED`), `created_at`.

### `requests.list_mine` (étudiant)

Payload facultatif : `limit` (1 à 100, défaut 50), `offset` (défaut 0).

Réponse : `requests`, liste triée du plus récent au plus ancien.

### `requests.list_service` (agent)

Payload facultatif : `status` (l'un des cinq statuts), `limit`, `offset`.

Réponse : `requests`, liste des demandes du service de l'agent.

### `requests.get` (étudiant propriétaire ou agent du service)

Payload : `id` (entier).

Réponse : `request` (même forme que les éléments de liste).

### `requests.transition` (agent du service)

Payload : `id`, `to_status`, `comment` (obligatoire pour `NEEDS_INFO` et `REJECTED`).

Réponse : `id`, `status`, `updated_at`.

### `requests.respond` (étudiant propriétaire)

Payload : `id`, `comment` (obligatoire, non vide).

Réponse : `id`, `status` (`IN_REVIEW`), `updated_at`.

## Historique

Chaque changement de statut ajoute une ligne dans `request_history` (statut précédent, nouveau statut, auteur, commentaire), dans la même transaction que la mise à jour. La création écrit la première ligne, avec `from_status` à `NULL`.

Le verrou `SELECT … FOR UPDATE` empêche deux agents de modifier la même demande en même temps.

## Codes d'erreur

| Code | Cas |
|---|---|
| `BAD_REQUEST` | Champ manquant, mal typé, hors limites, commentaire absent |
| `AUTH_REQUIRED` | Jeton absent |
| `AUTH_INVALID` | Jeton inconnu ou expiré |
| `FORBIDDEN` | Rôle insuffisant pour l'action |
| `NOT_FOUND` | Demande inexistante ou hors de portée |
| `INVALID_TRANSITION` | Transition interdite depuis le statut courant |
| `INTERNAL` | Erreur serveur inattendue, journalisée côté serveur |

## Exemple

```json
{"id":1,"type":"requests.create","token":"<jeton étudiant>","payload":{"request_type":"ATTESTATION_SCOLARITE","description":"Attestation pour un dossier de bourse"}}
{"id":1,"ok":true,"payload":{"id":12,"reference":"DEM-2026-000012","status":"SUBMITTED","created_at":"2026-11-28T18:00:00.000Z"}}
```