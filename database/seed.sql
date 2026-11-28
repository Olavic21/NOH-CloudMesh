-- ==========================================================
-- N.O.H. CloudMesh — données de test : module des demandes
-- Fichier : database/seed.sql
-- À exécuter uniquement sur une base de test.
-- Les mots de passe sont des valeurs factices non utilisables.
-- ==========================================================

INSERT INTO request_types (code, label, service) VALUES
    ('ATTESTATION_SCOLARITE',      'Attestation de scolarité',    'SCOLARITE'),
    ('CERTIFICAT_SCOLARITE',       'Certificat de scolarité',     'SCOLARITE'),
    ('RELEVE_NOTES',               'Relevé de notes',             'SCOLARITE'),
    ('RECLAMATION_ADMINISTRATIVE', 'Réclamation administrative',  'RECLAMATIONS')
ON CONFLICT (code) DO NOTHING;

INSERT INTO users (username, password_hash, role, service) VALUES
    ('etudiant_test',     'NON_UTILISABLE', 'STUDENT', NULL),
    ('agent_scolarite',   'NON_UTILISABLE', 'AGENT',   'SCOLARITE'),
    ('agent_reclamations','NON_UTILISABLE', 'AGENT',   'RECLAMATIONS')
ON CONFLICT (username) DO NOTHING;