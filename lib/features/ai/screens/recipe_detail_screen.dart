import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/recipe.dart';
import '../../shopping/state/shopping_controller.dart';
import '../../shopping/widgets/item_photo_widgets.dart';
import '../widgets/recipe_cover_image.dart';

/// Vue complète d'une recette pensée pour cuisiner facilement :
/// photo web / locale, temps & portions au-dessus, ingrédients propres à la recette,
/// étapes numérotées cochables (sans texte barré), favori & statut "Faite ✓".
class RecipeDetailScreen extends ConsumerStatefulWidget {
  const RecipeDetailScreen({
    super.key,
    required this.recipe,
    this.onOpenShoppingList,
  });

  final Recipe recipe;
  final VoidCallback? onOpenShoppingList;

  @override
  ConsumerState<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends ConsumerState<RecipeDetailScreen> {
  final Set<int> _doneSteps = {};

  void _recreateFreshList(Recipe r) {
    ref.read(shoppingControllerProvider.notifier).createShoppingListFromRecipe(r);
    Navigator.pop(context);
    widget.onOpenShoppingList?.call();
  }

  void _openLinkedList(String linkedId) {
    ref.read(shoppingControllerProvider.notifier).selectList(linkedId);
    Navigator.pop(context);
    widget.onOpenShoppingList?.call();
  }

  Future<void> _confirmDelete(Recipe r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer « ${r.title} » ?'),
        content: const Text(
          'La fiche recette sera supprimée. Vos listes de courses existantes resteront intactes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      ref.read(shoppingControllerProvider.notifier).deleteRecipe(r.id);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final r = state.snapshot.recipes
            .where((x) => x.id == widget.recipe.id)
            .firstOrNull ??
        widget.recipe;
    final cs = Theme.of(context).colorScheme;
    final hasLinkedList = r.linkedListId != null &&
        state.snapshot.lists.any((l) => l.id == r.linkedListId);
    final displayImg = r.displayImage;

    return Scaffold(
      appBar: AppBar(
        title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: r.isFavorite ? 'Retirer des favoris' : 'Mettre en favori',
            onPressed: () => controller.toggleRecipeFavorite(r.id),
            icon: Icon(
              r.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: r.isFavorite ? AppColors.warning : null,
            ),
          ),
          IconButton(
            tooltip: r.isDone ? 'Remettre à faire' : 'Marquer comme faite',
            onPressed: () => controller.toggleRecipeDone(r.id),
            icon: Icon(
              r.isDone ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
              color: r.isDone ? AppColors.primary : null,
            ),
          ),
          IconButton(
            tooltip: 'Supprimer la recette',
            onPressed: () => _confirmDelete(r),
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              // Photo hero de la recette (photo perso / web image_url / résolution auto TheMealDB-Wiki)
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  height: 220,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        onTap: displayImg != null
                            ? () => showItemPhotoViewer(
                                  context,
                                  title: r.title,
                                  photoUrl: displayImg,
                                )
                            : null,
                        child: RecipeCoverImage(recipe: r, emojiSize: 56),
                      ),
                      Positioned(
                        bottom: 10,
                        right: 10,
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.52),
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () async {
                              final picked = await pickItemPhotoWithSheet(
                                context,
                                maxWidth: 1024,
                                maxHeight: 1024,
                                imageQuality: 76,
                              );
                              if (picked != null) {
                                controller.updateRecipePhoto(r.id, picked);
                              }
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.photo_camera_outlined,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    'Ma photo',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (r.isDone)
                        Positioned(
                          top: 12,
                          left: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_rounded, size: 15, color: Colors.white),
                                SizedBox(width: 4),
                                Text(
                                  'Faite',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Temps & portions AU-DESSUS du titre
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (r.prepMinutes != null)
                    _MetaPill(
                      icon: Icons.timer_outlined,
                      label: 'Prépa ${r.prepMinutes} min',
                    ),
                  if (r.cookMinutes != null)
                    _MetaPill(
                      icon: Icons.local_fire_department_outlined,
                      label: 'Cuisson ${r.cookMinutes} min',
                    ),
                  if (r.servings != null)
                    _MetaPill(
                      icon: Icons.people_outline_rounded,
                      label: '${r.servings} pers.',
                    ),
                  if (r.difficulty != null && r.difficulty!.isNotEmpty)
                    _MetaPill(
                      icon: Icons.bar_chart_rounded,
                      label: r.difficulty!,
                    ),
                ],
              ),

              const SizedBox(height: 12),

              Text(
                r.title,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (r.description != null && r.description!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  r.description!,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.78),
                  ),
                ),
              ],
              if (r.tags.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in r.tags)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          tag,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6D28D9),
                          ),
                        ),
                      ),
                  ],
                ),
              ],

              const SizedBox(height: 14),

              // Actions liste de courses & archivage
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _recreateFreshList(r),
                      icon: const Icon(Icons.playlist_add_rounded, size: 19),
                      label: const Text('Générer la liste'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  if (hasLinkedList) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _openLinkedList(r.linkedListId!),
                      icon: const Icon(Icons.shopping_cart_outlined, size: 18),
                      label: const Text('Liste liée'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 22),

              // Ingrédients propres à CETTE recette
              if (r.ingredients.isNotEmpty) ...[
                Text(
                  'Ingrédients (${r.ingredients.length})',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cs.outline.withValues(alpha: 0.65)),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < r.ingredients.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: cs.primaryContainer.withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  (r.ingredients[i].icon != null &&
                                          r.ingredients[i].icon!.isNotEmpty)
                                      ? r.ingredients[i].icon!
                                      : '🛒',
                                  style: const TextStyle(fontSize: 17),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.ingredients[i].name,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (r.ingredients[i].note != null &&
                                        r.ingredients[i].note!.isNotEmpty)
                                      Text(
                                        r.ingredients[i].note!,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: cs.onSurface.withValues(alpha: 0.6),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: cs.surfaceContainer,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  AppUnits.formatQtyWithUnit(
                                    r.ingredients[i].quantity,
                                    r.ingredients[i].unit,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (i < r.ingredients.length - 1)
                          Divider(
                            height: 1,
                            indent: 60,
                            color: cs.outline.withValues(alpha: 0.35),
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
              ],

              // Étapes numérotées cochables (SANS texte barré)
              if (r.steps.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Préparation (${r.steps.length} étape${r.steps.length > 1 ? 's' : ''})',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (_doneSteps.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(() => _doneSteps.clear()),
                        child: const Text('Réinitialiser'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                for (var i = 0; i < r.steps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: _doneSteps.contains(i)
                          ? AppColors.primary.withValues(alpha: 0.1)
                          : cs.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: _doneSteps.contains(i)
                              ? AppColors.primary.withValues(alpha: 0.55)
                              : cs.outline.withValues(alpha: 0.65),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => setState(() {
                          if (_doneSteps.contains(i)) {
                            _doneSteps.remove(i);
                          } else {
                            _doneSteps.add(i);
                          }
                        }),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _doneSteps.contains(i)
                                      ? AppColors.primary
                                      : const Color(0xFF7C3AED)
                                          .withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                                child: _doneSteps.contains(i)
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      )
                                    : Text(
                                        '${i + 1}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF6D28D9),
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  r.steps[i],
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    height: 1.42,
                                    color: _doneSteps.contains(i)
                                        ? cs.onSurface.withValues(alpha: 0.72)
                                        : cs.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],

              if (r.tips != null && r.tips!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('💡', style: TextStyle(fontSize: 18)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Astuce',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              r.tips!,
                              style: const TextStyle(fontSize: 13, height: 1.38),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outline.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF7C3AED)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
