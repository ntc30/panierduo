import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/invite_link_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../shopping/state/shopping_controller.dart';
import '../state/auth_controller.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  bool _isSignUp = true;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;
  bool _isSuccessMessage = false;
  String _selectedColor = '#10B981';

  bool _looksLikeSuccess(String msg) {
    final lower = msg.toLowerCase();
    return lower.contains('compte créé') ||
        lower.contains('vérifiez votre boîte') ||
        lower.contains('email de réinitialisation envoyé') ||
        lower.contains('invitation');
  }

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  static const _memberColors = [
    '#10B981',
    '#38BDF8',
    '#F59E0B',
    '#F472B6',
    '#A78BFA',
    '#FB7185',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    final auth = ref.read(authControllerProvider.notifier);
    final shopping = ref.read(shoppingControllerProvider.notifier);

    String? err;
    if (_isSignUp) {
      err = await auth.signUp(
        displayName: _nameCtrl.text,
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        colorHex: _selectedColor,
      );
      if (err == null) {
        final account = ref.read(authControllerProvider).currentAccount;
        if (account != null) {
          shopping.syncAuthenticatedUser(
            userId: account.userId,
            displayName: account.displayName,
            email: account.email,
            colorHex: account.colorHex,
          );
        }
      }
    } else {
      err = await auth.signIn(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
      );
      if (err == null) {
        final account = ref.read(authControllerProvider).currentAccount;
        if (account != null) {
          shopping.syncAuthenticatedUser(
            userId: account.userId,
            displayName: account.displayName,
            email: account.email,
            colorHex: account.colorHex,
          );
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _submitting = false;
      _error = err;
      _isSuccessMessage = err != null && _looksLikeSuccess(err);
    });
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    final err = await ref.read(authControllerProvider.notifier).signInWithGoogle();
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (err != null) {
        _error = err;
        _isSuccessMessage = false;
      }
    });
  }

  void _showForgotPassword() {
    final resetCtrl = TextEditingController(text: _emailCtrl.text);
    final isCloud = ref.read(authControllerProvider).isCloudMode;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mot de passe oublié'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isCloud
                  ? 'Saisissez votre adresse email pour recevoir un lien de réinitialisation.'
                  : 'En mode démo local, vous pouvez vérifier si le compte existe.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: resetCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email du compte',
                hintText: isCloud ? 'nom@exemple.fr' : 'camille@panierduo.fr',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
          FilledButton(
            onPressed: () async {
              final msg = await ref
                  .read(authControllerProvider.notifier)
                  .sendPasswordReset(resetCtrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    msg ?? 'Email de réinitialisation envoyé ! Vérifiez votre boîte mail.',
                  ),
                ),
              );
            },
            child: Text(isCloud ? 'Envoyer' : 'Vérifier'),
          ),
        ],
      ),
    );
  }

  void _showOAuthNotice(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Connexion $provider prête à être activée via Supabase Auth (clé projet requise).',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isCloud = ref.watch(authControllerProvider.select((a) => a.isCloudMode));

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo + Titre
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: cs.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.shopping_cart_rounded,
                          color: cs.onPrimary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'SmartPanier',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  if (InviteLinkService.pendingCode != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.group_add_rounded,
                            color: AppColors.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Invitation détectée (code ${InviteLinkService.pendingCode}). Connectez-vous pour rejoindre le foyer !',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Text(
                    _isSignUp
                        ? 'Créez votre compte'
                        : 'Bon retour !',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 26),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isSignUp
                        ? 'Partagez vos listes en temps réel et ne ratez plus jamais un article.'
                        : 'Connectez-vous pour retrouver vos listes et votre foyer.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 22),

                  // Bascule Inscription / Connexion
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: cs.outline),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _AuthTab(
                            label: 'Créer un compte',
                            selected: _isSignUp,
                            onTap: () => setState(() {
                              _isSignUp = true;
                              _error = null;
                            }),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: _AuthTab(
                            label: 'Connexion',
                            selected: !_isSignUp,
                            onTap: () => setState(() {
                              _isSignUp = false;
                              _error = null;
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  if (_isSignUp) ...[
                    TextField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Prénom',
                        hintText: 'Ex: Emma, Thomas…',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Votre couleur dans le foyer',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: _memberColors.map((hex) {
                        final color = AppColors.fromHex(hex);
                        final selected = _selectedColor == hex;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedColor = hex),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 32,
                            height: 32,
                            margin: const EdgeInsets.only(right: 10),
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: selected
                                  ? Border.all(color: cs.onSurface, width: 3)
                                  : null,
                            ),
                            child: selected
                                ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                  ],

                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      hintText: 'nom@exemple.fr',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: _obscurePassword,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Mot de passe',
                      hintText: _isSignUp ? 'Au moins 6 caractères' : 'Votre mot de passe',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                  ),

                  if (!_isSignUp)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _showForgotPassword,
                        child: const Text('Mot de passe oublié ?'),
                      ),
                    )
                  else
                    const SizedBox(height: 14),

                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: (_isSuccessMessage ? AppColors.primary : AppColors.danger)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (_isSuccessMessage ? AppColors.primary : AppColors.danger)
                              .withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isSuccessMessage
                                ? Icons.check_circle_outline_rounded
                                : Icons.error_outline_rounded,
                            size: 18,
                            color: _isSuccessMessage
                                ? AppColors.primary
                                : AppColors.danger,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: _isSuccessMessage
                                    ? AppColors.primary
                                    : AppColors.danger,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _isSignUp ? 'Créer mon compte' : 'Se connecter',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                  ),

                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'ou continuer avec',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _submitting ? null : _signInWithGoogle,
                          icon: const Icon(Icons.g_mobiledata_rounded, size: 22),
                          label: const Text('Google'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showOAuthNotice('Apple'),
                          icon: const Icon(Icons.apple_rounded, size: 20),
                          label: const Text('Apple'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),
                  if (isCloud)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.cloud_done_rounded, size: 15, color: cs.primary),
                        const SizedBox(width: 6),
                        Text(
                          'Synchronisation cloud Supabase active',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    )
                  else
                    // Accès rapide démo (idéal pour test immédiat sans clés Supabase)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cs.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: cs.outline.withValues(alpha: 0.7)),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Mode local • Démo : camille@panierduo.fr / demo1234',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11.5),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.tonalIcon(
                              onPressed: () async {
                                await ref.read(authControllerProvider.notifier).signInDemo();
                                final acc = ref.read(authControllerProvider).currentAccount;
                                if (acc != null) {
                                  ref.read(shoppingControllerProvider.notifier).syncAuthenticatedUser(
                                        userId: acc.userId,
                                        displayName: acc.displayName,
                                        email: acc.email,
                                        colorHex: acc.colorHex,
                                      );
                                }
                              },
                              icon: const Icon(Icons.flash_on_rounded, size: 17),
                              label: const Text('Entrer directement (Démo Camille)'),
                            ),
                          ),
                        ],
                      ),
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

class _AuthTab extends StatelessWidget {
  const _AuthTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? cs.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? cs.onPrimary : cs.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}
