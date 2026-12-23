import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/native_share.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/themed_background.dart';
import '../../../data/models/category.dart';
import '../../../data/models/household.dart';
import '../../auth/state/auth_controller.dart';
import '../../catalog/widgets/category_editor_sheet.dart';
import '../../shell/appearance_controller.dart';
import '../../shell/install_prompt_sheet.dart';
import '../../shopping/state/shopping_controller.dart';
import '../../shopping/widgets/member_badge.dart';

/// Écran Foyer & Compte : profil, déconnexion, suppression, code d'invitation,
/// switch membre démo et aperçu Free/Pro.
class HouseholdScreen extends ConsumerWidget {
  const HouseholdScreen({super.key});

  void _showEditProfileDialog(BuildContext context, WidgetRef ref) {
    final user = ref.read(shoppingControllerProvider).currentUser;
    final nameCtrl = TextEditingController(text: user.displayName);
    var selectedColor = user.colorHex;
    const colors = [
      '#10B981',
      '#38BDF8',
      '#F59E0B',
      '#F472B6',
      '#A78BFA',
      '#FB7185',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Modifier mon profil'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Prénom'),
              ),
              const SizedBox(height: 14),
              const Text('Couleur de pastille', style: TextStyle(fontSize: 12)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: colors.map((hex) {
                  final color = AppColors.fromHex(hex);
                  final selected = selectedColor == hex;
                  return GestureDetector(
                    onTap: () => setStateDialog(() => selectedColor = hex),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: selected
                            ? Border.all(color: Colors.white, width: 2.5)
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () async {
                final newName = nameCtrl.text.trim();
                if (newName.isEmpty) return;
                await ref.read(authControllerProvider.notifier).updateProfile(
                      displayName: newName,
                      colorHex: selectedColor,
                    );
                ref
                    .read(shoppingControllerProvider.notifier)
                    .updateCurrentUserProfile(
                      displayName: newName,
                      colorHex: selectedColor,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }

  void _showJoinHouseholdDialog(BuildContext context, WidgetRef ref) {
    final initialCode =
        Uri.base.queryParameters['invite']?.trim().toUpperCase() ?? '';
    final codeCtrl = TextEditingController(text: initialCode);
    String? error;
    bool sending = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Rejoindre un foyer'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Saisissez le code d’invitation partagé par le propriétaire du foyer. Il devra ensuite valider votre demande.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: codeCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Code d’invitation',
                  hintText: 'Ex: A7K92M',
                  prefixIcon: Icon(Icons.vpn_key_outlined),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            FilledButton.icon(
              onPressed: sending
                  ? null
                  : () async {
                      setStateDialog(() {
                        sending = true;
                        error = null;
                      });
                      final err = await ref
                          .read(shoppingControllerProvider.notifier)
                          .requestJoinByCode(codeCtrl.text);
                      if (!ctx.mounted) return;
                      if (err != null) {
                        setStateDialog(() {
                          sending = false;
                          error = err;
                        });
                        return;
                      }
                      Navigator.pop(ctx);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Demande envoyée ! En attente de validation par le propriétaire.',
                            ),
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.send_rounded, size: 17),
              label: Text(sending ? 'Envoi…' : 'Envoyer'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteAccount(BuildContext context, WidgetRef ref) {
    final userId = ref.read(authControllerProvider).sessionUserId;
    if (userId == null) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer mon compte ?'),
        content: const Text(
          'Cette action supprime votre profil local et vous déconnecte immédiatement.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () async {
              Navigator.pop(ctx);
              ref
                  .read(shoppingControllerProvider.notifier)
                  .removeUserAfterAccountDeletion(userId);
              await ref.read(authControllerProvider.notifier).deleteCurrentAccount();
            },
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(shoppingControllerProvider);
    final controller = ref.read(shoppingControllerProvider.notifier);
    final auth = ref.watch(authControllerProvider);
    final appearance = ref.watch(appearanceProvider);
    final appearanceCtrl = ref.read(appearanceProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final household = state.snapshot.household;
    final currentUser = state.currentUser;
    final entitlements = currentUser.entitlements;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Mon compte')),
      body: RefreshIndicator(
        onRefresh: () => controller.refreshFromCloud(showToast: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Carte Mon compte connecté
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: cs.outline.withValues(alpha: 0.75)),
            ),
            child: Row(
              children: [
                MemberBadge(user: currentUser, showName: false),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentUser.displayName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        auth.currentAccount?.email ?? currentUser.email ?? 'Compte local',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Modifier mon profil',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => _showEditProfileDialog(context, ref),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Se déconnecter',
                  icon: const Icon(Icons.logout_rounded, size: 20),
                  onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Carte Apparence : Mode sombre/clair + 6 thèmes + 6 arrière-plans
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: cs.outline.withValues(alpha: 0.75)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.palette_outlined, color: cs.primary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Apparence & thèmes',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    Switch.adaptive(
                      value: state.snapshot.isDarkMode,
                      onChanged: (_) => controller.toggleThemeMode(),
                    ),
                  ],
                ),
                Text(
                  state.snapshot.isDarkMode
                      ? 'Mode sombre activé'
                      : 'Mode clair activé',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 14),
                Text(
                  'COULEUR DU THÈME (6)',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: cs.onSurface.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppThemePalette.values.map((palette) {
                    final selected = appearance.palette == palette;
                    final swatch = state.snapshot.isDarkMode
                        ? palette.primaryDark
                        : palette.primaryLight;
                    return InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => appearanceCtrl.setPalette(palette),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? swatch.withValues(alpha: 0.16)
                              : cs.surfaceContainer,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: selected
                                ? swatch
                                : cs.outline.withValues(alpha: 0.5),
                            width: selected ? 1.6 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: swatch,
                                shape: BoxShape.circle,
                              ),
                              child: selected
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 11,
                                      color: swatch.computeLuminance() > 0.55
                                          ? Colors.black87
                                          : Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              palette.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected ? swatch : cs.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Text(
                  'ARRIÈRE-PLAN DESIGN',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: cs.onSurface.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 8),
                GridView.count(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.05,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: AppBackgroundStyle.values
                      .map(
                        (bg) => BackgroundPreviewTile(
                          style: bg,
                          selected: appearance.background == bg,
                          onTap: () => appearanceCtrl.setBackground(bg),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Carte Foyer + Code d'invitation
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: cs.outline.withValues(alpha: 0.75)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.home_rounded, color: cs.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            household.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${state.snapshot.members.length}/${entitlements.maxMembersPerHousehold} membres',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Code d’invitation',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            household.inviteCode,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      IconButton.filledTonal(
                        tooltip: 'Copier le code',
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: household.inviteCode));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Code copié dans le presse-papiers')),
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Régénérer',
                        icon: const Icon(Icons.refresh_rounded, size: 20),
                        onPressed: controller.regenerateInviteCode,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '1. Partagez ce code • 2. Votre proche le saisit dans Mon compte → Rejoindre • 3. Acceptez sa demande ci-dessous.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: cs.onSurface.withValues(alpha: 0.62),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () async {
                          final url =
                              'https://panierduo.pages.dev/?invite=${household.inviteCode}';
                          final shareMsg =
                              'Rejoins mon foyer « ${household.name} » sur SmartPanier !\n'
                              'Code d’invitation : ${household.inviteCode}';
                          final fullText = '$shareMsg\nLien : $url';
                          final shared = await NativeShareService.share(
                            title: 'Invitation SmartPanier — ${household.name}',
                            text: shareMsg,
                            url: url,
                          );
                          if (!shared) {
                            await Clipboard.setData(ClipboardData(text: fullText));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  backgroundColor: AppColors.primary,
                                  content: Text(
                                    'Invitation + lien copiés ! Collez-la dans WhatsApp ou SMS.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.share_rounded, size: 17),
                        label: const Text('Partager'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _showJoinHouseholdDialog(context, ref),
                        icon: const Icon(Icons.group_add_rounded, size: 17),
                        label: const Text('Rejoindre'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (state.snapshot.pendingJoinRequests.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.person_add_alt_1_rounded,
                        color: AppColors.warning,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Demandes en attente (${state.snapshot.pendingJoinRequests.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.warning,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final req in state.snapshot.pendingJoinRequests)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 17,
                            backgroundColor:
                                AppColors.fromHex(req.requesterColorHex),
                            child: Text(
                              req.requesterName.isNotEmpty
                                  ? req.requesterName[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  req.requesterName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  'Souhaite rejoindre le foyer',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: cs.onSurface.withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                controller.rejectJoinRequest(req.id),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('Refuser'),
                          ),
                          const SizedBox(width: 4),
                          PopupMenuButton<HouseholdRole>(
                            tooltip: 'Accepter',
                            onSelected: (role) => controller.approveJoinRequest(
                              req.id,
                              role: role,
                            ),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: HouseholdRole.admin,
                                child: Text('Accepter (Parent admin)'),
                              ),
                              PopupMenuItem(
                                value: HouseholdRole.member,
                                child: Text('Accepter (Adulte)'),
                              ),
                              PopupMenuItem(
                                value: HouseholdRole.child,
                                child: Text('Accepter (Enfant)'),
                              ),
                            ],
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: cs.primary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Accepter',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          Text(
            state.isCloudSynced
                ? 'MEMBRES DU FOYER'
                : 'MEMBRES (touchez pour changer de profil actif)',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: cs.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: cs.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: cs.outline.withValues(alpha: 0.7)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: state.snapshot.members.map((m) {
                final user = state.userById(m.userId);
                final isCurrent = user.id == currentUser.id;
                final canToggleRole = state.currentUserRole == HouseholdRole.owner &&
                    m.role != HouseholdRole.owner;
                return ListTile(
                  leading: MemberBadge(user: user, showName: false),
                  title: Text(
                    user.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    m.role.label,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: canToggleRole
                      ? PopupMenuButton<String>(
                          tooltip: 'Gérer le membre',
                          icon: const Icon(Icons.more_vert_rounded, size: 20),
                          onSelected: (action) async {
                            if (action == 'admin') {
                              controller.updateMemberRole(user.id, HouseholdRole.admin);
                            } else if (action == 'member') {
                              controller.updateMemberRole(user.id, HouseholdRole.member);
                            } else if (action == 'child') {
                              controller.updateMemberRole(user.id, HouseholdRole.child);
                            } else if (action == 'remove') {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text('Retirer ${user.displayName} ?'),
                                  content: const Text(
                                    'Ce membre n’aura plus accès aux listes partagées de ce foyer.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, false),
                                      child: const Text('Annuler'),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.danger,
                                      ),
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text('Retirer'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                controller.removeMember(user.id);
                              }
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'admin',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.shield_outlined,
                                    size: 18,
                                    color: m.role == HouseholdRole.admin
                                        ? cs.primary
                                        : null,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Parent (admin)',
                                    style: TextStyle(
                                      fontWeight: m.role == HouseholdRole.admin
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'member',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.person_outline_rounded,
                                    size: 18,
                                    color: m.role == HouseholdRole.member
                                        ? cs.primary
                                        : null,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Adulte',
                                    style: TextStyle(
                                      fontWeight: m.role == HouseholdRole.member
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'child',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.child_care_rounded,
                                    size: 18,
                                    color: m.role == HouseholdRole.child
                                        ? AppColors.warning
                                        : null,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Enfant (à valider)',
                                    style: TextStyle(
                                      fontWeight: m.role == HouseholdRole.child
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuDivider(),
                            const PopupMenuItem(
                              value: 'remove',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.person_remove_outlined,
                                    size: 18,
                                    color: AppColors.danger,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Retirer du foyer',
                                    style: TextStyle(color: AppColors.danger),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : (isCurrent
                          ? Chip(
                              visualDensity: VisualDensity.compact,
                              label: const Text('Vous', style: TextStyle(fontSize: 11)),
                              backgroundColor: cs.primaryContainer,
                            )
                          : (state.isCloudSynced
                              ? null
                              : const Text('Tester →', style: TextStyle(fontSize: 12)))),
                  onTap: state.isCloudSynced
                      ? null
                      : () => controller.switchCurrentUser(user.id),
                );
              }).toList(),
            ),
          ),
          if (state.currentUserRole != HouseholdRole.owner && state.isCloudSynced) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Quitter ce foyer ?'),
                      content: Text(
                        'Vous n’aurez plus accès aux listes partagées de « ${household.name} ».',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Annuler'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.danger,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Quitter'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await controller.leaveHousehold();
                  }
                },
                icon: const Icon(Icons.logout_rounded, size: 17, color: AppColors.danger),
                label: const Text(
                  'Quitter le foyer',
                  style: TextStyle(color: AppColors.danger, fontSize: 12.5),
                ),
              ),
            ),
          ],

          const SizedBox(height: 18),

          // Gestion des Personnes (utilisées dans les listes Événement / Cadeaux)
          Builder(
            builder: (context) {
              final people = state.sortedCategories
                  .where((c) => c.kind == CategoryKind.person)
                  .toList();
              final existingNames =
                  people.map((c) => c.name.trim().toLowerCase()).toSet();
              final suggestions = ShoppingCategory.suggestions
                  .where((s) =>
                      s.kind == CategoryKind.person &&
                      !existingNames.contains(s.name.toLowerCase()))
                  .toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'PERSONNES (CADEAUX & ÉVÉNEMENTS)',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: cs.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () async {
                          final result = await CategoryEditorSheet.show(
                            context,
                            initialKind: CategoryKind.person,
                            canDelete: false,
                          );
                          if (result != null && result.name.trim().isNotEmpty) {
                            controller.addCustomCategory(
                              name: result.name,
                              iconName: result.iconName,
                              colorHex: result.colorHex,
                              kind: CategoryKind.person,
                            );
                          }
                        },
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                        label: const Text('Ajouter', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Material(
                    color: cs.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: cs.outline.withValues(alpha: 0.7)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (people.isEmpty)
                            Text(
                              'Aucune personne ajoutée pour le moment. Ajoutez vos proches pour trier vos listes Noël, Anniversaire ou Cadeaux.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: cs.onSurface.withValues(alpha: 0.65),
                              ),
                            )
                          else
                            for (final p in people)
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: AppColors.fromHex(p.colorHex)
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    p.iconData,
                                    size: 18,
                                    color: AppColors.fromHex(p.colorHex),
                                  ),
                                ),
                                title: Text(
                                  p.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Modifier',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.edit_outlined, size: 18),
                                      onPressed: () async {
                                        final productCount = state.snapshot.products
                                            .where((pr) => pr.defaultCategoryId == p.id)
                                            .length;
                                        final itemCount = state.snapshot.items
                                            .where((it) => it.categoryId == p.id)
                                            .length;
                                        final res = await CategoryEditorSheet.show(
                                          context,
                                          existing: p,
                                          initialKind: CategoryKind.person,
                                          canDelete: state.snapshot.categories.length > 1,
                                          linkedProductCount: productCount,
                                          linkedItemCount: itemCount,
                                        );
                                        if (res == null) return;
                                        if (res.deleted) {
                                          controller.deleteCategory(p.id);
                                        } else {
                                          controller.updateCategory(
                                            categoryId: p.id,
                                            name: res.name,
                                            iconName: res.iconName,
                                            colorHex: res.colorHex,
                                            kind: CategoryKind.person,
                                          );
                                        }
                                      },
                                    ),
                                    if (state.snapshot.categories.length > 1)
                                      IconButton(
                                        tooltip: 'Supprimer',
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: AppColors.danger,
                                        ),
                                        onPressed: () async {
                                          final productCount = state.snapshot.products
                                              .where((pr) => pr.defaultCategoryId == p.id)
                                              .length;
                                          final itemCount = state.snapshot.items
                                              .where((it) => it.categoryId == p.id)
                                              .length;
                                          final ok = await CategoryEditorSheet.confirmDelete(
                                            context,
                                            categoryName: p.name,
                                            linkedProductCount: productCount,
                                            linkedItemCount: itemCount,
                                          );
                                          if (ok) controller.deleteCategory(p.id);
                                        },
                                      ),
                                  ],
                                ),
                              ),
                          if (suggestions.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: suggestions.take(6).map((s) {
                                return ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: Icon(
                                    ShoppingCategory.iconForName(s.iconName),
                                    size: 14,
                                    color: AppColors.fromHex(s.colorHex),
                                  ),
                                  label: Text(s.name, style: const TextStyle(fontSize: 11.5)),
                                  onPressed: () => controller.addCustomCategory(
                                    name: s.name,
                                    iconName: s.iconName,
                                    colorHex: s.colorHex,
                                    kind: CategoryKind.person,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cs.outline.withValues(alpha: 0.7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      state.isCloudSynced ? Icons.cloud_done_rounded : Icons.bolt_rounded,
                      color: cs.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.isCloudSynced
                            ? 'Synchronisation temps réel active'
                            : 'Synchronisation temps réel (Mode local)',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  state.isCloudSynced
                      ? 'Connecté à Supabase PostgreSQL + Realtime. Chaque ajout ou cochage est partagé instantanément.'
                      : 'Ajoutez vos clés dans supabase_config.json pour activer la sync multi-téléphones et Google Sign-In.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: state.isCloudSynced
                        ? () => controller.refreshFromCloud(showToast: true)
                        : controller.simulateRemoteMemberAddition,
                    icon: Icon(
                      state.isCloudSynced
                          ? Icons.sync_rounded
                          : Icons.person_add_alt_1_rounded,
                      size: 18,
                    ),
                    label: Text(
                      state.isCloudSynced
                          ? 'Forcer la synchronisation'
                          : 'Simuler un ajout par l’autre membre',
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: entitlements.isPro
                  ? LinearGradient(
                      colors: [cs.primaryContainer, cs.surface],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: entitlements.isPro ? null : cs.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: entitlements.isPro
                    ? cs.primary.withValues(alpha: 0.6)
                    : cs.outline.withValues(alpha: 0.75),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: entitlements.isPro ? cs.primary : cs.surfaceContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        entitlements.isPro ? 'PLAN PRO' : 'PLAN FREE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: entitlements.isPro
                              ? cs.onPrimary
                              : cs.onSurface.withValues(alpha: 0.75),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Prêt pour RevenueCat',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: cs.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '• Listes actives : ${entitlements.maxActiveLists}\n'
                  '• Membres par foyer : ${entitlements.maxMembersPerHousehold}\n'
                  '• Rayons personnalisés : ${entitlements.customCategoriesEnabled ? 'Inclus' : 'Pro'}\n'
                  '• Historique illimité : ${entitlements.unlimitedHistoryEnabled ? 'Inclus' : 'Pro'}',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.55,
                    color: cs.onSurface.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: controller.toggleSubscriptionPreview,
                    child: Text(
                      entitlements.isPro
                          ? 'Revenir en aperçu Free'
                          : 'Tester l’aperçu Plan Pro',
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => const InstallPromptSheet(),
              ),
              icon: const Icon(Icons.install_mobile_rounded, size: 18),
              label: const Text('Installer sur Android / iPhone'),
            ),
          ),

          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (!state.isCloudSynced) ...[
                TextButton.icon(
                  onPressed: () async {
                    await controller.resetDemoData();
                  },
                  icon: const Icon(Icons.restore_rounded, size: 17, color: AppColors.warning),
                  label: const Text(
                    'Réinitialiser démo',
                    style: TextStyle(color: AppColors.warning, fontSize: 12.5),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              TextButton.icon(
                onPressed: () => _confirmDeleteAccount(context, ref),
                icon: const Icon(Icons.delete_forever_outlined, size: 17, color: AppColors.danger),
                label: const Text(
                  'Supprimer le compte',
                  style: TextStyle(color: AppColors.danger, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ],
        ),
      ),
    );
  }
}
