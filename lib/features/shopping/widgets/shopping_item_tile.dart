import 'package:flutter/material.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/category.dart';
import '../../../data/models/shopping_list_item.dart';
import 'member_badge.dart';

/// Tuile d'article en mode Préparation (quantité +/-, favori, note, auteur).
class ShoppingItemTile extends StatelessWidget {
  const ShoppingItemTile({
    super.key,
    required this.item,
    required this.category,
    required this.addedBy,
    required this.isFavorite,
    required this.onToggleChecked,
    required this.onIncrement,
    required this.onDecrement,
    required this.onToggleFavorite,
    required this.onEdit,
    required this.onDelete,
  });

  final ShoppingListItem item;
  final ShoppingCategory category;
  final AppUser addedBy;
  final bool isFavorite;
  final VoidCallback onToggleChecked;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onToggleFavorite;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final catColor = AppColors.fromHex(category.colorHex);

    return Dismissible(
      key: ValueKey('prep_${item.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onEdit,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.outline.withValues(alpha: 0.65)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Checkbox ronde épurée
                GestureDetector(
                  onTap: onToggleChecked,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: item.isChecked ? cs.primary : Colors.transparent,
                        border: Border.all(
                          color: item.isChecked ? cs.primary : catColor.withValues(alpha: 0.8),
                          width: 2,
                        ),
                      ),
                      child: item.isChecked
                          ? Icon(Icons.check_rounded, size: 15, color: cs.onPrimary)
                          : null,
                    ),
                  ),
                ),
                // Infos produit + traçabilité
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              item.name,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                decoration: item.isChecked
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: item.isChecked
                                    ? cs.onSurface.withValues(alpha: 0.45)
                                    : cs.onSurface,
                              ),
                            ),
                          ),
                          if (item.productId != null) ...[
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: onToggleFavorite,
                              child: Icon(
                                isFavorite
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                size: 16,
                                color: isFavorite
                                    ? AppColors.warning
                                    : cs.onSurface.withValues(alpha: 0.35),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (item.note != null && item.note!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.note!,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurface.withValues(alpha: 0.65),
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 5),
                      MemberBadge(user: addedBy, compact: true),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Stepper quantité compact
                Container(
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cs.outline.withValues(alpha: 0.55)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _StepperBtn(icon: Icons.remove_rounded, onTap: onDecrement),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '${AppUnits.formatQuantity(item.quantity)} ${item.unit}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      _StepperBtn(icon: Icons.add_rounded, onTap: onIncrement),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepperBtn extends StatelessWidget {
  const _StepperBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(icon, size: 16),
      ),
    );
  }
}
