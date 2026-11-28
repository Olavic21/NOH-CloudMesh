import 'package:flutter/material.dart';

import 'package:client/core/api.dart';
import 'package:client/core/models.dart';
import 'package:client/ui/widgets.dart';

class RequestsScreen extends StatefulWidget {
  const RequestsScreen({
    super.key,
    required this.api,
    required this.session,
    required this.onOpen,
  });

  final NohApi api;
  final Session session;
  final ValueChanged<RequestItem> onOpen;

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  late Future<List<RequestItem>> _future;
  String _recherche = '';
  StatusGroup? _filtre;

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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Rechercher une demande',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (valeur) => setState(() => _recherche = valeur),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              ChoiceChip(
                label: const Text('Toutes'),
                selected: _filtre == null,
                onSelected: (_) => setState(() => _filtre = null),
              ),
              const SizedBox(width: 8),
              for (final groupe in StatusGroup.values) ...[
                ChoiceChip(
                  label: Text(groupLabel(groupe)),
                  selected: _filtre == groupe,
                  onSelected: (_) => setState(() => _filtre = groupe),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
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

                final recherche = _recherche.toLowerCase();
                final items = snapshot.requireData.where((i) {
                  final filtreOk =
                      _filtre == null || statusGroupOf(i.status) == _filtre;
                  final texte = '${requestTypeLabel(i.requestType)} '
                          '${i.reference}'
                      .toLowerCase();
                  return filtreOk && texte.contains(recherche);
                }).toList();

                if (items.isEmpty) {
                  return ListView(
                    children: const [
                      Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Aucune demande ne correspond. '
                          'Modifiez la recherche ou le filtre.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  );
                }

                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return RequestTile(
                      item: item,
                      onTap: () => widget.onOpen(item),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}