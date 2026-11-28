import 'package:flutter/material.dart';

import 'package:client/core/api.dart';
import 'package:client/core/models.dart';
import 'package:client/core/protocol_client.dart';
import 'package:client/features/agent/agent_shell.dart';
import 'package:client/features/auth/login_screen.dart';
import 'package:client/features/student/student_shell.dart';
import 'package:client/ui/app_theme.dart';

/// Adresse du serveur. 127.0.0.1 sur le même ordinateur ;
/// 10.0.2.2 depuis l'émulateur Android ; l'IP du serveur sur le réseau du campus pour un téléphone.
const kServerHost = '127.0.0.1';
const kServerPort = 4000;

void main() {
  runApp(const NohApp());
}

class NohApp extends StatefulWidget {
  const NohApp({super.key});

  @override
  State<NohApp> createState() => _NohAppState();
}

class _NohAppState extends State<NohApp> {
  final _api = NohApi(host: kServerHost, port: kServerPort);
  Session? _session;

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  Future<void> _deconnecter() async {
    final session = _session;
    if (session != null) {
      try {
        await _api.logout(session.token);
      } on ApiException {
        // Le jeton reste inutilisable côté client même si le serveur est injoignable.
      }
    }
    if (mounted) {
      setState(() => _session = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;

    final Widget accueil;
    if (session == null) {
      accueil = LoginScreen(
        api: _api,
        onLoggedIn: (s) => setState(() => _session = s),
      );
    } else if (session.user.isStudent) {
      accueil = StudentShell(
        api: _api,
        session: session,
        onLogout: _deconnecter,
      );
    } else {
      accueil = AgentShell(
        api: _api,
        session: session,
        onLogout: _deconnecter,
      );
    }

    return MaterialApp(
      title: 'N.O.H. CloudMesh',
      debugShowCheckedModeBanner: false,
      theme: nohTheme(),
      home: accueil,
    );
  }
}