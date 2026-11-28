import 'dart:io';

import 'package:flutter/material.dart';

import 'package:client/core/api.dart';
import 'package:client/core/format.dart';
import 'package:client/core/models.dart';
import 'package:client/core/protocol_client.dart';
import 'package:client/ui/app_theme.dart';
import 'package:client/ui/widgets.dart';

const _motifsRejet = [
  'Dossier incomplet',
  'Pièces illisibles',
  'Demande hors délai',
  'Autre motif',
];

class AgentDetailScreen extends StatefulWidget {
  const AgentDetailScreen({
    super.key,
    required this.api,
    required this.session,
    required this.requestId,
  });

  final NohApi api;
  final Session session;
  final int requestId;

  @override
  State<AgentDetailScreen> createState() => _AgentDetailScreenState();
}

class _Detail {
  const _Detail({
    required this.item,
    required this.history,
    required this.attachments,
  });

  final RequestItem item;
  final List<HistoryEntry> history;
  final List<Attachment> attachments;
}

class _AgentDetailScreenState extends State<AgentDetailScreen> {
  late Future<_Detail> _future;
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    _future = _charger();
  }

  Future<_Detail> _charger() async {
    final token = widget.session.token;
    final item = await widget.api.getRequest(token, widget.requestId);
    final history = await widget.api.history(token, widget.requestId);
    final attachments = await widget.api.attachments(token, widget.requestId);
    return _Detail(item: item, history: history, attachments: attachments);
  }

  void _recharger() => setState(() => _future = _charger());

  /// Applique une décision. Une demande « En attente » passe d'abord par « En cours ».
  Future<void> _agir(
    RequestItem item,
    String cible, {
    String? commentaire,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final token = widget.session.token;

    setState(() => _envoi = true);
    try {
      if (item.status == 'SUBMITTED') {
        await widget.api.transitionRequest(token, item.id, 'IN_REVIEW');
      }
      await widget.api.transitionRequest(
        token,
        item.id,
        cible,
        comment: commentaire,
      );
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(_confirmation(cible))));
      }
    } on ApiException catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _envoi = false);
        _recharger();
      }
    }
  }

  String _confirmation(String cible) => switch (cible) {
        'APPROVED' => 'Demande validée.',
        'REJECTED' => 'Demande rejetée.',
        _ => 'Pièces demandées à l\'étudiant.',
      };

  Future<void> _valider(RequestItem item) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Valider la demande ?'),
        content: Text(
          '${item.reference}. L\'étudiant pourra consulter la décision.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: NohColors.ok),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    if (confirme == true) {
      await _agir(item, 'APPROVED');
    }
  }

  Future<void> _rejeter(RequestItem item) async {
    final commentaire = await _saisirMotif(
      titre: 'Rejeter la demande',
      bouton: 'Rejeter',
      couleur: NohColors.ko,
      libelleTexte: 'Précisions',
      choixMotifs: _motifsRejet,
    );
    if (commentaire != null) {
      await _agir(item, 'REJECTED', commentaire: commentaire);
    }
  }

  Future<void> _demanderPieces(RequestItem item) async {
    final commentaire = await _saisirMotif(
      titre: 'Demander des pièces',
      bouton: 'Demander',
      couleur: NohColors.blue,
      libelleTexte: 'Pièces à fournir',
    );
    if (commentaire != null) {
      await _agir(item, 'NEEDS_INFO', commentaire: commentaire);
    }
  }

  /// Dialogue de saisie : motif facultatif (choix) puis précisions d'au moins 5 caractères.
  Future<String?> _saisirMotif({
    required String titre,
    required String bouton,
    required Color couleur,
    required String libelleTexte,
    List<String>? choixMotifs,
  }) async {
    final texte = TextEditingController();
    var motif = choixMotifs?.first;

    final resultat = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, majLocale) => AlertDialog(
          title: Text(titre),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (choixMotifs != null) ...[
                  const Text(
                    'Motif',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final choix in choixMotifs)
                        ChoiceChip(
                          label: Text(choix),
                          selected: motif == choix,
                          onSelected: (_) => majLocale(() => motif = choix),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: texte,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: libelleTexte,
                    hintText: 'Au moins 5 caractères',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: couleur),
              onPressed: () {
                final precisions = texte.text.trim();
                if (precisions.length < 5) {
                  return;
                }
                final commentaire =
                    motif == null ? precisions : '$motif : $precisions';
                Navigator.pop(ctx, commentaire);
              },
              child: Text(bouton),
            ),
          ],
        ),
      ),
    );
    return resultat;
  }

  /// Télécharge la pièce dans le dossier temporaire et l'ouvre (Windows).
  Future<void> _ouvrirPiece(Attachment piece) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final octets =
          await widget.api.downloadAttachment(widget.session.token, piece.id);
      final fichier = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'noh_${piece.id}_${piece.fileName}',
      );
      await fichier.writeAsBytes(octets);

      if (Platform.isWindows) {
        await Process.run('explorer.exe', [fichier.path]);
      } else {
        messenger.showSnackBar(
          SnackBar(content: Text('Pièce enregistrée : ${fichier.path}')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Traitement de la demande')),
      body: FutureBuilder<_Detail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return ErreurChargement(
              erreur: snapshot.error,
              onReessayer: _recharger,
            );
          }

          final detail = snapshot.requireData;
          return RefreshIndicator(
            onRefresh: () async => _recharger(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _enTete(detail.item),
                const SizedBox(height: 12),
                _actions(detail.item),
                const SizedBox(height: 12),
                _pieces(detail.attachments),
                const SizedBox(height: 12),
                _chronologie(detail.history),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _enTete(RequestItem item) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    requestTypeLabel(item.requestType),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                StatusChip(status: item.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              item.reference,
              style: const TextStyle(color: NohColors.muted),
            ),
            const Divider(height: 24),
            if (item.student != null) Text('Étudiant : ${item.student}'),
            Text('Service : ${serviceLabel(item.service)}'),
            Text('Déposée le ${formatDateTime(item.createdAt)}'),
            const SizedBox(height: 8),
            Text(item.description),
          ],
        ),
      ),
    );
  }

  Widget _actions(RequestItem item) {
    final ouverte =
        item.status == 'SUBMITTED' || item.status == 'IN_REVIEW';

    final contenu = !ouverte
        ? Text(
            item.status == 'NEEDS_INFO'
                ? 'En attente de la réponse de l\'étudiant.'
                : 'Décision enregistrée.',
            style: const TextStyle(color: NohColors.muted),
          )
        : Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _envoi ? null : () => _valider(item),
                style: FilledButton.styleFrom(backgroundColor: NohColors.ok),
                icon: const Icon(Icons.check),
                label: const Text('Valider'),
              ),
              FilledButton.icon(
                onPressed: _envoi ? null : () => _rejeter(item),
                style: FilledButton.styleFrom(backgroundColor: NohColors.ko),
                icon: const Icon(Icons.close),
                label: const Text('Rejeter'),
              ),
              OutlinedButton.icon(
                onPressed: _envoi ? null : () => _demanderPieces(item),
                icon: const Icon(Icons.attach_file),
                label: const Text('Demander des pièces'),
              ),
            ],
          );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Décision',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            contenu,
          ],
        ),
      ),
    );
  }

  Widget _pieces(List<Attachment> pieces) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pièces jointes',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (pieces.isEmpty)
              const Text(
                'Aucune pièce jointe.',
                style: TextStyle(color: NohColors.muted),
              )
            else
              for (final piece in pieces)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.attach_file),
                  title: Text(piece.fileName),
                  subtitle: Text(formatSize(piece.sizeBytes)),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () => _ouvrirPiece(piece),
                ),
          ],
        ),
      ),
    );
  }

  Widget _chronologie(List<HistoryEntry> historique) {
    final ordre = historique.reversed.toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Chronologie',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final entree in ordre)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.circle, size: 10, color: NohColors.blue),
                title: Text(historyTitle(entree)),
                subtitle: Text(
                  [
                    formatDateTime(entree.createdAt),
                    if (entree.actor != null) 'par ${entree.actor}',
                    if (entree.comment != null) entree.comment!,
                  ].join('\n'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}