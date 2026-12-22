import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/app_user.dart';

/// Pastille discrète affichant qui a ajouté l'article (initiales + couleur membre).
class MemberBadge extends StatelessWidget {
  const MemberBadge({
    super.key,
    required this.user,
    this.showName = true,
    this.compact = false,
  });

  final AppUser user;
  final bool showName;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.fromHex(user.colorHex);
    final avatarSize = compact ? 18.0 : 20.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: avatarSize,
          height: avatarSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            shape: BoxShape.circle,
            border: Border.all(color: color.withValues(alpha: 0.65), width: 1),
          ),
          child: Text(
            user.initials,
            style: TextStyle(
              fontSize: compact ? 9 : 10,
              fontWeight: FontWeight.w800,
              color: color,
              height: 1,
            ),
          ),
        ),
        if (showName) ...[
          const SizedBox(width: 5),
          Text(
            user.displayName,
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
        ],
      ],
    );
  }
}
