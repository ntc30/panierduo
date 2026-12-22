import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Arrière-plan décoratif léger (CustomPainter, zéro image, zéro latence).
class ThemedBackground extends StatelessWidget {
  const ThemedBackground({
    super.key,
    required this.style,
    required this.child,
    this.accentOverride,
  });

  final AppBackgroundStyle style;
  final Widget child;
  final Color? accentOverride;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseBg = isDark ? AppColors.darkBg : AppColors.lightBg;
    final accent = accentOverride ?? cs.primary;

    if (style == AppBackgroundStyle.plain) {
      return ColoredBox(color: baseBg, child: child);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: _BackgroundPainter(
              style: style,
              baseBg: baseBg,
              accent: accent,
              secondary: cs.secondary,
              isDark: isDark,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Miniature d'aperçu pour le sélecteur d'arrière-plan dans "Mon compte".
class BackgroundPreviewTile extends StatelessWidget {
  const BackgroundPreviewTile({
    super.key,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final AppBackgroundStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseBg = isDark ? AppColors.darkBg : AppColors.lightBg;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? cs.primary : cs.outline.withValues(alpha: 0.65),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _BackgroundPainter(
                        style: style,
                        baseBg: baseBg,
                        accent: cs.primary,
                        secondary: cs.secondary,
                        isDark: isDark,
                        compact: true,
                      ),
                    ),
                    if (selected)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: cs.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: cs.onPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              style.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? cs.primary : cs.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackgroundPainter extends CustomPainter {
  const _BackgroundPainter({
    required this.style,
    required this.baseBg,
    required this.accent,
    required this.secondary,
    required this.isDark,
    this.compact = false,
  });

  final AppBackgroundStyle style;
  final Color baseBg;
  final Color accent;
  final Color secondary;
  final bool isDark;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = baseBg);

    switch (style) {
      case AppBackgroundStyle.plain:
        break;

      case AppBackgroundStyle.glow:
        final paint = Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -1.05),
            radius: 1.05,
            colors: [
              accent.withValues(alpha: isDark ? 0.24 : 0.20),
              accent.withValues(alpha: isDark ? 0.06 : 0.04),
              Colors.transparent,
            ],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(rect);
        canvas.drawRect(rect, paint);
        break;

      case AppBackgroundStyle.gradient:
        final paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: isDark ? 0.16 : 0.14),
              baseBg,
              secondary.withValues(alpha: isDark ? 0.12 : 0.10),
            ],
          ).createShader(rect);
        canvas.drawRect(rect, paint);
        break;

      case AppBackgroundStyle.dots:
        final step = compact ? 10.0 : 22.0;
        final radius = compact ? 1.0 : 1.3;
        final dotPaint = Paint()
          ..color = accent.withValues(alpha: isDark ? 0.16 : 0.20);
        for (double y = step / 2; y < size.height; y += step) {
          for (double x = step / 2; x < size.width; x += step) {
            canvas.drawCircle(Offset(x, y), radius, dotPaint);
          }
        }
        break;

      case AppBackgroundStyle.grid:
        final step = compact ? 12.0 : 28.0;
        final linePaint = Paint()
          ..color = accent.withValues(alpha: isDark ? 0.09 : 0.11)
          ..strokeWidth = 0.8;
        for (double x = 0; x <= size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
        }
        for (double y = 0; y <= size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
        }
        break;

      case AppBackgroundStyle.blobs:
        final topBlob = Rect.fromCircle(
          center: Offset(size.width * 0.9, size.height * 0.08),
          radius: size.width * 0.55,
        );
        canvas.drawRect(
          rect,
          Paint()
            ..shader = RadialGradient(
              colors: [
                accent.withValues(alpha: isDark ? 0.22 : 0.20),
                Colors.transparent,
              ],
            ).createShader(topBlob),
        );
        final bottomBlob = Rect.fromCircle(
          center: Offset(size.width * 0.08, size.height * 0.92),
          radius: size.width * 0.52,
        );
        canvas.drawRect(
          rect,
          Paint()
            ..shader = RadialGradient(
              colors: [
                secondary.withValues(alpha: isDark ? 0.18 : 0.16),
                Colors.transparent,
              ],
            ).createShader(bottomBlob),
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _BackgroundPainter old) =>
      old.style != style ||
      old.baseBg != baseBg ||
      old.accent != accent ||
      old.secondary != secondary ||
      old.isDark != isDark ||
      old.compact != compact;
}
