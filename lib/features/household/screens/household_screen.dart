import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/themed_background.dart';
import '../../../data/models/household.dart';
import '../../auth/state/auth_controller.dart';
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
      body: ListView(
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
              ],
            ),
          ),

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
                      ? ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            m.role.isChild ? 'Enfant' : 'Adulte',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                          selected: m.role.isChild,
                          selectedColor: AppColors.warning.withValues(alpha: 0.25),
                          onSelected: (_) => controller.updateMemberRole(
                            user.id,
                            m.role.isChild
                                ? HouseholdRole.member
                                : HouseholdRole.child,
                          ),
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
    );
  }
}
