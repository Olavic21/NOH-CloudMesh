/// Écran de soumission d'une nouvelle demande administrative.
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';
import '../widgets/request_widgets.dart';
import '../widgets/ui_kit.dart';

/// Formulaire de création d'une demande (style maquette :
/// grille de types, motif, zone de dépôt multi-fichiers).
///
/// [embedded] indique que l'écran est affiché comme onglet dans le
/// shell de navigation : en cas de succès, le formulaire est réinitialisé
/// au lieu de fermer l'écran.
class NewRequestScreen extends StatefulWidget {
  const NewRequestScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends State<NewRequestScreen> {
  final AuthService _auth = AuthService.instance;
  final TextEditingController _descriptionController =
      TextEditingController();

  List<Map<String, dynamic>> _services = [];
  RequestType _requestType = RequestType.attestationScolarite;
  int? _selectedServiceId;
  final List<PlatformFile> _selectedFiles = [];
  bool _isLoading = false;
  bool _isPickingFile = false;
  String? _errorMessage;

  static const int _maxFileSize = 5 * 1024 * 1024;
  static const Map<String, String> _mimeByExtension = {
    'pdf': 'application/pdf',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
  };

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadServices() async {
    try {
      final services = await _auth.getServices();
      if (!mounted) return;
      // Ne proposer que les services actifs à l'étudiant
      final active = services
          .where((s) => s['is_active'] != false)
          .toList();
      setState(() {
        _services = active;
        if (services.isNotEmpty) {
          _selectedServiceId = services.first['id'] as int;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Erreur de chargement des services: $e');
    }
  }

  Future<void> _pickFiles() async {
    setState(() {
      _isPickingFile = true;
      _errorMessage = null;
    });

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (!mounted) return;
      if (files.isEmpty) {
        setState(() => _isPickingFile = false);
        return;
      }

      for (final file in files) {
        final ext = file.extension?.toLowerCase();
        if (ext == null || !_mimeByExtension.containsKey(ext)) {
          setState(() {
            _errorMessage =
                'Format non accepté pour ${file.name} (PDF, JPG, PNG uniquement)';
          });
          continue;
        }
        final size = await file.length();
        if (size != null && size > _maxFileSize) {
          setState(() {
            _errorMessage = '${file.name} dépasse 5 Mo';
          });
          continue;
        }
        if (!_selectedFiles.any((f) => f.name == file.name)) {
          _selectedFiles.add(file);
        }
      }

      setState(() => _isPickingFile = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Erreur lors de la sélection: $e';
        _isPickingFile = false;
      });
    }
  }

  Future<void> _submit() async {
    final description = _descriptionController.text.trim();

    if (_selectedServiceId == null) {
      setState(() => _errorMessage = 'Veuillez choisir un service');
      return;
    }
    if (description.length < 10) {
      setState(() =>
          _errorMessage = 'Décrivez votre demande en 10 caractères minimum.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final request = await _auth.submitRequest(
        requestType: _requestType,
        description: description,
        serviceId: _selectedServiceId!,
      );

      if (request == null) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _errorMessage = 'Échec de la soumission de la demande';
        });
        return;
      }

      // Upload des pièces jointes
      var uploadFailed = false;
      for (final file in _selectedFiles) {
        try {
          final ext = file.extension?.toLowerCase() ?? '';
          final bytes = await file.readAsBytes();
          final uploaded = await _auth.uploadAttachment(
            requestId: request.id,
            fileName: file.name,
            mimeType: _mimeByExtension[ext] ?? 'application/octet-stream',
            bytes: bytes,
          );
          if (uploaded == null) uploadFailed = true;
        } catch (_) {
          uploadFailed = true;
        }
      }

      if (!mounted) return;

      if (widget.embedded) {
        // Mode onglet : réinitialiser le formulaire et notifier
        _descriptionController.clear();
        setState(() {
          _requestType = RequestType.attestationScolarite;
          _selectedServiceId = _services.isNotEmpty
              ? _services.first['id'] as int
              : null;
          _selectedFiles.clear();
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(uploadFailed
                ? 'Demande envoyée, mais une pièce jointe a échoué'
                : 'Demande envoyée avec succès'),
          ),
        );
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Erreur: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          PageHeader(
            title: widget.embedded ? 'Nouvelle' : 'Nouvelle demande',
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: _buildForm(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Type de demande — grille de cartes
        const _FieldLabel('Type de demande'),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width > 560 ? 2 : 1,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 3.2,
          children: RequestType.values.map((type) {
            return TypeCard(
              icon: requestTypeIcon(type),
              label: requestTypeLabel(type),
              service: _serviceNameFor(type),
              selected: _requestType == type,
              onTap: _isLoading
                  ? () {}
                  : () => setState(() => _requestType = type),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),

        // Service destinataire
        const _FieldLabel('Service destinataire'),
        DropdownButtonFormField<int>(
          initialValue: _selectedServiceId,
          decoration: const InputDecoration(
            hintText: 'Choisir un service',
          ),
          items: _services
              .map(
                (service) => DropdownMenuItem(
                  value: service['id'] as int,
                  child: Text(service['name'] as String),
                ),
              )
              .toList(),
          onChanged: _isLoading
              ? null
              : (value) => setState(() => _selectedServiceId = value),
        ),
        const SizedBox(height: 14),

        // Motif
        const _FieldLabel('Motif de la demande'),
        TextField(
          controller: _descriptionController,
          maxLines: 4,
          enabled: !_isLoading,
          decoration: const InputDecoration(
            hintText: 'Précisez l’objet de votre demande…',
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 6),
          Text(
            _errorMessage!,
            style: const TextStyle(color: AppColors.ko, fontSize: 12.5),
          ),
        ],
        const SizedBox(height: 14),

        // Pièces jointes
        const _FieldLabel('Pièces jointes'),
        DropZone(
          onTap: (_isLoading || _isPickingFile) ? () {} : _pickFiles,
          child: _isPickingFile
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.upload_file, color: AppColors.blue, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Ajouter des fichiers (PDF, JPG, PNG — 5 Mo max)',
                      style: TextStyle(
                        color: AppColors.blue,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
        ),
        if (_selectedFiles.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _selectedFiles.length; i++)
                  FileChip(
                    name: _selectedFiles[i].name,
                    onRemove: _isLoading
                        ? null
                        : () => setState(() => _selectedFiles.removeAt(i)),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 20),

        // Bouton envoyer
        FilledButton.icon(
          onPressed: _isLoading ? null : _submit,
          icon: _isLoading
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.send, size: 18),
          label: Text(_isLoading ? 'Envoi…' : 'Envoyer la demande'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 13),
            textStyle: const TextStyle(fontSize: 15),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  /// Service habituellement associé au type de demande (affiché
  /// sous chaque carte, comme dans la maquette).
  String _serviceNameFor(RequestType type) {
    return switch (type) {
      RequestType.attestationScolarite => 'Scolarité',
      RequestType.certificatScolarite => 'Scolarité',
      RequestType.releveNotes => 'Scolarité',
      RequestType.reclamationAdministrative => 'RH',
    };
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
          color: AppColors.text,
        ),
      ),
    );
  }
}
