/// Écran de connexion (login).
library;

import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../widgets/ui_kit.dart';

/// Écran de connexion.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Service d'authentification
  final AuthService _auth = AuthService.instance;

  // Contrôleurs pour les champs de texte
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // État de chargement
  bool _isLoading = false;

  // Message d'erreur
  String? _errorMessage;

  @override
  void dispose() {
    // Libérer les contrôleurs quand l'écran est détruit
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Tente de connecter l'utilisateur.
  Future<void> _login() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    // Validation basique
    if (username.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Veuillez remplir tous les champs';
      });
      return;
    }

    // Afficher l'état de chargement
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Connecter au serveur si ce n'est pas déjà fait
      if (!_auth.isConnected) {
        await _auth.connect();
      }

      // Tenter la connexion
      final success = await _auth.login(username, password);

      if (success) {
        // Connexion réussie
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          // Naviguer vers l'écran d'accueil
          Navigator.of(context).pushReplacementNamed('/home');
        }
      } else {
        // Connexion échouée
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'Nom d\'utilisateur ou mot de passe incorrect';
          });
        }
      }
    } catch (e) {
      // Erreur de connexion au serveur
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Erreur de connexion au serveur: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('N.O.H. CloudMesh - Connexion'),
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
      ),
      body: Container(
        color: AppColors.bg,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 380),
              padding: const EdgeInsets.all(24),
              decoration: AppDecorations.card(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo façon maquette
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.navy,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.hub_outlined,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'N.O.H. CloudMesh',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Espace utilisateur – accessible sur le réseau du campus',
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                  ),
                  const SizedBox(height: 20),

                  // Message d'erreur
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline,
                              color: AppColors.ko, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: AppColors.ko,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Champ username
                  TextField(
                    controller: _usernameController,
                    decoration: const InputDecoration(
                      labelText: 'Nom d\'utilisateur',
                      hintText: 'Entrez votre nom d\'utilisateur',
                      prefixIcon: Icon(Icons.person_outline, size: 18),
                    ),
                    enabled: !_isLoading,
                  ),
                  const SizedBox(height: 14),

                  // Champ password
                  TextField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe',
                      hintText: 'Entrez votre mot de passe',
                      prefixIcon: Icon(Icons.lock_outline, size: 18),
                    ),
                    enabled: !_isLoading,
                    onSubmitted: (_) => _login(),
                  ),
                  const SizedBox(height: 20),

                  // Bouton de connexion
                  FilledButton(
                    onPressed: _isLoading ? null : _login,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      textStyle: const TextStyle(fontSize: 15),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text('Se connecter'),
                  ),
                  const SizedBox(height: 16),

                  // Comptes de test
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Comptes de test :',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 4),
                        Text('admin / admin123'),
                        Text('etudiant / demo123'),
                        Text('agent / demo123'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
