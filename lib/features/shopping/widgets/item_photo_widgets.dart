import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/platform/item_photo_picker.dart';
import '../../../core/theme/app_colors.dart';

Uint8List? _decodeDataUrl(String url) {
  if (!url.startsWith('data:')) return null;
  final comma = url.indexOf(',');
  if (comma < 0) return null;
  try {
    return base64Decode(url.substring(comma + 1));
  } catch (_) {
    return null;
  }
}

/// Miniature photo d'un article (supporte data URL hors-ligne et URL HTTP).
class ItemPhotoImage extends StatelessWidget {
  const ItemPhotoImage({
    super.key,
    required this.photoUrl,
    this.fit = BoxFit.cover,
  });

  final String photoUrl;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final bytes = _decodeDataUrl(photoUrl);
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
      );
    }
    return Image.network(
      photoUrl,
      fit: fit,
      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
    );
  }
}

/// Affiche la photo en grand écran avec option de remplacement ou suppression.
Future<void> showItemPhotoViewer(
  BuildContext context, {
  required String title,
  required String photoUrl,
  VoidCallback? onReplace,
  VoidCallback? onRemove,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Theme.of(ctx).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(ctx).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                child: ItemPhotoImage(photoUrl: photoUrl, fit: BoxFit.contain),
              ),
            ),
            if (onReplace != null || onRemove != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (onRemove != null)
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onRemove();
                        },
                        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger, size: 18),
                        label: const Text(
                          'Retirer',
                          style: TextStyle(color: AppColors.danger),
                        ),
                      ),
                    if (onReplace != null) ...[
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onReplace();
                        },
                        icon: const Icon(Icons.photo_camera_outlined, size: 18),
                        label: const Text('Remplacer'),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Propose Caméra ou Galerie et retourne une data URL compressée.
Future<String?> pickItemPhotoWithSheet(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir depuis la galerie'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    ),
  );
  if (source == null) return null;
  return ItemPhotoPicker.pickAsDataUrl(source);
}

/// Bouton miniature compact pour ajouter/afficher une photo dans un formulaire.
class ItemPhotoField extends StatelessWidget {
  const ItemPhotoField({
    super.key,
    required this.title,
    required this.photoUrl,
    required this.onChanged,
  });

  final String title;
  final String? photoUrl;
  final ValueChanged<String?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final next = await pickItemPhotoWithSheet(context);
    if (next != null) onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;

    return Row(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (hasPhoto) {
              showItemPhotoViewer(
                context,
                title: title.isEmpty ? 'Photo' : title,
                photoUrl: photoUrl!,
                onReplace: () => _pick(context),
                onRemove: () => onChanged(null),
              );
            } else {
              _pick(context);
            }
          },
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: cs.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cs.outline.withValues(alpha: 0.7)),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasPhoto
                ? ItemPhotoImage(photoUrl: photoUrl!)
                : Icon(
                    Icons.add_a_photo_outlined,
                    size: 22,
                    color: cs.onSurface.withValues(alpha: 0.65),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hasPhoto ? 'Photo ajoutée' : 'Photo (optionnel)',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                hasPhoto
                    ? 'Touchez la miniature pour agrandir'
                    : 'Pratique pour reconnaître le bon produit en magasin',
                style: TextStyle(
                  fontSize: 11.5,
                  color: cs.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        if (hasPhoto)
          IconButton(
            tooltip: 'Supprimer la photo',
            onPressed: () => onChanged(null),
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger, size: 19),
          )
        else
          IconButton.filledTonal(
            tooltip: 'Ajouter une photo',
            onPressed: () => _pick(context),
            icon: const Icon(Icons.photo_camera_outlined, size: 19),
          ),
      ],
    );
  }
}
