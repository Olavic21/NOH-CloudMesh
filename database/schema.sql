-- Schéma de base de données pour N.O.H. CloudMesh
-- PostgreSQL 16+

-- Extension pour le hachage bcrypt (nécessite l'installation de l'extension pgcrypto)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Table des services (pour les agents)
-- Doit être créée avant users car users.service_id la référence
CREATE TABLE IF NOT EXISTS services (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) UNIQUE NOT NULL,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Pour les bases existantes créées avant l'ajout de is_active
ALTER TABLE services ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE;

-- Table des utilisateurs
CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(20) NOT NULL CHECK (role IN ('STUDENT', 'AGENT', 'ADMIN')),
    full_name VARCHAR(255),
    service_id INTEGER REFERENCES services(id) ON DELETE SET NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Pour les bases existantes créées avant l'ajout de is_active
ALTER TABLE users ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT TRUE;

-- Table des sessions
CREATE TABLE IF NOT EXISTS sessions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token VARCHAR(255) UNIQUE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP,
    last_activity TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Index pour optimiser les recherches
CREATE INDEX IF NOT EXISTS idx_users_username ON users(username);
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);
CREATE INDEX IF NOT EXISTS idx_users_role ON users(role);
CREATE INDEX IF NOT EXISTS idx_sessions_token ON sessions(token);
CREATE INDEX IF NOT EXISTS idx_sessions_user_id ON sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_sessions_expires_at ON sessions(expires_at);

-- Trigger pour mettre à jour updated_at automatiquement
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Données initiales pour les services
INSERT INTO services (name, description) VALUES
    ('Scolarité', 'Service des affaires scolaires'),
    ('Finance', 'Service financier'),
    ('RH', 'Ressources humaines')
ON CONFLICT (name) DO NOTHING;

-- Utilisateur administrateur par défaut (mot de passe: admin123)
-- Le hash est généré avec SHA-256 (identique à AuthService.hashPassword)
INSERT INTO users (username, email, password_hash, role, full_name)
VALUES (
    'admin',
    'admin@noh.edu',
    '240be518fabd2724ddb6f04eeb1da5967448d7e831c08c8fa822809f74c720a9',
    'ADMIN',
    'Administrateur Système'
) ON CONFLICT (username) DO NOTHING;

-- Comptes de test (mot de passe: demo123)
-- Hash SHA-256 de "demo123"
INSERT INTO users (username, email, password_hash, role, full_name, service_id)
VALUES (
    'etudiant',
    'etudiant@noh.edu',
    'd3ad9315b7be5dd53b31a273b3b3aba5defe700808305aa16a3062b76658a791',
    'STUDENT',
    'Étudiant Démo',
    NULL
) ON CONFLICT (username) DO NOTHING;

INSERT INTO users (username, email, password_hash, role, full_name, service_id)
VALUES (
    'agent',
    'agent@noh.edu',
    'd3ad9315b7be5dd53b31a273b3b3aba5defe700808305aa16a3062b76658a791',
    'AGENT',
    'Agent Démo',
    (SELECT id FROM services WHERE name = 'Scolarité' LIMIT 1)
) ON CONFLICT (username) DO NOTHING;

-- =====================================================================
-- Module Gestion des Demandes Administratives (Olama)
-- =====================================================================

-- Table des demandes administratives
CREATE TABLE IF NOT EXISTS requests (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    request_type VARCHAR(50) NOT NULL CHECK (request_type IN (
        'ATTESTATION_SCOLARITE',
        'CERTIFICAT_SCOLARITE',
        'RELEVE_NOTES',
        'RECLAMATION_ADMINISTRATIVE'
    )),
    description TEXT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'SUBMITTED' CHECK (status IN (
        'SUBMITTED', 'IN_REVIEW', 'NEEDS_INFO', 'APPROVED', 'REJECTED'
    )),
    service_id INTEGER NOT NULL REFERENCES services(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_requests_user ON requests(user_id);
CREATE INDEX IF NOT EXISTS idx_requests_status ON requests(status);
CREATE INDEX IF NOT EXISTS idx_requests_service ON requests(service_id);

-- Historique des transitions de statut
CREATE TABLE IF NOT EXISTS request_history (
    id SERIAL PRIMARY KEY,
    request_id INTEGER NOT NULL REFERENCES requests(id) ON DELETE CASCADE,
    previous_status VARCHAR(20),
    new_status VARCHAR(20) NOT NULL,
    actor_id INTEGER NOT NULL REFERENCES users(id),
    comment TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_history_request ON request_history(request_id);

-- Pièces jointes des demandes
CREATE TABLE IF NOT EXISTS attachments (
    id SERIAL PRIMARY KEY,
    request_id INTEGER NOT NULL REFERENCES requests(id) ON DELETE CASCADE,
    original_name VARCHAR(255) NOT NULL,
    stored_name VARCHAR(255) NOT NULL,
    mime_type VARCHAR(100) NOT NULL,
    file_size INTEGER NOT NULL,
    storage_path VARCHAR(500) NOT NULL,
    checksum VARCHAR(64) NOT NULL,
    upload_status VARCHAR(20) NOT NULL DEFAULT 'COMPLETED' CHECK (upload_status IN (
        'UPLOADING', 'COMPLETED', 'FAILED'
    )),
    uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_attachments_request ON attachments(request_id);

-- Trigger updated_at pour requests
CREATE TRIGGER update_requests_updated_at
    BEFORE UPDATE ON requests
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- ============================================================
-- Module notifications (Habiba)
-- Une notification est destinée à un utilisateur unique et
-- persistée afin d'être récupérée après une reconnexion.
-- ============================================================

CREATE TABLE IF NOT EXISTS notifications (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    event_id VARCHAR(50) UNIQUE NOT NULL,
    event_type VARCHAR(50) NOT NULL CHECK (event_type IN (
        'STATUS_CHANGED',
        'INFORMATION_REQUESTED',
        'REQUEST_APPROVED',
        'REQUEST_REJECTED',
        'ATTACHMENT_ADDED',
        'REQUEST_SUBMITTED'
    )),
    payload JSONB NOT NULL DEFAULT '{}'::jsonb,
    -- TODO: ajouter FK vers requests(id) après merge de feature/requests-module
    request_id INTEGER,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    read_at TIMESTAMP,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_notifications_user ON notifications(user_id);
CREATE INDEX IF NOT EXISTS idx_notifications_user_read
    ON notifications(user_id, is_read, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_event ON notifications(event_id);
CREATE INDEX IF NOT EXISTS idx_notifications_request ON notifications(request_id);

-- Pour les bases existantes : ajouter REQUEST_SUBMITTED aux types autorisés
ALTER TABLE notifications DROP CONSTRAINT IF EXISTS notifications_event_type_check;
ALTER TABLE notifications ADD CONSTRAINT notifications_event_type_check
    CHECK (event_type IN (
        'STATUS_CHANGED',
        'INFORMATION_REQUESTED',
        'REQUEST_APPROVED',
        'REQUEST_REJECTED',
        'ATTACHMENT_ADDED',
        'REQUEST_SUBMITTED'
    ));

