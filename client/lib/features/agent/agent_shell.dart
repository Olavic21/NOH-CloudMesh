import 'package:flutter/material.dart';

import 'package:client/core/api.dart';
import 'package:client/core/models.dart';
import 'package:client/features/agent/agent_requests_screen.dart';
import 'package:client/features/common/profile_screen.dart';

/// Navigation de l'espace agent : file à traiter, demandes traitées, profil.
class AgentShell extends StatefulWidget {
  const AgentShell({
    super.key,
    required this.api,
    required this.session,
    required this.onLogout,
  });

  final NohApi api;
  final Session session;
  final Future<void> Function() onLogout;

  @override
  State<AgentShell> createState() => _AgentShellState();
}

class _AgentShellState extends State<AgentShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      AgentRequestsScreen(
        api: widget.api,
        session: widget.session,
        queue: AgentQueue.aTraiter,
      ),
      AgentRequestsScreen(
        api: widget.api,
        session: widget.session,
        queue: AgentQueue.traitees,
      ),
      ProfileScreen(session: widget.session, onLogout: widget.onLogout),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(_titre(_index))),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inbox_outlined),
            selectedIcon: Icon(Icons.inbox),
            label: 'À traiter',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Traitées',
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
        0 => 'Demandes à traiter',
        1 => 'Demandes traitées',
        _ => 'Profil',
      };
}