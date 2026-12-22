import 'package:flutter/material.dart';

import '../../../core/constants/app_units.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/shopping_list_item.dart';
import 'member_badge.dart';

/// Tiroir repliable "Déjà dans le panier (X)" permettant de décocher en cas d'erreur.
class CheckedDrawer extends StatefulWidget {
  const CheckedDrawer({
    super.key,
    required this.items,
    required this.userById,
    required this.onUncheck,
    required this.onUncheckAll,
    this.initiallyExpanded = false,
  });

  final List<ShoppingListItem> items;
  final AppUser Function(String id) userById;
  final ValueChanged<String> onUncheck;
  final VoidCallback onUncheckAll;
  final bool initiallyExpanded;

  @override
  State<CheckedDrawer> createState() => _CheckedDrawerState();
}

class _CheckedDrawerState extends State<CheckedDrawer> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (widget.items.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.shopping_basket_rounded,
                      size: 16,
                      color: cs.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Déjà dans le panier (${widget.items.length})',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  if (_expanded)
                    TextButton(
                      onPressed: widget.onUncheckAll,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text('Tout remettre'),
                    ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: cs.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState:
                _expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Column(
              children: [
                Divider(color: cs.outline.withValues(alpha: 0.45)),
                for (final item in widget.items)
                  InkWell(
                    onTap: () => widget.onUncheck(item.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 20,
                            color: cs.primary.withValues(alpha: 0.8),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.name,
                              style: TextStyle(
                                fontSize: 14,
                                decoration: TextDecoration.lineThrough,
                                color: cs.onSurface.withValues(alpha: 0.5),
                              ),
                            ),
                          ),
                          Text(
                            '${AppUnits.formatQuantity(item.quantity)} ${item.unit}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurface.withValues(alpha: 0.45),
                            ),
                          ),
                          const SizedBox(width: 8),
                          MemberBadge(
                            user: widget.userById(
                              item.checkedByUserId ?? item.addedByUserId,
                            ),
                            compact: true,
                            showName: false,
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.undo_rounded,
                            size: 16,
                            color: cs.onSurface.withValues(alpha: 0.45),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
