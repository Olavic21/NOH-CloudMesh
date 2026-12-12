/// Tableau de bord adapté au rôle (maquette : vue « Accueil »).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import 'package:noh_common/protocol.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import '../widgets/ui_kit.dart';
import 'request_details_screen.dart';

/// Affiche les statistiques et les dernières demandes selon le rôle.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final AuthService _auth = AuthService.instance;

  bool _isLoading = true;
  String? _errorMessage;
  List<AdminRequest> _requests = [];
  int _userCount = 0;
  StreamSubscription<Event>? _eventSub;

  @override
  void initState() {
    super.initState();
    _load();
    // Rafraîchissement temps réel sur événement serveur
    _eventSub = AuthService.instance.eventStream.listen((event) {
      if (event.event == 'NOTIFICATION' ||
          event.event == 'REQUEST_SUBMITTED') {
        _load(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final role = _auth.currentUser?.role;
      if (role == UserRole.admin) {
        final results = await Future.wait([
          _auth.getServiceRequests(),
          _auth.listUsers(),
        ]);
        _requests = results[0] as List<AdminRequest>;
        _userCount = (results[1] as List).length;
      } else if (role == UserRole.agent) {
        _requests = await _auth.getServiceRequests();
      } else {
        _requests = await _auth.getMyRequests();
      }
      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _errorMessage = 'Erreur: $e';
        _isLoading = false;
      });
    }
  }

  int _countWhere(bool Function(AdminRequest) test) =>
      _requests.where(test).length;

  bool _isPending(AdminRequest r) =>
      r.status == RequestStatus.submitted ||
      r.status == RequestStatus.needsInfo;

  bool _isDone(AdminRequest r) =>
      r.status == RequestStatus.approved ||
      r.status == RequestStatus.rejected;

  @override
  Widget build(BuildContext context) {
    final role = _auth.currentUser?.role ?? UserRole.student;
    return Scaffold(
      body: _buildBody(role),
    );
  }

  Widget _buildBody(UserRole role) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, style: const TextStyle(color: AppColors.ko)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _load, child: const Text('Réessayer')),
          ],
        ),
      );
    }

    final title = role == UserRole.admin ? 'Tableau de bord' : 'Accueil';
    return Column(
      children: [
        PageHeader(
          title: title,
          actions: [
            IconButton(
              icon: const Icon(Icons.logout, size: 20),
              tooltip: 'Déconnexion',
              onPressed: () async {
                await _auth.logout();
                if (mounted) {
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/login',
                    (route) => false,
                  );
                }
              },
            ),
          ],
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (role == UserRole.admin)
                  _adminBody()
                else if (role == UserRole.agent)
                  _agentBody()
                else
                  _studentBody(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _studentBody() {
    final mine = _requests;
    final pending = _countWhere(_isPending);
    final approved = _countWhere((r) => r.status == RequestStatus.approved);
    final rejected = _countWhere((r) => r.status == RequestStatus.rejected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HelloHeader(
          greeting:
              'Bonjour, ${_auth.currentUser?.fullName ?? _auth.currentUser?.username ?? ''}',
          subtitle: 'Suivez vos démarches administratives.',
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'Total',
                value: mine.length,
                icon: Icons.folder_outlined,
                color: AppColors.blue,
              ),
            ),
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'En attente',
                value: pending,
                icon: Icons.schedule,
                color: AppColors.orange,
              ),
            ),
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'Validées',
                value: approved,
                icon: Icons.check_circle_outline,
                color: AppColors.ok,
              ),
            ),
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'Rejetées',
                value: rejected,
                icon: Icons.cancel_outlined,
                color: AppColors.ko,
              ),
            ),
          ],
        ),
        const _SectionTitle('Dernières demandes'),
        if (mine.isEmpty)
          const ListCard(
            children: [EmptyState(message: 'Aucune demande')],
          )
        else
          ListCard(
            children: mine.take(3).map(_requestRow).toList(),
          ),
      ],
    );
  }

  Widget _agentBody() {
    final pending =
        _countWhere((r) => r.status == RequestStatus.submitted);
    final needsInfo =
        _countWhere((r) => r.status == RequestStatus.needsInfo);
    final approved = _countWhere((r) => r.status == RequestStatus.approved);
    final rejected = _countWhere((r) => r.status == RequestStatus.rejected);

    final upcoming = _requests.where(_isPending).take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HelloHeader(
          greeting:
              'Bonjour, ${_auth.currentUser?.fullName ?? _auth.currentUser?.username ?? ''}',
          subtitle: '$pending demande(s) attendent votre traitement.',
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'À traiter',
                value: pending,
                icon: Icons.inbox_outlined,
                color: AppColors.orange,
              ),
            ),
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'Pièces demandées',
                value: needsInfo,
                icon: Icons.attach_file,
                color: AppColors.orange,
              ),
            ),
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'Validées',
                value: approved,
                icon: Icons.check_circle_outline,
                color: AppColors.ok,
              ),
            ),
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'Rejetées',
                value: rejected,
                icon: Icons.cancel_outlined,
                color: AppColors.ko,
              ),
            ),
          ],
        ),
        const _SectionTitle('Prochaines demandes'),
        if (upcoming.isEmpty)
          const ListCard(
            children: [
              EmptyState(message: 'File vide : tout est traité.'),
            ],
          )
        else
          ListCard(
            children: upcoming.map(_requestRow).toList(),
          ),
      ],
    );
  }

  Widget _adminBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'Étudiants actifs',
                value: _userCount,
                icon: Icons.people_outline,
                color: AppColors.blue,
              ),
            ),
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'Demandes',
                value: _requests.length,
                icon: Icons.folder_outlined,
                color: AppColors.blue,
              ),
            ),
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'En attente',
                value: _countWhere(_isPending),
                icon: Icons.schedule,
                color: AppColors.orange,
              ),
            ),
            SizedBox(
              width: 160,
              child: StatCard(
                label: 'Traitées',
                value: _countWhere(_isDone),
                icon: Icons.check_circle_outline,
                color: AppColors.ok,
              ),
            ),
          ],
        ),
        const _SectionTitle('Répartition des demandes'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppDecorations.card(),
          child: Column(
            children: [
              _distributionRow('En attente', RequestStatus.submitted,
                  AppColors.orange),
              _distributionRow('En cours', RequestStatus.inReview,
                  AppColors.blue),
              _distributionRow('Infos requises', RequestStatus.needsInfo,
                  AppColors.orange),
              _distributionRow('Approuvées', RequestStatus.approved,
                  AppColors.ok),
              _distributionRow('Rejetées', RequestStatus.rejected,
                  AppColors.ko),
            ],
          ),
        ),
      ],
    );
  }

  Widget _distributionRow(
      String label, RequestStatus status, Color color) {
    final count = _countWhere((r) => r.status == status);
    final total = _requests.isEmpty ? 1 : _requests.length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(fontSize: 13)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: count / total,
                minHeight: 10,
                backgroundColor: const Color(0xFFEEF2F7),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 28,
            child: Text('$count',
                style: const TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _requestRow(AdminRequest r) {
    final showStudent = _auth.currentUser?.role != UserRole.student;
    return ListRow(
      icon: requestTypeIcon(r.requestType),
      title: requestTypeLabel(r.requestType),
      subtitle: [
        '#${r.id}',
        if (showStudent && r.username != null) r.username!,
        if (r.createdAt != null) _shortDate(r.createdAt!),
      ].join(' • '),
      trailing: StatusBadge(status: r.status),
      onTap: () => _openDetails(r.id),
    );
  }

  void _openDetails(int requestId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RequestDetailsScreen(requestId: requestId),
      ),
    ).then((_) => _load());
  }

  String _shortDate(DateTime date) {
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}';
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
      ),
    );
  }
}
