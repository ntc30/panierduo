import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Export / partage natif Android & iOS d'une photo data URL (+ prompt IA).
class ImageExportHelper {
  ImageExportHelper._();

  static ({Uint8List bytes, String mime, String ext})? _decodeDataUrl(
    String dataUrl,
  ) {
    final clean = dataUrl.trim();
    if (!clean.startsWith('data:')) return null;
    final commaIdx = clean.indexOf(',');
    if (commaIdx <= 0) return null;
    final header = clean.substring(5, commaIdx);
    final payload = clean.substring(commaIdx + 1);
    final isBase64 = header.contains(';base64');
    final mime = header.split(';').first.trim().isEmpty
        ? 'image/jpeg'
        : header.split(';').first.trim();
    final ext = mime.contains('png')
        ? 'png'
        : (mime.contains('webp') ? 'webp' : 'jpg');
    final bytes = isBase64
        ? base64Decode(payload.replaceAll(RegExp(r'\s+'), ''))
        : Uint8List.fromList(utf8.encode(Uri.decodeComponent(payload)));
    return (bytes: bytes, mime: mime, ext: ext);
  }

  static Future<File?> _writeTempFile(String dataUrl, String filename) async {
    final decoded = _decodeDataUrl(dataUrl);
    if (decoded == null || decoded.bytes.isEmpty) return null;
    final dir = await getTemporaryDirectory();
    final safeName = filename.endsWith('.${decoded.ext}')
        ? filename
        : '${filename.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '')}.${decoded.ext}';
    final file = File('${dir.path}/$safeName');
    await file.writeAsBytes(decoded.bytes, flush: true);
    return file;
  }

  /// Sur mobile, la copie directe d'image dans le presse-papiers n'est pas
  /// universellement supportée par les claviers/apps — on privilégie le partage natif.
  static Future<bool> copyImageToClipboard(String dataUrl) async => false;

  /// Ouvre la feuille de partage native Android/iOS pour enregistrer ou envoyer l'image.
  static Future<bool> downloadImage(
    String dataUrl, {
    String filename = 'smartpanier-photo.jpg',
  }) async {
    try {
      final decoded = _decodeDataUrl(dataUrl);
      if (decoded == null) return false;
      final file = await _writeTempFile(dataUrl, filename);
      if (file == null) return false;
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType: decoded.mime,
              name: file.uri.pathSegments.last,
            ),
          ],
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Partage EN MÊME TEMPS la photo ET le prompt IA complet vers ChatGPT / Gemini / Claude.
  /// Copie aussi le prompt dans le presse-papiers en filet de sécurité.
  static Future<bool> shareImageWithPrompt(
    String dataUrl, {
    required String prompt,
    String filename = 'smartpanier-photo.jpg',
  }) async {
    try {
      // Filet de sécurité : certaines apps (ex. certains chatbots) n'importent que l'image.
      await Clipboard.setData(ClipboardData(text: prompt));
      final decoded = _decodeDataUrl(dataUrl);
      if (decoded == null) return false;
      final file = await _writeTempFile(dataUrl, filename);
      if (file == null) return false;
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              file.path,
              mimeType: decoded.mime,
              name: file.uri.pathSegments.last,
            ),
          ],
          text: prompt,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
