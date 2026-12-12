/// Écran de soumission d'une nouvelle demande administrative.
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:noh_common/models.dart';
import '../services/auth_service.dart';

/// Formulaire de création d'une demande.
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
  PlatformFile? _selectedFile;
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
      setState(() {
        _services = services;
        if (services.isNotEmpty) {
          _selectedServiceId = services.first['id'] as int;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Erreur de chargement des services: $e');
    }
  }

  Future<void> _pickFile() async {
    setState(() {
      _isPickingFile = true;
      _errorMessage = null;
    });

    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (!mounted) return;

      if (file == null) {
        setState(() => _isPickingFile = false);
        return;
      }

      final ext = file.extension?.toLowerCase();
      final mime = ext != null ? _mimeByExtension[ext] : null;

      if (mime == null) {
        setState(() {
          _errorMessage = 'Format non accepté (PDF, JPG, PNG uniquement)';
          _isPickingFile = false;
        });
        return;
      }

      final size = await file.length();
      if (!mounted) return;

      if (size != null && size > _maxFileSize) {
        setState(() {
          _errorMessage = 'Fichier trop volumineux (max 5 Mo)';
          _isPickingFile = false;
        });
        return;
      }

      setState(() {
        _selectedFile = file;
        _isPickingFile = false;
      });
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
    if (description.isEmpty) {
      setState(() => _errorMessage = 'Veuillez décrire votre demande');
      return;
    }
    if (_selectedFile != null) {
      try {
        await _selectedFile!.readAsBytes();
      } catch (_) {
        if (!mounted) return;
        setState(() => _errorMessage = 'Impossible de lire le fichier sélectionné');
        return;
      }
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

      // Upload de la pièce jointe si présente
      if (_selectedFile != null) {
        final file = _selectedFile!;
        final ext = file.extension?.toLowerCase() ?? '';
        final bytes = await file.readAsBytes();
        final uploaded = await _auth.uploadAttachment(
          requestId: request.id,
          fileName: file.name,
          mimeType: _mimeByExtension[ext] ?? 'application/octet-stream',
          bytes: bytes,
        );

        if (uploaded == null) {
          if (!mounted) return;
          setState(() {
            _isLoading = false;
            _errorMessage =
                'Demande créée mais l\'upload de la pièce jointe a échoué';
          });
          return;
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
          _selectedFile = null;
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Demande envoyée avec succès')),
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
      appBar: AppBar(title: const Text('Nouvelle demande')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Type de demande
              DropdownButtonFormField<RequestType>(
                initialValue: _requestType,
                decoration: const InputDecoration(
                  labelText: 'Type de demande',
                  border: OutlineInputBorder(),
                ),
                items: RequestType.values
                    .map(
                      (type) => DropdownMenuItem(
                        value: type,
                        child: Text(_requestTypeLabel(type)),
                      ),
                    )
                    .toList(),
                onChanged: _isLoading
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _requestType = value);
                        }
                      },
              ),
              const SizedBox(height: 16),

              // Service destinataire
              DropdownButtonFormField<int>(
                initialValue: _selectedServiceId,
                decoration: const InputDecoration(
                  labelText: 'Service destinataire',
                  border: OutlineInputBorder(),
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
              const SizedBox(height: 16),

              // Description
              TextField(
                controller: _descriptionController,
                maxLines: 5,
                enabled: !_isLoading,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Décrivez votre demande...',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),

              // Pièce jointe
              OutlinedButton.icon(
                onPressed: (_isLoading || _isPickingFile) ? null : _pickFile,
                icon: _isPickingFile
                    ? const SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.attach_file),
                label: Text(
                  _selectedFile?.name ?? 'Ajouter une pièce jointe (optionnel)',
                ),
              ),
              if (_selectedFile != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${((_selectedFile!.lengthSync() ?? 0) / 1024).toStringAsFixed(1)} Ko',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),

              // Erreur
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Bouton soumettre
              ElevatedButton(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[900],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text('Soumettre la demande',
                        style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _requestTypeLabel(RequestType type) {
    return switch (type) {
      RequestType.attestationScolarite => 'Attestation de scolarité',
      RequestType.certificatScolarite => 'Certificat de scolarité',
      RequestType.releveNotes => 'Relevé de notes',
      RequestType.reclamationAdministrative =>
        'Réclamation administrative',
    };
  }
}
