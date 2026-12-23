import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/invite_link_service.dart';
import '../../../data/repositories/supabase_shopping_repository.dart';
import '../../shopping/state/shopping_controller.dart';
import '../state/auth_controller.dart';

/// Étape d'onboarding juste après l'inscription : créer ou rejoindre un foyer.
class HouseholdOnboardingScreen extends ConsumerStatefulWidget {
  const HouseholdOnboardingScreen({super.key});

  @override
  ConsumerState<HouseholdOnboardingScreen> createState() =>
      _HouseholdOnboardingScreenState();
}

class _HouseholdOnboardingScreenState
    extends ConsumerState<HouseholdOnboardingScreen> {
  bool _joining = false;
  bool _requestSent = false;
  final _householdCtrl = TextEditingController(text: 'Mon Foyer');
  final _codeCtrl = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final inviteParam = InviteLinkService.pendingCode ??
        Uri.base.queryParameters['invite']?.trim().toUpperCase();
    if (inviteParam != null && inviteParam.length >= 4) {
      _joining = true;
      _codeCtrl.text = inviteParam;
    }
  }

  @override
  void dispose() {
    _householdCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final shopping = ref.read(shoppingControllerProvider.notifier);
    final auth = ref.read(authControllerProvider.notifier);
    final client = SupabaseConfig.clientOrNull;

    if (client != null) {
      final syncService = SupabaseSyncService(client);
      try {
        if (_joining) {
          final code = _codeCtrl.text.trim().toUpperCase();
          if (code.length < 4) {
            setState(() => _error = 'Saisissez un code d’invitation valide.');
            return;
          }
          await syncService.requestJoinHouseholdByCode(code);
          await InviteLinkService.clear();
          if (!mounted) return;
          setState(() {
            _requestSent = true;
            _error = null;
          });
          return;
        } else {
          final name = _householdCtrl.text.trim();
          if (name.isEmpty) {
            setState(() => _error = 'Donnez un nom à votre foyer.');
            return;
          }
          await syncService.createHouseholdWithStarterList(name);
        }
        await shopping.refreshFromCloud();
        await auth.completeOnboarding();
      } catch (e) {
        if (!mounted) return;
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
      return;
    }

    if (_joining) {
      final code = _codeCtrl.text.trim().toUpperCase();
      final currentCode =
          ref.read(shoppingControllerProvider).snapshot.household.inviteCode;
      if (code.isEmpty || code != currentCode.toUpperCase()) {
        setState(() {
          _error = 'Code invalide. Essayez "$currentCode" pour rejoindre le foyer de démo.';
        });
        return;
      }
      await auth.completeOnboarding();
    } else {
      final name = _householdCtrl.text.trim();
      if (name.isEmpty) {
        setState(() => _error = 'Donnez un nom à votre foyer.');
        return;
      }
      shopping.renameHousehold(name);
      await auth.completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final account = ref.watch(authControllerProvider).currentAccount;
    final inviteDemo =
        ref.watch(shoppingControllerProvider).snapshot.household.inviteCode;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(Icons.home_rounded, size: 30, color: cs.primary),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Bienvenue ${account?.displayName ?? ''} !',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 25),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Configurez votre espace de courses partagé en une étape.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 22),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.add_home_rounded, size: 17),
                        label: Text('Créer un foyer'),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.group_add_rounded, size: 17),
                        label: Text('Rejoindre'),
                      ),
                    ],
                    selected: {_joining},
                    onSelectionChanged: (s) => setState(() {
                      _joining = s.first;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 18),
                  if (!_joining)
                    TextField(
                      controller: _householdCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nom de votre foyer',
                        hintText: 'Ex: Appartement Lyon, Maison…',
                        prefixIcon: Icon(Icons.home_outlined),
                      ),
                    )
                  else ...[
                    TextField(
                      controller: _codeCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: 'Code d’invitation (6 caractères)',
                        hintText: ref.watch(authControllerProvider).isCloudMode
                            ? 'Ex: A7K92M'
                            : 'Ex: $inviteDemo',
                        prefixIcon: const Icon(Icons.vpn_key_outlined),
                      ),
                    ),
                    if (!ref.watch(authControllerProvider).isCloudMode &&
                        inviteDemo.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Code du foyer existant en local : $inviteDemo',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ],
                  if (_requestSent) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: cs.primary.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.mark_email_read_rounded, color: cs.primary),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Demande envoyée ! Dès que le propriétaire accepte votre code dans « Mon compte », vous rejoindrez automatiquement le foyer.',
                              style: TextStyle(fontSize: 12.5, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: TextStyle(color: cs.error, fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: _finish,
                    icon: Icon(
                      _joining
                          ? Icons.send_rounded
                          : Icons.arrow_forward_rounded,
                    ),
                    label: Text(
                      _joining
                          ? (_requestSent
                              ? 'Renvoyer la demande'
                              : 'Envoyer la demande')
                          : 'Commencer mes courses',
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  if (!ref.watch(authControllerProvider).isCloudMode)
                    TextButton(
                      onPressed: () =>
                          ref.read(authControllerProvider.notifier).completeOnboarding(),
                      child: const Text('Passer cette étape'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
