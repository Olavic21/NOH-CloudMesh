import 'package:flutter/material.dart';

import 'package:client/core/api.dart';
import 'package:client/core/models.dart';
import 'package:client/features/common/profile_screen.dart';
import 'package:client/features/student/home_screen.dart';
import 'package:client/features/student/request_detail_screen.dart';
import 'package:client/features/student/requests_screen.dart';

/// Navigation de l'espace étudiant. La création de demande arrive à l'étape suivante.
class StudentShell extends StatefulWidget {
  const StudentShell({
    super.key,
    required this.api,
    required this.session,
    required this.onLogout,
  });

  final NohApi api;
  final Session session;
  final Future<void> Function() onLogout;

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  int _index = 0;

  void _ouvrir(RequestItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RequestDetailScreen(
          api: widget.api,
          session: widget.session,
          requestId: item.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(
        api: widget.api,
        session: widget.session,
        onOpen: _ouvrir,
        onNew: () => setState(() => _index = 2),
      ),
      RequestsScreen(
        api: widget.api,
        session: widget.session,
        onOpen: _ouvrir,
      ),
      const Center(child: Text('Nouvelle demande : prochaine étape.')),
      ProfileScreen(session: widget.session, onLogout: widget.onLogout),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titre(_index)),
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Accueil',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder),
            label: 'Demandes',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Nouvelle',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  String _titre(int index) => switch (index) {
        0 => 'Tableau de bord',
        1 => 'Mes demandes',
        2 => 'Nouvelle demande',
        _ => 'Profil',
      };
}