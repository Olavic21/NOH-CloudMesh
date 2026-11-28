import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Taille maximale d'une pièce : 512 Ko, comme côté serveur.
const maxAttachmentBytes = 512 * 1024;

class PickedFile {
  const PickedFile({
    required this.name,
    required this.contentType,
    required this.bytes,
  });

  final String name;
  final String contentType;
  final Uint8List bytes;
}

String? contentTypeFor(String fileName) {
  final extension = fileName.toLowerCase().split('.').last;
  return switch (extension) {
    'pdf' => 'application/pdf',
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    _ => null,
  };
}

/// Ouvre le sélecteur de fichiers. Les fichiers refusés (format ou taille) sont listés à part.
Future<({List<PickedFile> accepted, List<String> rejected})> pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
    allowMultiple: true,
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg'],
    withData: true,
  );

  final accepted = <PickedFile>[];
  final rejected = <String>[];
  if (result == null) {
    return (accepted: accepted, rejected: rejected);
  }

  for (final file in result.files) {
    final bytes = file.bytes;
    final contentType = contentTypeFor(file.name);
    if (bytes == null ||
        bytes.isEmpty ||
        bytes.length > maxAttachmentBytes ||
        contentType == null) {
      rejected.add(file.name);
      continue;
    }
    accepted.add(
      PickedFile(name: file.name, contentType: contentType, bytes: bytes),
    );
  }
  return (accepted: accepted, rejected: rejected);
}