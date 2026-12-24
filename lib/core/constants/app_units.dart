/// Unités disponibles et helpers de formatage quantité / prix.
class AppUnits {
  AppUnits._();

  static const List<String> all = [
    'pièce',
    'kg',
    'g',
    'L',
    'cL',
    'pack',
    'boîte',
    'sachet',
    'lot',
  ];

  /// Formate proprement une quantité (ex: 1.0 -> "1", 1.5 -> "1,5").
  static String formatQuantity(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value
        .toStringAsFixed(value * 10 == (value * 10).roundToDouble() ? 1 : 2)
        .replaceAll('.', ',');
  }

  /// Accorde l'unité en français selon la quantité (ex: 2 pièce -> 2 pièces).
  static String formatUnit(double quantity, String unit) {
    if (quantity <= 1) return unit;
    switch (unit) {
      case 'pièce':
        return 'pièces';
      case 'pack':
        return 'packs';
      case 'boîte':
        return 'boîtes';
      case 'sachet':
        return 'sachets';
      case 'lot':
        return 'lots';
      default:
        return unit;
    }
  }

  /// Ex: (1, 'pièce') -> "1 pièce", (3, 'pièce') -> "3 pièces".
  static String formatQtyWithUnit(double quantity, String unit) {
    return '${formatQuantity(quantity)} ${formatUnit(quantity, unit)}';
  }

  /// Pas d'incrément intelligent selon l'unité.
  static double stepFor(String unit) {
    switch (unit) {
      case 'kg':
      case 'L':
        return 0.5;
      case 'g':
      case 'cL':
        return 50;
      default:
        return 1;
    }
  }

  /// Formate un montant en euros (ex: 4.5 -> "4,50 €").
  static String formatPrice(double value) {
    return '${value.toStringAsFixed(2).replaceAll('.', ',')} €';
  }

  /// Libellé clair du champ prix selon l'unité choisie.
  static String priceLabelForUnit(String unit) {
    if (unit == 'g') return 'Prix habituel (€ / kg)';
    if (unit == 'cL') return 'Prix habituel (€ / L)';
    return 'Prix habituel (€ / $unit)';
  }

  /// Calcule le sous-total d'une ligne (g et cL utilisent €/kg et €/L).
  static double? lineTotal(double quantity, String unit, double? unitPrice) {
    if (unitPrice == null || unitPrice <= 0) return null;
    if (unit == 'g') return (quantity / 1000.0) * unitPrice;
    if (unit == 'cL') return (quantity / 100.0) * unitPrice;
    return quantity * unitPrice;
  }

  /// Parse une saisie libre de prix ("2,45" ou "2.45" -> 2.45).
  static double? parsePrice(String raw) {
    final cleaned = raw.trim().replaceAll('€', '').replaceAll(',', '.').trim();
    if (cleaned.isEmpty) return null;
    final val = double.tryParse(cleaned);
    if (val == null || val < 0) return null;
    return double.parse(val.toStringAsFixed(2));
  }

  /// Normalise une unité pour comparaison/fusion (ex: "pièces" -> "pièce", "cl" -> "cL").
  static String normalizeUnit(String raw) {
    final u = raw.trim().toLowerCase();
    switch (u) {
      case 'piece':
      case 'pieces':
      case 'pièce':
      case 'pièces':
        return 'pièce';
      case 'packs':
      case 'pack':
        return 'pack';
      case 'boite':
      case 'boites':
      case 'boîte':
      case 'boîtes':
        return 'boîte';
      case 'sachets':
      case 'sachet':
        return 'sachet';
      case 'lots':
      case 'lot':
        return 'lot';
      case 'kg':
      case 'kilo':
      case 'kilos':
        return 'kg';
      case 'g':
      case 'gr':
      case 'gramme':
      case 'grammes':
        return 'g';
      case 'l':
      case 'litre':
      case 'litres':
        return 'L';
      case 'cl':
        return 'cL';
      default:
        return raw.trim();
    }
  }

  /// Clé normalisée d'un ingrédient pour fusionner singulier/pluriel, casse et accents.
  /// Ex: "Œufs" / "oeuf" -> "oeuf", "Tomates" / "Tomate" -> "tomate".
  static String normalizeIngredientKey(String raw) {
    var s = raw
        .trim()
        .toLowerCase()
        .replaceAll('œ', 'oe')
        .replaceAll('æ', 'ae')
        .replaceAll(RegExp(r'[àâä]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[îï]'), 'i')
        .replaceAll(RegExp(r'[ôö]'), 'o')
        .replaceAll(RegExp(r'[ùûü]'), 'u')
        .replaceAll('ç', 'c')
        .replaceAll(RegExp(r'\s+'), ' ');
    final words = s.split(' ').map((w) {
      if (w.length >= 4 && (w.endsWith('s') || w.endsWith('x'))) {
        return w.substring(0, w.length - 1);
      }
      return w;
    });
    return words.join(' ');
  }

  /// Tente de fusionner deux quantités si les unités sont identiques ou convertibles
  /// (`g` ↔ `kg`, `cL` ↔ `L`). Retourne `null` si les unités sont incompatibles.
  static ({double quantity, String unit})? tryMergeQuantities(
    double q1,
    String u1,
    double q2,
    String u2,
  ) {
    final nu1 = normalizeUnit(u1);
    final nu2 = normalizeUnit(u2);

    if (nu1 == nu2) {
      final sum = double.parse((q1 + q2).toStringAsFixed(3));
      return (quantity: sum, unit: nu1);
    }

    // Masse : g <-> kg
    if ((nu1 == 'g' || nu1 == 'kg') && (nu2 == 'g' || nu2 == 'kg')) {
      final g1 = nu1 == 'kg' ? q1 * 1000 : q1;
      final g2 = nu2 == 'kg' ? q2 * 1000 : q2;
      final totalG = g1 + g2;
      if (totalG >= 1000) {
        return (
          quantity: double.parse((totalG / 1000).toStringAsFixed(3)),
          unit: 'kg',
        );
      }
      return (quantity: double.parse(totalG.toStringAsFixed(2)), unit: 'g');
    }

    // Volume : cL <-> L
    if ((nu1 == 'cL' || nu1 == 'L') && (nu2 == 'cL' || nu2 == 'L')) {
      final c1 = nu1 == 'L' ? q1 * 100 : q1;
      final c2 = nu2 == 'L' ? q2 * 100 : q2;
      final totalCl = c1 + c2;
      if (totalCl >= 100) {
        return (
          quantity: double.parse((totalCl / 100).toStringAsFixed(3)),
          unit: 'L',
        );
      }
      return (quantity: double.parse(totalCl.toStringAsFixed(2)), unit: 'cL');
    }

    return null;
  }
}
