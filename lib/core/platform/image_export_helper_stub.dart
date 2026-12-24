/// Export / copie d'image pour les demandes IA avec photo (ticket / recette).
class ImageExportHelper {
  ImageExportHelper._();

  static Future<bool> copyImageToClipboard(String dataUrl) async => false;

  static Future<bool> downloadImage(String dataUrl, {String filename = 'smartpanier-photo.jpg'}) async =>
      false;
}
