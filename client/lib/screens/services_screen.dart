/// Écran « Services » pour l'administrateur (maquette : services).
library;

import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/ui_kit.dart';

/// Cartes des services avec nombre d'agents et de demandes.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  final AuthService _auth = AuthService.instance;

  List<Map<String, dynamic>> _services = [];
  List<User> _users = [];
  List<AdminRequest> _requests = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait([
        _auth.getServices(),
        _auth.listUsers(),
        _auth.getServiceRequests(),
      ]);
      if (!mounted) return;
      setState(() {
        _services = results[0] as List<Map<String, dynamic>>;
        _users = results[1] as List<User>;
        _requests = results[2] as List<AdminRequest>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Erreur: $e';
        _isLoading = false;
      });
    }
  }

  int _agentCount(int serviceId) =>
      _users.where((u) => u.role == UserRole.agent && u.serviceId == serviceId).length;

  int _requestCount(int serviceId) =>
      _requests.where((r) => r.serviceId == serviceId).length;

  Future<void> _toggleService(Map<String, dynamic> service) async {
    final id = service['id'] as int;
    final currentlyActive = service['is_active'] != false;
    final success = await _auth.updateService(
      serviceId: id,
      isActive: !currentlyActive,
    );
    if (!mounted) return;
    if (success) {
      setState(() {
        service['is_active'] = !currentlyActive;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            currentlyActive
                ? 'Service désactivé'
                : 'Service activé',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const PageHeader(title: 'Services'),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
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
    if (_services.isEmpty) {
      return const EmptyState(message: 'Aucun service');
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _services.length,
        itemBuilder: (context, index) {
          final service = _services[index];
          final id = service['id'] as int;
          final agents = _agentCount(id);
          final demands = _requestCount(id);

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: AppDecorations.card(),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.iconBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(Icons.business_outlined,
                      color: AppColors.blue, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        service['name'] as String,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.text,
                        ),
                      ),
                      Text(
                        service['description'] as String? ?? '',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$agents agent(s) – $demands demande(s)',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 2),
                            decoration: BoxDecoration(
                              color: (service['is_active'] != false
                                      ? AppColors.ok
                                      : AppColors.ko)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              service['is_active'] != false
                                  ? 'Actif'
                                  : 'Désactivé',
                              style: TextStyle(
                                color: service['is_active'] != false
                                    ? AppColors.ok
                                    : AppColors.ko,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Switch(
                            value: service['is_active'] != false,
                            activeThumbColor: AppColors.ok,
                            onChanged: (_) => _toggleService(service),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
