# Guide de démarrage — N.O.H. CloudMesh

Ce document explique comment installer et démarrer le projet sur toutes les plateformes.

## Architecture

Le projet est composé de 3 packages Dart/Flutter :

| Package   | Rôle                                        | Ports        |
|-----------|---------------------------------------------|--------------|
| `common/` | Code partagé (protocole, framing, modèles)  | —            |
| `server/` | Serveur TCP + WebSocket + PostgreSQL        | 4000 (TCP), 4001 (WS) |
| `client/` | Application Flutter (UI + client WS)        | —            |
| `database/` | Schéma SQL PostgreSQL (source unique)     | —            |

Flux : le client se connecte au serveur en **WebSocket** (port **4001**) — transport
commun à toutes les plateformes, web inclus. Le serveur expose aussi un socket TCP
brut (port **4000**, Length-Prefix Framing) pour les clients natifs. Les deux
partagent le même processeur de protocole et la même base **PostgreSQL**
(port 5432, base `noh_cloudmesh`).

## Prérequis

- **Dart SDK** ≥ 3.0 (`dart --version`) — requis pour `common/` et `server/`
- **Flutter SDK** — requis pour `client/`
- **PostgreSQL** 16+ — requis pour le serveur
- Selon la plateforme cible : Visual Studio (Windows), Android Studio/SDK (Android),
  Xcode (iOS/macOS), toolchain Linux

## 1. Installer les dépendances

```powershell
dart pub get   # dans common/  (optionnel, sans dépendance externe)
dart pub get   # dans server/
flutter pub get  # dans client/ (installe aussi noh_common via path: ../common)
```

## 2. Préparer la base de données PostgreSQL

Le serveur attend par défaut :

- hôte `localhost`, port `5432`
- base `noh_cloudmesh`
- utilisateur `noh` / mot de passe `noh123`

### a) Créer l'utilisateur et la base

```powershell
psql -U postgres -c "CREATE USER noh WITH PASSWORD 'noh123';"
psql -U postgres -c "CREATE DATABASE noh_cloudmesh OWNER noh;"
```

### b) Charger le schéma

```powershell
psql -U noh -d noh_cloudmesh -f database/schema.sql
```

> Le schéma utilise l'extension `pgcrypto`. Un utilisateur admin par défaut
> (`admin` / `admin123`) est créé par le script SQL.
>
> `database/schema_sqlite.sql` est un vestige de l'ancienne version SQLite :
> **ne pas l'utiliser**, PostgreSQL est la seule base du projet.

### c) Personnaliser la connexion (optionnel)

Les paramètres DB sont centralisés dans `server/lib/src/config.dart` et
overridables par variables d'environnement :

| Variable       | Défaut          |
|----------------|-----------------|
| `PGHOST`       | `localhost`     |
| `PGPORT`       | `5432`          |
| `PGDATABASE`   | `noh_cloudmesh` |
| `PGUSER`       | `noh`           |
| `PGPASSWORD`   | `noh123`        |

## 3. Démarrer le serveur

```powershell
cd server
dart run bin/server.dart
```

Sortie attendue :

```
Starting N.O.H. CloudMesh server...
Connected to PostgreSQL database: noh_cloudmesh
TCP server listening on port 4000
WebSocket server listening on port 4001
N.O.H. CloudMesh server started (TCP:4000, WS:4001)
```

Laisser ce terminal ouvert. Pour arrêter : `Ctrl+C`.

## 4. Démarrer le client

### Web

```powershell
cd client
flutter run -d chrome                 # ouvre Chrome
# ou
flutter run -d web-server --web-port=8081   # sans ouvrir de navigateur
```

> Le client utilise WebSocket (`ws://`), donc **le login fonctionne dans le
> navigateur**. En debug, l'hôte est déduit de l'URL de la page (`Uri.base.host`),
> ce qui permet aussi d'accéder au serveur depuis un autre poste du réseau local.
> En production derrière HTTPS, il faudra passer en `wss://` (TLS).

### Windows (desktop)

Prérequis : Visual Studio avec la charge de travail « Développement Desktop en C++ ».

```powershell
cd client
flutter run -d windows
```

### Android

Prérequis : Android Studio + émulateur ou appareil USB (débogage USB activé).

```powershell
cd client
flutter devices          # vérifier que l'émulateur/appareil est détecté
flutter run              # ou flutter run -d <device-id>
```

> Sur émulateur Android, l'hôte `localhost` est automatiquement remplacé par
> `10.0.2.2` (voir `client/lib/services/auth_service.dart`). Sur un appareil
> physique, il faut mettre l'IP locale du PC dans `_host`.

### iOS

Nécessite **macOS** avec Xcode installé.

```powershell
cd client
flutter run -d <iphone-ou-simulateur>
```

### Linux

Prérequis : toolchain desktop (`clang`, `cmake`, `ninja`, GTK3).

```powershell
cd client
flutter run -d linux
```

### macOS

Nécessite macOS avec Xcode.

```powershell
cd client
flutter run -d macos
```

## 5. Builds de production

```powershell
cd client
flutter build web            # → build/web
flutter build windows --release
flutter build apk --release  # Android
flutter build appbundle      # Android (Play Store)
flutter build ios            # macOS requis
flutter build linux
flutter build macos
```

## 6. Tests

```powershell
cd common;   dart test
cd ..\server; dart test
cd ..\client; flutter test
```

## Dépannage

| Symptôme | Cause probable | Solution |
|---|---|---|
| `Failed to bind ... port = 4000/4001/8080` | Port déjà utilisé | Arrêter le processus (`netstat -ano \| findstr :4001`) ou changer `--web-port` |
| `Connection refused` côté client | Serveur non démarré ou mauvais port | Le client utilise le port **4001** (WebSocket) — vérifier que `bin/server.dart` tourne |
| `Connection refused` à PostgreSQL | PostgreSQL non démarré ou mauvais identifiants | Vérifier le service PostgreSQL et les variables `PG*` (`server/lib/src/config.dart`) |
| Login impossible depuis l'émulateur Android | Mauvaise IP hôte | `10.0.2.2` est automatique ; appareil physique → IP locale du PC |
| WebSocket refusé depuis un autre poste | Le serveur écoute mais le client tape `localhost` | Sur web, l'hôte vient de l'URL de la page — ouvrir `http://<ip-du-pc>:8081` |
| `pub get` échoue | Chemin `path: ../common` incorrect | Lancer `pub get` depuis la racine de chaque package |

## Identifiants de test

- **Admin** : `admin` / `admin123`
- **Étudiant** : `etudiant` / `demo123`
- **Agent (service Scolarité)** : `agent` / `demo123`

## Module Gestion des Demandes

Implémenté de bout en bout (tables `requests`, `request_history`, `attachments`) :

- **Protocole** : `GET_SERVICES`, `SUBMIT_REQUEST`, `GET_MY_REQUESTS`,
  `GET_SERVICE_REQUESTS`, `GET_REQUEST_DETAILS`, `UPDATE_REQUEST_STATUS`,
  `UPLOAD_ATTACHMENT`, `DOWNLOAD_ATTACHMENT`
- **Serveur** : `server/lib/requests/` (RequestService + RequestHandler),
  stockage des fichiers dans `server/storage/`
- **Client** : écrans `new_request_screen`, `my_requests_screen`,
  `agent_requests_screen`, `request_details_screen` + `home_screen`
- **Test E2E** : `dart run tool/requests_smoke.dart` depuis `server/`
