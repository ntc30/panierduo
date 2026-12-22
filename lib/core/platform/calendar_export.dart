import 'package:url_launcher/url_launcher.dart';

import '../../data/models/shopping_list.dart';
import '../../data/models/shopping_list_item.dart';
import '../constants/app_units.dart';
import 'calendar_export_stub.dart'
    if (dart.library.js_interop) 'calendar_export_web.dart'
    if (dart.library.io) 'calendar_export_io.dart' as impl;

/// Export d'une liste de courses planifiée vers Google Agenda ou Apple Calendar (.ics).
class CalendarExportService {
  CalendarExportService._();

  static String _yyyymmdd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';

  static String? _rrule(ListRecurrence recurrence) {
    switch (recurrence) {
      case ListRecurrence.none:
        return null;
      case ListRecurrence.daily:
        return 'FREQ=DAILY';
      case ListRecurrence.weekly:
        return 'FREQ=WEEKLY';
      case ListRecurrence.biweekly:
        return 'FREQ=WEEKLY;INTERVAL=2';
      case ListRecurrence.monthly:
        return 'FREQ=MONTHLY';
    }
  }

  static String _buildDetails(List<ShoppingListItem> items) {
    final active = items.where((i) => !i.isChecked && i.isApproved).toList();
    if (active.isEmpty) {
      return 'Liste SmartPanier (aucun article restant).';
    }
    final lines = active.take(30).map(
          (i) => '- ${i.name} (${AppUnits.formatQtyWithUnit(i.quantity, i.unit)})',
        );
    return lines.join('\n');
  }

  /// Ouvre Google Agenda pré-rempli avec titre, date, récurrence et articles.
  static Future<bool> openGoogleCalendar({
    required ShoppingList list,
    required List<ShoppingListItem> items,
  }) async {
    final start = list.scheduledDate ?? DateTime.now();
    final end = start.add(const Duration(days: 1));
    final rrule = _rrule(list.recurrence);

    final params = <String, String>{
      'action': 'TEMPLATE',
      'text': 'Courses : ${list.name}',
      'dates': '${_yyyymmdd(start)}/${_yyyymmdd(end)}',
      'details': _buildDetails(items),
      if (rrule != null) 'recur': 'RRULE:$rrule',
    };

    final uri = Uri.https('calendar.google.com', '/calendar/render', params);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Génère un fichier `.ics` standard (compatible Apple Calendar, Outlook, Android).
  static String buildIcsContent({
    required ShoppingList list,
    required List<ShoppingListItem> items,
  }) {
    final start = list.scheduledDate ?? DateTime.now();
    final end = start.add(const Duration(days: 1));
    final rrule = _rrule(list.recurrence);
    final escapedDetails = _buildDetails(items)
        .replaceAll('\\', '\\\\')
        .replaceAll(',', '\\,')
        .replaceAll(';', '\\;')
        .replaceAll('\n', '\\n');
    final escapedTitle = 'Courses : ${list.name}'
        .replaceAll('\\', '\\\\')
        .replaceAll(',', '\\,')
        .replaceAll(';', '\\;');

    final buffer = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//SmartPanier//Courses//FR')
      ..writeln('CALSCALE:GREGORIAN')
      ..writeln('BEGIN:VEVENT')
      ..writeln('UID:${list.id}@panierduo.app')
      ..writeln('DTSTAMP:${_yyyymmdd(DateTime.now().toUtc())}T090000Z')
      ..writeln('DTSTART;VALUE=DATE:${_yyyymmdd(start)}')
      ..writeln('DTEND;VALUE=DATE:${_yyyymmdd(end)}')
      ..writeln('SUMMARY:$escapedTitle')
      ..writeln('DESCRIPTION:$escapedDetails');
    if (rrule != null) {
      buffer.writeln('RRULE:$rrule');
    }
    buffer
      ..writeln('END:VEVENT')
      ..writeln('END:VCALENDAR');
    return buffer.toString();
  }

  /// Exporte vers Apple Calendar / fichier `.ics`.
  /// Sur Web (iOS Safari / Chrome), télécharge/ouvre directement le `.ics`.
  /// Sur mobile natif, ouvre un data-URI ou renvoie `false` pour proposer un fallback.
  static Future<bool> exportAppleIcs({
    required ShoppingList list,
    required List<ShoppingListItem> items,
  }) async {
    final content = buildIcsContent(list: list, items: items);
    final safeName = list.name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final fileName = 'courses_${safeName.isEmpty ? 'smartpanier' : safeName}.ics';
    return impl.downloadIcsFile(fileName, content);
  }
}
