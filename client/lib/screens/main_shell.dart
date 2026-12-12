/// Shell de navigation principal, calqué sur la maquette.
///
/// Barre latérale (NavigationRail) sur grand écran, barre d'onglets
/// en bas sur petit écran. Les entrées dépendent du rôle :
/// - Étudiant : Accueil, Nouvelle, Demandes, Historique, Alertes, Profil
/// - Agent   : Accueil, À traiter, Traités
/// - Admin   : Accueil, Étudiants, Agents, Services, Supervision
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import 'admin_users_screen.dart';
import 'agent_requests_screen.dart';
import 'agents_screen.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'my_requests_screen.dart';
import 'new_request_screen.dart';
import '../features/notifications/notifications_screen.dart';
import 'profile_screen.dart';
import 'services_screen.dart';
import 'supervision_screen.dart';

class _NavItem {
  const _NavItem(this.label, this.icon, this.selectedIcon, this.screen);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget screen;
}

/// Coquille de navigation principale après connexion.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  late final List<_NavItem> _items;

  @override
  void initState() {
    super.initState();
    _items = _buildItems(AuthService.instance.currentUser?.role);
  }

  List<_NavItem> _buildItems(UserRole? role) {
    switch (role) {
      case UserRole.agent:
        return [
          _NavItem('Accueil', Icons.dashboard_outlined,
              Icons.dashboard, const DashboardScreen()),
          _NavItem('À traiter', Icons.inbox_outlined, Icons.inbox,
              const AgentRequestsScreen()),
          _NavItem('Traités', Icons.history_outlined, Icons.history,
              const AgentRequestsScreen(processedOnly: true)),
        ];
      case UserRole.admin:
        return [
          _NavItem('Accueil', Icons.dashboard_outlined,
              Icons.dashboard, const DashboardScreen()),
          _NavItem('Étudiants', Icons.people_outline, Icons.people,
              const AdminUsersScreen()),
          _NavItem('Agents', Icons.support_agent_outlined,
              Icons.support_agent, const AgentsScreen()),
          _NavItem('Services', Icons.business_outlined, Icons.business,
              const ServicesScreen()),
          _NavItem('Supervision', Icons.visibility_outlined,
              Icons.visibility, const SupervisionScreen()),
        ];
      case UserRole.student:
      case null:
        return [
          _NavItem('Accueil', Icons.home_outlined, Icons.home,
              const DashboardScreen()),
          _NavItem('Nouvelle', Icons.note_add_outlined, Icons.note_add,
              const NewRequestScreen(embedded: true)),
          _NavItem('Demandes', Icons.folder_outlined, Icons.folder,
              const MyRequestsScreen()),
          _NavItem('Historique', Icons.history_outlined, Icons.history,
              const HistoryScreen()),
          _NavItem('Alertes', Icons.notifications_outlined,
              Icons.notifications, const NotificationsScreen()),
          _NavItem('Profil', Icons.person_outline, Icons.person,
              const ProfileScreen()),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 720;

    final destinations = _items
        .map(
          (item) => NavigationDestination(
            icon: Icon(item.icon),
            selectedIcon: Icon(item.selectedIcon),
            label: item.label,
          ),
        )
        .toList();

    final body = IndexedStack(
      index: _index,
      children: _items.map((item) => item.screen).toList(),
    );

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              labelType: NavigationRailLabelType.all,
              destinations: _items
                  .map(
                    (item) => NavigationRailDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selectedIcon),
                      label: Text(item.label),
                    ),
                  )
                  .toList(),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: destinations,
      ),
    );
  }
}
