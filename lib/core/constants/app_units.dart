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
}
