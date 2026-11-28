-- Données de la maquette : types de demande et comptes de démonstration (mot de passe demo1234).
INSERT INTO request_types (code, label, service, is_active) VALUES
    ('ATTESTATION_SCOLARITE', 'Attestation de scolarité', 'SCOLARITE', TRUE),
    ('CERTIFICAT_SCOLARITE', 'Certificat de réussite', 'SCOLARITE', TRUE),
    ('RELEVE_NOTES', 'Relevé de notes', 'SCOLARITE', TRUE),
    ('RECLAMATION_ADMINISTRATIVE', 'Réclamation de note', 'RECLAMATIONS', TRUE),
    ('CHANGEMENT_FILIERE', 'Changement de filière', 'SCOLARITE', TRUE)
ON CONFLICT (code) DO UPDATE SET
    label = EXCLUDED.label,
    service = EXCLUDED.service,
    is_active = EXCLUDED.is_active;

UPDATE users SET full_name = 'Aïcha Mballa', email = 'aicha.mballa@univ-demo.cm',
    password_hash = crypt('demo1234', gen_salt('bf', 12))
WHERE username = 'etudiant_test';

UPDATE users SET full_name = 'M. Tchoua', email = 'm.tchoua@univ-demo.cm',
    password_hash = crypt('demo1234', gen_salt('bf', 12))
WHERE username = 'agent_scolarite';

UPDATE users SET full_name = 'Mme Ngono', email = 'mme.ngono@univ-demo.cm',
    password_hash = crypt('demo1234', gen_salt('bf', 12))
WHERE username = 'agent_reclamations';