import 'package:courses_app/core/constants/app_units.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppUnits smart ingredient merge', () {
    test('normalizes French accents, ligatures, casing, and plurals', () {
      expect(
        AppUnits.normalizeIngredientKey('Œufs'),
        equals(AppUnits.normalizeIngredientKey('oeuf')),
      );
      expect(
        AppUnits.normalizeIngredientKey('Tomates'),
        equals(AppUnits.normalizeIngredientKey(' tomate ')),
      );
      expect(
        AppUnits.normalizeIngredientKey('Poireaux'),
        equals(AppUnits.normalizeIngredientKey('poireau')),
      );
      expect(
        AppUnits.normalizeIngredientKey('Crème fraîche'),
        equals(AppUnits.normalizeIngredientKey('creme fraiche')),
      );
    });

    test('merges same and convertible units (g<->kg, cL<->L)', () {
      final pieces = AppUnits.tryMergeQuantities(2, 'pièce', 3, 'pièces');
      expect(pieces, isNotNull);
      expect(pieces!.quantity, 5);
      expect(pieces.unit, 'pièce');

      final mass = AppUnits.tryMergeQuantities(500, 'g', 1, 'kg');
      expect(mass, isNotNull);
      expect(mass!.quantity, 1.5);
      expect(mass.unit, 'kg');

      final vol = AppUnits.tryMergeQuantities(20, 'cL', 1, 'L');
      expect(vol, isNotNull);
      expect(vol!.quantity, 1.2);
      expect(vol.unit, 'L');

      final smallVol = AppUnits.tryMergeQuantities(25, 'cL', 50, 'cL');
      expect(smallVol, isNotNull);
      expect(smallVol!.quantity, 75);
      expect(smallVol.unit, 'cL');
    });

    test('refuses to merge incompatible units', () {
      expect(AppUnits.tryMergeQuantities(1, 'pack', 200, 'g'), isNull);
      expect(AppUnits.tryMergeQuantities(2, 'pièce', 1, 'L'), isNull);
    });
  });
}
