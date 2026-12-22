import 'package:flutter/material.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/app_user.dart';
import '../../../data/models/category.dart';
import '../../../data/models/shopping_list_item.dart';
import 'member_badge.dart';

/// Tuile grand format haute visibilité pour le Mode Courses ("Sur place").
/// Conçue pour une utilisation à une main avec animation fluide de disparition.
class InStoreItemTile extends StatelessWidget {
  const InStoreItemTile({
    super.key,
    required this.item,
    required this.category,
    required this.addedBy,
    required this.onCheck,
  });

  final ShoppingListItem item;
  final ShoppingCategory category;
  final AppUser addedBy;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final catColor = AppColors.fromHex(category.colorHex);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onCheck,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: catColor.withValues(alpha: 0.4),
              width: 1.3,
            ),
          ),
          child: Row(
            children: [
              // Gros bouton rond tactile
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: catColor, width: 2.4),
                  color: catColor.withValues(alpha: 0.1),
                ),
                child: Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: catColor.withValues(alpha: 0.45),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                        letterSpacing: -0.2,
                      ),
                    ),
                    if (item.note != null && item.note!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.note!,
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurface.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${AppUnits.formatQuantity(item.quantity)} ${item.unit}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  MemberBadge(user: addedBy, compact: true, showName: false),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
