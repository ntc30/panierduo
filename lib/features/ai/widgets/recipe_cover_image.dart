import 'package:flutter/material.dart';

import '../../../core/platform/recipe_image_resolver.dart';
import '../../../data/models/recipe.dart';
import '../../shopping/widgets/item_photo_widgets.dart';

/// Affiche la vraie photo d'une recette :
/// 1. `recipe.photoUrl` (photo prise/importée par l'utilisateur)
/// 2. `recipe.imageUrl` (URL HTTPS enregistrée dans Supabase)
/// 3. Résolution automatique via `RecipeImageResolver` (TheMealDB / Wikipédia)
/// 4. Bandeau dégradé + emoji si hors-ligne ou introuvable.
class RecipeCoverImage extends StatefulWidget {
  const RecipeCoverImage({
    super.key,
    required this.recipe,
    this.emojiSize = 46,
  });

  final Recipe recipe;
  final double emojiSize;

  @override
  State<RecipeCoverImage> createState() => _RecipeCoverImageState();
}

class _RecipeCoverImageState extends State<RecipeCoverImage> {
  String? _resolvedUrl;
  bool _primaryFailed = false;
  bool _triedResolve = false;

  @override
  void initState() {
    super.initState();
    _maybeResolve();
  }

  @override
  void didUpdateWidget(covariant RecipeCoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recipe.id != widget.recipe.id ||
        oldWidget.recipe.displayImage != widget.recipe.displayImage) {
      _resolvedUrl = null;
      _primaryFailed = false;
      _triedResolve = false;
      _maybeResolve();
    }
  }

  void _maybeResolve() {
    final direct = widget.recipe.displayImage;
    if ((direct == null || direct.isEmpty || _primaryFailed) && !_triedResolve) {
      _triedResolve = true;
      RecipeImageResolver.resolve(widget.recipe.title).then((url) {
        if (!mounted || url == null || url.isEmpty) return;
        setState(() => _resolvedUrl = url);
      });
    }
  }

  Widget _fallbackBanner() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF7C3AED), Color(0xFF4F46E5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          (widget.recipe.emoji != null && widget.recipe.emoji!.isNotEmpty)
              ? widget.recipe.emoji!
              : '🍽️',
          style: TextStyle(fontSize: widget.emojiSize),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final direct = (!_primaryFailed) ? widget.recipe.displayImage : null;
    final url = (direct != null && direct.isNotEmpty) ? direct : _resolvedUrl;

    if (url == null || url.isEmpty) {
      return _fallbackBanner();
    }
    if (url.startsWith('data:')) {
      return ItemPhotoImage(photoUrl: url, fit: BoxFit.cover);
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : _fallbackBanner(),
      errorBuilder: (_, _, _) {
        if (!_primaryFailed && direct != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            setState(() => _primaryFailed = true);
            _maybeResolve();
          });
        }
        return _fallbackBanner();
      },
    );
  }
}
