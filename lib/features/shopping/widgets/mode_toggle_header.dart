import 'package:flutter/material.dart';

import '../state/shopping_controller.dart';

/// En-tête avec bascule instantanée Préparation / En magasin et barre de progression.
class ModeToggleHeader extends StatelessWidget {
  const ModeToggleHeader({
    super.key,
    required this.mode,
    required this.onModeChanged,
    required this.checkedCount,
    required this.totalCount,
    required this.progress,
  });

  final ShoppingViewMode mode;
  final ValueChanged<ShoppingViewMode> onModeChanged;
  final int checkedCount;
  final int totalCount;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final inStore = mode == ShoppingViewMode.inStore;
    final remaining = totalCount - checkedCount;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        children: [
          // Toggle segmenté large & tactile
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.outline.withValues(alpha: 0.8)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _ModeTab(
                    label: 'Préparation',
                    icon: Icons.edit_note_rounded,
                    selected: !inStore,
                    onTap: () => onModeChanged(ShoppingViewMode.preparation),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _ModeTab(
                    label: 'En magasin',
                    icon: Icons.shopping_cart_rounded,
                    selected: inStore,
                    highlight: true,
                    onTap: () => onModeChanged(ShoppingViewMode.inStore),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Barre de progression visuelle
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    tween: Tween<double>(begin: 0, end: progress),
                    builder: (context, value, _) {
                      return LinearProgressIndicator(
                        value: value,
                        minHeight: inStore ? 9 : 6,
                        backgroundColor: cs.outline.withValues(alpha: 0.45),
                        valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                totalCount == 0
                    ? '0 article'
                    : (remaining == 0
                        ? 'Terminé !'
                        : '$checkedCount/$totalCount'),
                style: TextStyle(
                  fontSize: inStore ? 13.5 : 12.5,
                  fontWeight: FontWeight.w700,
                  color: remaining == 0 && totalCount > 0
                      ? cs.primary
                      : cs.onSurface.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
          if (inStore) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.wb_sunny_outlined,
                  size: 13,
                  color: cs.primary.withValues(alpha: 0.9),
                ),
                const SizedBox(width: 5),
                Text(
                  remaining == 0 && totalCount > 0
                      ? 'Tous les articles sont dans le panier'
                      : '$remaining article${remaining > 1 ? 's' : ''} restant${remaining > 1 ? 's' : ''} • Écran maintenu actif',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: cs.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.highlight = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bgColor = selected
        ? (highlight ? cs.primary : cs.primaryContainer)
        : Colors.transparent;
    final fgColor = selected
        ? (highlight ? cs.onPrimary : cs.onPrimaryContainer)
        : cs.onSurface.withValues(alpha: 0.65);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fgColor),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
