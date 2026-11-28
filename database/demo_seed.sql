-- Données de démonstration (provisoire). Jetons fixes : ne pas utiliser hors démo.
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Table créée ici seulement si absente. Le schéma définitif vient du module d'authentification.
CREATE TABLE IF NOT EXISTS sessions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash VARCHAR(64) UNIQUE NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT now(),
    expires_at TIMESTAMP NOT NULL
);

INSERT INTO sessions (user_id, token_hash, expires_at)
SELECT id, encode(digest('demo-etudiant', 'sha256'), 'hex'), now() + interval '30 days'
FROM users WHERE username = 'etudiant_test'
ON CONFLICT (token_hash) DO UPDATE SET expires_at = EXCLUDED.expires_at;

INSERT INTO sessions (user_id, token_hash, expires_at)
SELECT id, encode(digest('demo-scolarite', 'sha256'), 'hex'), now() + interval '30 days'
FROM users WHERE username = 'agent_scolarite'
ON CONFLICT (token_hash) DO UPDATE SET expires_at = EXCLUDED.expires_at;

INSERT INTO sessions (user_id, token_hash, expires_at)
SELECT id, encode(digest('demo-reclamations', 'sha256'), 'hex'), now() + interval '30 days'
FROM users WHERE username = 'agent_reclamations'
ON CONFLICT (token_hash) DO UPDATE SET expires_at = EXCLUDED.expires_at;