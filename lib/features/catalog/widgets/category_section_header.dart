import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/category.dart';

/// En-tête de section coloré et cliquable pour replier / déplier une catégorie.
class CategorySectionHeader extends StatelessWidget {
  const CategorySectionHeader({
    super.key,
    required this.category,
    required this.count,
    this.isCollapsed = false,
    this.onToggle,
    this.trailing,
  });

  final ShoppingCategory category;
  final int count;
  final bool isCollapsed;
  final VoidCallback? onToggle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = AppColors.fromHex(category.colorHex);

    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(category.iconData, size: 14, color: color),
                ),
                const SizedBox(width: 8),
                Text(
                  category.name.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: color,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '($count)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface.withValues(alpha: 0.45),
                  ),
                ),
                const Spacer(),
                if (trailing != null) ...[
                  trailing!,
                  const SizedBox(width: 6),
                ],
                if (onToggle != null)
                  AnimatedRotation(
                    turns: isCollapsed ? -0.25 : 0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 19,
                      color: color.withValues(alpha: 0.85),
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

/// Petit bouton aligné à droite pour tout replier / tout ouvrir d'un tap.
class CollapseAllSectionsRow extends StatelessWidget {
  const CollapseAllSectionsRow({
    super.key,
    required this.allCollapsed,
    required this.onToggleAll,
  });

  final bool allCollapsed;
  final VoidCallback onToggleAll;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        onPressed: onToggleAll,
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          foregroundColor: cs.onSurface.withValues(alpha: 0.7),
        ),
        icon: Icon(
          allCollapsed ? Icons.unfold_more_rounded : Icons.unfold_less_rounded,
          size: 17,
        ),
        label: Text(
          allCollapsed ? 'Tout ouvrir' : 'Tout replier',
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
