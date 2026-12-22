import 'package:courses_app/core/platform/pdf_export_service.dart';
import 'package:courses_app/data/models/category.dart';
import 'package:courses_app/data/models/shopping_list.dart';
import 'package:courses_app/data/models/shopping_list_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PdfExportService builds valid Model 3 PDF bytes', () async {
    final now = DateTime.now();
    final bytes = await PdfExportService.buildModel3Pdf(
      list: ShoppingList(
        id: 'list_test',
        ownerId: 'u1',
        visibility: ShoppingListVisibility.household,
        name: 'Courses de la semaine',
        scheduledDate: now,
        recurrence: ListRecurrence.weekly,
        createdAt: now,
      ),
      householdName: 'Maison',
      categories: const [
        ShoppingCategory(
          id: 'c1',
          name: 'Fruits & Légumes',
          iconName: 'eco',
          colorHex: '#22C55E',
          sortOrder: 0,
        ),
      ],
      items: [
        ShoppingListItem(
          id: 'i1',
          listId: 'list_test',
          name: 'Œufs bio',
          categoryId: 'c1',
          quantity: 2,
          unit: 'boîte',
          brand: 'Plein air',
          unitPrice: 4.2,
          note: 'Bien frais',
          addedByUserId: 'u1',
          createdAt: now,
        ),
      ],
    );

    expect(bytes.length, greaterThan(500));
    final header = String.fromCharCodes(bytes.take(5));
    expect(header, '%PDF-');
  });
}
