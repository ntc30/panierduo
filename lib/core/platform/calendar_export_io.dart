import 'package:url_launcher/url_launcher.dart';

Future<bool> downloadIcsFile(String fileName, String content) async {
  try {
    final uri = Uri.dataFromString(
      content,
      mimeType: 'text/calendar',
      parameters: const {'charset': 'utf-8'},
    );
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
