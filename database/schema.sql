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
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Table des utilisateurs
CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(20) NOT NULL CHECK (role IN ('STUDENT', 'AGENT', 'ADMIN')),
    full_name VARCHAR(255),
    service_id INTEGER REFERENCES services(id) ON DELETE SET NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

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
        'ATTACHMENT_ADDED'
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
