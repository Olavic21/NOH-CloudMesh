import 'package:flutter/material.dart';

import 'package:client/core/api.dart';
import 'package:client/core/attachment_file.dart';
import 'package:client/core/models.dart';
import 'package:client/core/protocol_client.dart';
import 'package:client/ui/app_theme.dart';
import 'package:client/ui/widgets.dart';

/// Formulaire de création : type, motif, pièces jointes, puis envoi.
class NewRequestView extends StatefulWidget {
  const NewRequestView({
    super.key,
    required this.api,
    required this.session,
    required this.onCreated,
  });

  final NohApi api;
  final Session session;
  final ValueChanged<int> onCreated;

  @override
  State<NewRequestView> createState() => _NewRequestViewState();
}

class _NewRequestViewState extends State<NewRequestView> {
  static const _minMotif = 10;
  static const _maxMotif = 500;

  RequestType? _type;
  final _motif = TextEditingController();
  final _pieces = <PickedFile>[];
  bool _envoi = false;
  String? _erreurType;
  String? _erreurMotif;

  @override
  void initState() {
    super.initState();
    _motif.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  Future<void> _ajouterPieces() async {
    final messenger = ScaffoldMessenger.of(context);
    final resultat = await pickFiles();
    if (!mounted) return;

    setState(() => _pieces.addAll(resultat.accepted));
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
  }

  Future<void> _envoyer() async {
    final messenger = ScaffoldMessenger.of(context);
    final motif = _motif.text.trim();

    setState(() {
      _erreurType = _type == null ? 'Choisissez un type de demande.' : null;
      _erreurMotif = motif.length < _minMotif
          ? 'Décrivez votre demande en $_minMotif caractères au minimum.'
          : null;
    });
    if (_erreurType != null || _erreurMotif != null) {
      return;
    }

    setState(() => _envoi = true);
    try {
      final id = await widget.api.createRequest(
        widget.session.token,
        requestType: _type!.code,
        description: motif,
      );

      var piecesEchouees = 0;
      for (final piece in _pieces) {
        try {
          await widget.api.attach(
            widget.session.token,
            requestId: id,
            fileName: piece.name,
            contentType: piece.contentType,
            bytes: piece.bytes,
          );
        } on ApiException {
          piecesEchouees++;
        }
      }

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            piecesEchouees == 0
                ? 'Demande envoyée.'
                : 'Demande envoyée, mais $piecesEchouees pièce(s) '
                    'n\'ont pas pu être transmises.',
          ),
        ),
      );
      _reinitialiser();
      widget.onCreated(id);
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

  void _reinitialiser() {
    setState(() {
      _type = null;
      _motif.clear();
      _pieces.clear();
      _erreurType = null;
      _erreurMotif = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Type de demande',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final type in requestTypes)
              _TypeCard(
                type: type,
                selected: _type == type,
                onTap: () => setState(() {
                  _type = type;
                  _erreurType = null;
                }),
              ),
          ],
        ),
        if (_erreurType != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _erreurType!,
              style: const TextStyle(color: NohColors.ko),
            ),
          ),
        const SizedBox(height: 20),
        TextField(
          controller: _motif,
          maxLines: 4,
          maxLength: _maxMotif,
          decoration: InputDecoration(
            labelText: 'Motif de la demande',
            hintText: 'Précisez l\'objet de votre demande',
            border: const OutlineInputBorder(),
            errorText: _erreurMotif,
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Pièces jointes',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'PDF, PNG ou JPEG, 512 Ko maximum par fichier.',
          style: TextStyle(color: NohColors.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _envoi ? null : _ajouterPieces,
          icon: const Icon(Icons.attach_file),
          label: const Text('Ajouter des fichiers'),
        ),
        if (_pieces.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final piece in _pieces)
                InputChip(
                  label: Text(piece.name),
                  onDeleted: () => setState(() => _pieces.remove(piece)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _envoi ? null : _envoyer,
          child: _envoi
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Envoyer la demande'),
        ),
      ],
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final RequestType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selected ? NohColors.blue : NohColors.line,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  iconForType(type.code),
                  color: selected ? NohColors.blue : NohColors.muted,
                ),
                const SizedBox(height: 8),
                Text(
                  type.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}