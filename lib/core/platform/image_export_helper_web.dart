import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Copie (en PNG via ClipboardItem) ou téléchargement d'une photo data URL sur Web.
class ImageExportHelper {
  ImageExportHelper._();

  static Future<web.Blob?> _dataUrlToBlob(String dataUrl) async {
    try {
      final resp = await web.window.fetch(dataUrl.toJS).toDart;
      if (!resp.ok) return null;
      return await resp.blob().toDart;
    } catch (_) {
      return null;
    }
  }

  /// Convertit la data URL en PNG blob (format requis par `ClipboardItem`) et copie.
  static Future<bool> copyImageToClipboard(String dataUrl) async {
    try {
      if (!web.window.isSecureContext) return false;
      final img = web.HTMLImageElement()..src = dataUrl;
      await img.decode().toDart;
      final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement;
      canvas.width = img.naturalWidth > 0 ? img.naturalWidth : 800;
      canvas.height = img.naturalHeight > 0 ? img.naturalHeight : 800;
      final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
      if (ctx == null) return false;
      ctx.drawImage(img, 0, 0);

      final pngDataUrl = canvas.toDataURL('image/png');
      final pngBlob = await _dataUrlToBlob(pngDataUrl);
      if (pngBlob == null) return false;

      final clipboard = web.window.navigator.clipboard;
      final itemInit = JSObject();
      itemInit['image/png'] = pngBlob;
      final item = web.ClipboardItem(itemInit);
      final items = <web.ClipboardItem>[item].toJS;
      await clipboard.callMethod<JSPromise>('write'.toJS, items).toDart;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Déclenche le téléchargement direct de l'image (fonctionne aussi en HTTP local et mobile).
  static Future<bool> downloadImage(
    String dataUrl, {
    String filename = 'smartpanier-photo.jpg',
  }) async {
    try {
      final a = web.document.createElement('a') as web.HTMLAnchorElement;
      a.href = dataUrl;
      a.download = filename;
      a.style.display = 'none';
      web.document.body?.appendChild(a);
      a.click();
      a.remove();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Sur Web, les navigateurs ne permettent pas de copier texte + image simultanément.
  static Future<bool> shareImageWithPrompt(
    String dataUrl, {
    required String prompt,
    String filename = 'smartpanier-photo.jpg',
  }) async =>
      false;
}
