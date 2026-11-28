import 'package:flutter/material.dart';

import 'package:client/core/api.dart';
import 'package:client/core/models.dart';
import 'package:client/ui/app_theme.dart';
import 'package:client/ui/widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.api,
    required this.session,
    required this.onOpen,
    required this.onNew,
  });

  final NohApi api;
  final Session session;
  final ValueChanged<RequestItem> onOpen;
  final VoidCallback onNew;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<RequestItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _charger();
  }

  Future<List<RequestItem>> _charger() =>
      widget.api.myRequests(widget.session.token);

  Future<void> _rafraichir() async {
    final suivant = _charger();
    setState(() => _future = suivant);
    await suivant.catchError((_) => <RequestItem>[]);
  }

  @override
  Widget build(BuildContext context) {
    final prenom = widget.session.user.displayName.split(' ').first;

    return RefreshIndicator(
      onRefresh: _rafraichir,
      child: FutureBuilder<List<RequestItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErreurChargement(
              erreur: snapshot.error,
              onReessayer: _rafraichir,
            );
          }

          final items = snapshot.requireData;
          final enAttente = items
              .where((i) => statusGroupOf(i.status) == StatusGroup.pending ||
                  statusGroupOf(i.status) == StatusGroup.info)
              .length;
          final validees = items
              .where((i) => statusGroupOf(i.status) == StatusGroup.approved)
              .length;
          final rejetees = items
              .where((i) => statusGroupOf(i.status) == StatusGroup.rejected)
              .length;
          final recentes = items.take(3).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Bonjour, $prenom',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Suivez vos démarches administratives.',
                style: TextStyle(color: NohColors.muted),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _StatCard(
                    label: 'Total',
                    valeur: items.length,
                    couleur: NohColors.blue,
                    icone: Icons.folder_outlined,
                  ),
                  _StatCard(
                    label: 'En attente',
                    valeur: enAttente,
                    couleur: NohColors.warn,
                    icone: Icons.schedule,
                  ),
                  _StatCard(
                    label: 'Validées',
                    valeur: validees,
                    couleur: NohColors.ok,
                    icone: Icons.check_circle_outline,
                  ),
                  _StatCard(
                    label: 'Rejetées',
                    valeur: rejetees,
                    couleur: NohColors.ko,
                    icone: Icons.cancel_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: widget.onNew,
                icon: const Icon(Icons.add),
                label: const Text('Nouvelle demande'),
              ),
              const SizedBox(height: 20),
              const Text(
                'Dernières demandes',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Card(
                child: recentes.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('Aucune demande pour l\'instant.'),
                      )
                    : Column(
                        children: [
                          for (final item in recentes)
                            RequestTile(
                              item: item,
                              onTap: () => widget.onOpen(item),
                            ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.valeur,
    required this.couleur,
    required this.icone,
  });

  final String label;
  final int valeur;
  final Color couleur;
  final IconData icone;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icone, color: couleur),
              const SizedBox(height: 8),
              Text(
                '$valeur',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                label,
                style: const TextStyle(color: NohColors.muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}