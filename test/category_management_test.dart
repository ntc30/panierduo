import 'package:courses_app/core/theme/app_colors.dart';
import 'package:courses_app/data/models/category.dart';
import 'package:courses_app/data/repositories/shopping_repository.dart';
import 'package:courses_app/data/seed/initial_seed.dart';
import 'package:courses_app/features/shopping/state/shopping_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryRepo implements ShoppingRepository {
  _InMemoryRepo(this._snapshot);

  AppSnapshot _snapshot;

  @override
  Future<AppSnapshot> loadSnapshot() async => _snapshot;

  @override
  Future<void> resetDemoData() async {
    _snapshot = InitialSeed.create();
  }

  @override
  Future<void> saveSnapshot(AppSnapshot snapshot) async {
    _snapshot = snapshot;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('Expanded category icons and color palette helpers work', () {
    expect(ShoppingCategory.iconOptions.length, greaterThanOrEqualTo(40));
    expect(ShoppingCategory.colorPalette.length, greaterThanOrEqualTo(20));
    final color = AppColors.fromHex('#D946EF');
    expect(AppColors.toHex(color), '#D946EF');
    expect(ShoppingCategory.iconForName('wine_bar'), isNotNull);
  });

  test('Editing and deleting a category reassigns products and list items', () async {
    final seed = InitialSeed.create();
    final container = ProviderContainer(
      overrides: [
        shoppingRepositoryProvider.overrideWithValue(_InMemoryRepo(seed)),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(shoppingControllerProvider.notifier);
    await Future<void>.delayed(Duration.zero);

    notifier.addCustomCategory(
      name: 'Cave à vins',
      iconName: 'wine_bar',
      colorHex: '#d946ef',
    );
    final added = container
        .read(shoppingControllerProvider)
        .snapshot
        .categories
        .firstWhere((c) => c.name == 'Cave à vins');
    expect(added.colorHex, '#D946EF');

    notifier.updateCategory(
      categoryId: added.id,
      name: 'Cave & Bières',
      iconName: 'sports_bar',
      colorHex: '#6366f1',
    );
    final updated = container
        .read(shoppingControllerProvider)
        .snapshot
        .categories
        .firstWhere((c) => c.id == added.id);
    expect(updated.name, 'Cave & Bières');
    expect(updated.iconName, 'sports_bar');
    expect(updated.colorHex, '#6366F1');

    // Add a product and an item linked to this category, then delete the category.
    final prod = notifier.createCatalogProduct(
      name: 'Vin rouge',
      categoryId: added.id,
      defaultUnit: 'pièce',
    );
    notifier.addItem(
      name: 'Vin rouge',
      categoryId: added.id,
      productId: prod?.id,
    );

    final deleted = notifier.deleteCategory(added.id);
    expect(deleted, isTrue);

    final after = container.read(shoppingControllerProvider).snapshot;
    expect(after.categories.any((c) => c.id == added.id), isFalse);

    final movedProd =
        after.products.firstWhere((p) => p.name == 'Vin rouge');
    expect(movedProd.defaultCategoryId, isNot(added.id));

    final movedItem = after.items.firstWhere((i) => i.name == 'Vin rouge');
    expect(movedItem.categoryId, isNot(added.id));
    expect(after.categories.any((c) => c.id == movedItem.categoryId), isTrue);
  });
}
