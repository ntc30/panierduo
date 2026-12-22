import 'package:courses_app/data/models/shopping_list.dart';
import 'package:courses_app/features/shopping/state/shopping_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Completing an unarchived recurring list does not duplicate next occurrence', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // Initialize providers and let initial microtask loads complete
    container.read(shoppingControllerProvider);
    await Future<void>.delayed(const Duration(milliseconds: 150));

    final ctrl = container.read(shoppingControllerProvider.notifier);

    final id = ctrl.createList(
      name: 'Courses bébé',
      visibility: ShoppingListVisibility.household,
    )!;
    ctrl.scheduleList(id, DateTime(2026, 12, 24));
    ctrl.setListRecurrence(id, ListRecurrence.weekly);

    // 1. Complete first time -> archives original & creates Dec 31 occurrence
    ctrl.completeList(id);
    var active = container
        .read(shoppingControllerProvider)
        .activeLists
        .where((l) => l.name == 'Courses bébé')
        .toList();
    expect(active.length, 1);
    expect(active.first.scheduledDate, DateTime(2026, 12, 31));

    // 2. Unarchive original & complete again -> must NOT create a 2nd Dec 31 copy!
    ctrl.toggleArchiveList(id);
    ctrl.completeList(id);

    active = container
        .read(shoppingControllerProvider)
        .activeLists
        .where((l) => l.name == 'Courses bébé')
        .toList();
    expect(active.length, 1);
    expect(active.first.scheduledDate, DateTime(2026, 12, 31));

    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
}
