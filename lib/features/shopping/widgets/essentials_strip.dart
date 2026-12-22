import 'package:flutter/material.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/category.dart';
import '../../../data/models/product.dart';

/// Bandeau horizontal "Vos essentiels / Les plus achetés" & "Vos favoris" en 1 tap.
class EssentialsStrip extends StatefulWidget {
  const EssentialsStrip({
    super.key,
    required this.favorites,
    required this.mostPurchased,
    required this.activeItemNames,
    required this.categoryById,
    required this.onAddProduct,
  });

  final List<Product> favorites;
  final List<Product> mostPurchased;
  final Set<String> activeItemNames;
  final ShoppingCategory Function(String id) categoryById;
  final ValueChanged<Product> onAddProduct;

  @override
  State<EssentialsStrip> createState() => _EssentialsStripState();
}

class _EssentialsStripState extends State<EssentialsStrip> {
  bool _showFavorites = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = (_showFavorites ? widget.favorites : widget.mostPurchased)
        .take(12)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              _FilterPill(
                label: 'Les plus achetés',
                icon: Icons.trending_up_rounded,
                selected: !_showFavorites,
                onTap: () => setState(() => _showFavorites = false),
              ),
              const SizedBox(width: 8),
              _FilterPill(
                label: 'Favoris (${widget.favorites.length})',
                icon: Icons.star_rounded,
                selected: _showFavorites,
                onTap: () => setState(() => _showFavorites = true),
              ),
            ],
          ),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              'Épinglez des produits avec l’étoile pour les retrouver ici.',
              style: TextStyle(fontSize: 12.5, color: cs.onSurface.withValues(alpha: 0.6)),
            ),
          )
        else
          SizedBox(
            height: 70,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final product = items[index];
                final cat = widget.categoryById(product.defaultCategoryId);
                final color = AppColors.fromHex(cat.colorHex);
                final alreadyInList =
                    widget.activeItemNames.contains(product.name.toLowerCase());

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => widget.onAddProduct(product),
                    borderRadius: BorderRadius.circular(14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: alreadyInList
                            ? cs.primaryContainer.withValues(alpha: 0.55)
                            : cs.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: alreadyInList
                              ? cs.primary.withValues(alpha: 0.6)
                              : cs.outline.withValues(alpha: 0.75),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(cat.iconData, size: 16, color: color),
                          ),
                          const SizedBox(width: 9),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    product.name,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                  if (product.isFavorite) ...[
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 13,
                                      color: AppColors.warning,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${AppUnits.formatQuantity(product.defaultQuantity)} ${product.defaultUnit} • ${product.purchaseCount}×',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: cs.onSurface.withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            alreadyInList
                                ? Icons.add_circle_rounded
                                : Icons.add_rounded,
                            size: 18,
                            color: alreadyInList
                                ? cs.primary
                                : cs.onSurface.withValues(alpha: 0.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? cs.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? cs.primary.withValues(alpha: 0.5)
                : cs.outline.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? cs.primary : cs.onSurface.withValues(alpha: 0.6),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? cs.onPrimaryContainer : cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
