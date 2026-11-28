import 'package:flutter/material.dart';
import 'package:client/core/attachment_file.dart';
import 'package:client/core/api.dart';
import 'package:client/core/format.dart';
import 'package:client/core/models.dart';
import 'package:client/core/protocol_client.dart';
import 'package:client/ui/app_theme.dart';
import 'package:client/ui/widgets.dart';

class RequestDetailScreen extends StatefulWidget {
  const RequestDetailScreen({
    super.key,
    required this.api,
    required this.session,
    required this.requestId,
  });

  final NohApi api;
  final Session session;
  final int requestId;

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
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

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  late Future<_Detail> _future;
  final _reponse = TextEditingController();
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    _future = _charger();
  }

  @override
  void dispose() {
    _reponse.dispose();
    super.dispose();
  }

  Future<_Detail> _charger() async {
    final token = widget.session.token;
    final item = await widget.api.getRequest(token, widget.requestId);
    final history = await widget.api.history(token, widget.requestId);
    final attachments = await widget.api.attachments(token, widget.requestId);
    return _Detail(item: item, history: history, attachments: attachments);
  }

  void _recharger() => setState(() => _future = _charger());

  Future<void> _repondre() async {
    final messenger = ScaffoldMessenger.of(context);
    final texte = _reponse.text.trim();
    if (texte.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Saisissez votre réponse.')),
      );
      return;
    }

    setState(() => _envoi = true);
    try {
      await widget.api.respond(widget.session.token, widget.requestId, texte);
      if (!mounted) return;
      _reponse.clear();
      messenger.showSnackBar(
        const SnackBar(content: Text('Réponse envoyée.')),
      );
      _recharger();
    } on ApiException catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _envoi = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Détail de la demande')),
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
                if (detail.item.status == 'NEEDS_INFO') ...[
                  _formulaireReponse(),
                  const SizedBox(height: 12),
                ],
                _pieces(detail.item, detail.attachments),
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
            _ligne('Service', serviceLabel(item.service)),
            _ligne('Déposée le', formatDateTime(item.createdAt)),
            const SizedBox(height: 8),
            Text(item.description),
          ],
        ),
      ),
    );
  }

  Widget _ligne(String libelle, String valeur) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              libelle,
              style: const TextStyle(color: NohColors.muted),
            ),
          ),
          Expanded(child: Text(valeur)),
        ],
      ),
    );
  }

  Widget _formulaireReponse() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Un complément est demandé',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reponse,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Précisez votre réponse',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _envoi ? null : _repondre,
              child: const Text('Envoyer la réponse'),
            ),
          ],
        ),
      ),
    );
  }

   Widget _pieces(RequestItem item, List<Attachment> pieces) {
    final ouverte = item.status == 'SUBMITTED' ||
        item.status == 'IN_REVIEW' ||
        item.status == 'NEEDS_INFO';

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
                ),
            if (ouverte) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _envoi ? null : _ajouterPiece,
                icon: const Icon(Icons.upload_file),
                label: const Text('Ajouter une pièce'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _ajouterPiece() async {
    final messenger = ScaffoldMessenger.of(context);
    final resultat = await pickFiles();
    if (!mounted) return;

    if (resultat.rejected.isNotEmpty) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Fichiers ignorés (format ou taille) : '
            '${resultat.rejected.join(', ')}',
          ),
        ),
      );
    }
    if (resultat.accepted.isEmpty) return;

    setState(() => _envoi = true);
    try {
      for (final piece in resultat.accepted) {
        await widget.api.attach(
          widget.session.token,
          requestId: widget.requestId,
          fileName: piece.name,
          contentType: piece.contentType,
          bytes: piece.bytes,
        );
      }
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Pièce(s) ajoutée(s).')),
      );
      _recharger();
    } on ApiException catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _envoi = false);
      }
    }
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