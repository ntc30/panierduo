import 'dart:convert';

import 'package:image_picker/image_picker.dart';

/// Sélecteur de photo multi-plateforme (Web, Android, iOS).
/// Redimensionne & compresse l'image en JPEG data URL pour fonctionner aussi hors-ligne.
class ItemPhotoPicker {
  ItemPhotoPicker._();

  static final ImagePicker _picker = ImagePicker();

  static Future<String?> pickAsDataUrl(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 640,
        maxHeight: 640,
        imageQuality: 62,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      final b64 = base64Encode(bytes);
      final mime = file.mimeType?.isNotEmpty == true ? file.mimeType! : 'image/jpeg';
      return 'data:$mime;base64,$b64';
    } catch (_) {
      return null;
    }
  }
}
