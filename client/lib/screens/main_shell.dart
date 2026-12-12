/// Shell de navigation principal, calqué sur la maquette.
///
/// Barre latérale navy (230 px) sur grand écran, barre d'onglets
/// blanche en bas sur petit écran. Les entrées dépendent du rôle :
/// - Étudiant : Accueil, Nouvelle, Demandes, Historique, Alertes, Profil
/// - Agent   : Accueil, À traiter, Traités
/// - Admin   : Accueil, Étudiants, Agents, Services, Supervision
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import '../services/auth_service.dart';
import '../widgets/ui_kit.dart';
import '../features/notifications/notification_service.dart';
import 'admin_users_screen.dart';
import 'agent_requests_screen.dart';
import 'agents_screen.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'my_requests_screen.dart';
import 'new_request_screen.dart';
import 'profile_screen.dart';
import 'services_screen.dart';
import 'supervision_screen.dart';
import '../features/notifications/notifications_screen.dart';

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
  int _unreadNotifications = 0;
  Timer? _pollTimer;
  StreamSubscription<Event>? _eventSub;
  late final List<_NavItem> _items;

  @override
  void initState() {
    super.initState();
    _items = _buildItems(AuthService.instance.currentUser?.role);
    _startNotificationPolling();
    _subscribeEvents();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _eventSub?.cancel();
    super.dispose();
  }

  /// Écoute les événements temps réel du serveur.
  void _subscribeEvents() {
    _eventSub = AuthService.instance.eventStream.listen((event) {
      if (!mounted) return;
      switch (event.event) {
        case 'NOTIFICATION':
          _refreshUnread();
          final payload = event.payload;
          final title = payload['title'] as String? ?? 'Notification';
          final message = payload['message'] as String?;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message == null ? title : '$title — $message'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        case 'REQUEST_SUBMITTED':
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Nouvelle demande reçue'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    });
  }

  /// Actualise périodiquement le nombre de notifications non lues.
  void _startNotificationPolling() {
    if (AuthService.instance.currentUser?.role != UserRole.student) return;
    _refreshUnread();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _refreshUnread(),
    );
  }

  Future<void> _refreshUnread() async {
    try {
      final page = await NotificationsService.instance.fetch(
        unreadOnly: true,
        limit: 1,
      );
      if (mounted && page.unreadCount != _unreadNotifications) {
        setState(() => _unreadNotifications = page.unreadCount);
      }
    } catch (_) {
      // Silencieux : le badge n'est pas critique.
    }
  }

  List<_NavItem> _buildItems(UserRole? role) {
    switch (role) {
      case UserRole.agent:
        return [
          _NavItem('Accueil', Icons.dashboard_outlined, Icons.dashboard,
              const DashboardScreen()),
          _NavItem('À traiter', Icons.inbox_outlined, Icons.inbox,
              const AgentRequestsScreen()),
          _NavItem('Traités', Icons.history_outlined, Icons.history,
              const AgentRequestsScreen(processedOnly: true)),
        ];
      case UserRole.admin:
        return [
          _NavItem('Accueil', Icons.dashboard_outlined, Icons.dashboard,
              const DashboardScreen()),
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

  /// Icône d'onglet avec badge non-lues sur « Alertes ».
  Widget _navIcon(_NavItem item, {required bool selected}) {
    final icon = Icon(
      selected ? item.selectedIcon : item.icon,
      color: selected ? AppColors.blue : AppColors.muted,
    );
    if (item.label == 'Alertes' && _unreadNotifications > 0) {
      return Badge.count(
        count: _unreadNotifications,
        backgroundColor: AppColors.ko,
        textColor: Colors.white,
        child: icon,
      );
    }
    return icon;
  }

  Future<void> _logout() async {
    await AuthService.instance.logout();
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 720;
    final body = IndexedStack(
      index: _index,
      children: _items.map((item) => item.screen).toList(),
    );

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            _SideNav(
              items: _items,
              selectedIndex: _index,
              onSelected: (i) => setState(() => _index = i),
              onLogout: _logout,
              unreadCount: _unreadNotifications,
            ),
            const VerticalDivider(width: 1, color: AppColors.border),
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
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.blueLight,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: _items
            .map(
              (item) => NavigationDestination(
                icon: _navIcon(item, selected: false),
                selectedIcon: _navIcon(item, selected: true),
                label: item.label,
              ),
            )
            .toList(),
      ),
    );
  }
}

/// Barre latérale navy de la maquette (`.side`).
class _SideNav extends StatelessWidget {
  const _SideNav({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.onLogout,
    this.unreadCount = 0,
  });

  final List<_NavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onLogout;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final roleLabel = switch (user?.role) {
      UserRole.student => 'Étudiant',
      UserRole.agent => 'Agent',
      UserRole.admin => 'Administrateur',
      null => '',
    };

    return Container(
      width: 230,
      color: AppColors.navy,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Marque
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 18),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.hub_outlined,
                    color: AppColors.navy,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'N.O.H. CloudMesh',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          // Entrées de navigation
          for (var i = 0; i < items.length; i++)
            _SideNavButton(
              item: items[i],
              selected: i == selectedIndex,
              onTap: () => onSelected(i),
              badgeCount: items[i].label == 'Alertes' ? unreadCount : 0,
            ),
          const Spacer(),
          // Bloc utilisateur + déconnexion
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0x33FFFFFF)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user?.fullName ?? user?.username ?? '',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                Text(
                  roleLabel,
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: onLogout,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(Icons.logout, size: 16, color: Color(0xFFCBD5E1)),
                        SizedBox(width: 8),
                        Text(
                          'Déconnexion',
                          style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SideNavButton extends StatelessWidget {
  const _SideNavButton({
    required this.item,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.blue : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              badgeCount > 0
                  ? Badge.count(
                      count: badgeCount,
                      backgroundColor: AppColors.ko,
                      textColor: Colors.white,
                      child: Icon(
                        selected ? item.selectedIcon : item.icon,
                        size: 18,
                        color: selected
                            ? Colors.white
                            : const Color(0xFFCBD5E1),
                      ),
                    )
                  : Icon(
                      selected ? item.selectedIcon : item.icon,
                      size: 18,
                      color: selected
                          ? Colors.white
                          : const Color(0xFFCBD5E1),
                    ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.label,
                  style: TextStyle(
                    color: selected ? Colors.white : const Color(0xFFCBD5E1),
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
