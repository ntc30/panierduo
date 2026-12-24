import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/platform/ai_prompt_builder.dart';
import '../../../core/platform/clipboard_helper.dart';
import '../../../core/platform/image_export_helper.dart';
import '../../../core/platform/voice_dictation.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/ai_meal_profile.dart';
import '../../../data/models/ai_request.dart';
import '../../../data/models/recipe.dart';
import '../../catalog/widgets/category_section_header.dart';
import '../../shopping/state/shopping_controller.dart';
import '../../shopping/widgets/item_photo_widgets.dart';
import '../widgets/recipe_cover_image.dart';
import 'recipe_detail_screen.dart';

const _aiGradient = LinearGradient(
  colors: [Color(0xFF7C3AED), Color(0xFF4F46E5), Color(0xFFD97706)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

const _aiSoftGradient = LinearGradient(
  colors: [Color(0x1F7C3AED), Color(0x1F4F46E5), Color(0x1FD97706)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// Onglet dédié « IA » (workflow humain-dans-la-boucle sans coût d'API).
/// - Tous les utilisateurs : envoi des 3 demandes Top 3 + suivi « En attente de traitement ».
/// - Admin uniquement (`jadesteban@gmail.com`) : onglet Admin (copie prompt complet + collage JSON).
class AiScreen extends ConsumerStatefulWidget {
  const AiScreen({super.key, this.onOpenShoppingList});

  final VoidCallback? onOpenShoppingList;

  @override
  ConsumerState<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends ConsumerState<AiScreen>
    with SingleTickerProviderStateMixin {
  AiRequestType _selectedType = AiRequestType.mealPlan;
  final _inputCtrl = TextEditingController();
  final _inputFocus = FocusNode();
  final _likesCtrl = TextEditingController();
  String? _selectedListId;
  String? _photoUrl;
  bool _createNewListForRecipe = true;
  bool _onlyMissingIcons = true;
  bool _submitting = false;
  bool _isDictating = false;
  bool _profileExpanded = false;
  String _dictationBaseText = '';
  String? _loadedProfileHouseholdId;
  AiMealProfile _mealProfile = const AiMealProfile();
  int _sectionIndex = 0; // 0 = Demandes IA, 1 = Mes recettes, 2 = Admin (admin only)
  bool _receiptSelectionMode = false;
  final Set<String> _selectedReceiptIds = {};
  final Set<AiRequestType> _collapsedRequestTypes = {};

  void _toggleReceiptSelection(String id) {
    setState(() {
      if (_selectedReceiptIds.contains(id)) {
        _selectedReceiptIds.remove(id);
      } else {
        _selectedReceiptIds.add(id);
      }
      _receiptSelectionMode = _selectedReceiptIds.isNotEmpty;
    });
  }

  void _exitReceiptSelection() {
    setState(() {
      _receiptSelectionMode = false;
      _selectedReceiptIds.clear();
    });
  }

  Future<void> _generateListFromReceiptScans(List<AiRequest> chosen) async {
    if (chosen.isEmpty) return;
    final defaultName = AiRequest.suggestReceiptListName(chosen);
    final nameCtrl = TextEditingController(text: defaultName);
    final confirmedName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          chosen.length == 1
              ? 'Générer la liste du ticket'
              : 'Liste globale (${chosen.length} tickets)',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              chosen.length == 1
                  ? 'Tous les articles de ce ticket seront ajoutés dans une nouvelle liste (sans dupliquer votre catalogue).'
                  : 'Les articles des ${chosen.length} tickets seront fusionnés intelligemment dans une seule liste (sans dupliquer votre catalogue).',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nom de la liste',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(
              ctx,
              nameCtrl.text.trim().isEmpty ? defaultName : nameCtrl.text.trim(),
            ),
            icon: const Icon(Icons.playlist_add_rounded, size: 18),
            label: const Text('Créer'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    if (confirmedName == null || !mounted) return;

    ref
        .read(shoppingControllerProvider.notifier)
        .createShoppingListFromReceiptScans(
          chosen,
          customName: confirmedName,
        );
    _exitReceiptSelection();
    widget.onOpenShoppingList?.call();
  }

  List<({String label, String text})> _buildMealExamples(AiMealProfile p) {
    final styleText = p.preferences.isNotEmpty
        ? ' dans le style ${p.preferences.map((e) => e.toLowerCase()).join(', ')}'
        : '';
    final constraints = p.buildConstraintSentence();
    final extra = constraints.isNotEmpty ? ' $constraints' : '';
    final shortConstraints = [
      if (p.allergies.isNotEmpty)
        'sans ${p.allergies.map((a) => a.toLowerCase()).join(', ')}',
      if (p.likesAndDislikes.trim().isNotEmpty)
        'goûts/à éviter : ${p.likesAndDislikes.trim()}',
    ].join(', ');
    final adaptParen = shortConstraints.isNotEmpty ? ', $shortConstraints' : '';

    return [
      (
        label: '🍽️ 5 repas (${p.totalPeople} pers.)',
        text: 'Fais-moi 5 repas simples pour ${p.peopleLabel}$styleText.$extra',
      ),
      (
        label: '🧊 J’ai ça dans le frigo',
        text:
            'J’ai ça dans le frigo : . Propose-moi des idées de repas pour ${p.peopleLabel}$styleText$adaptParen et ajoute uniquement ce qu’il manque.',
      ),
      (
        label: '⏱️ Express 20 min',
        text:
            'Propose-moi 3 dîners rapides en 20 minutes pour ${p.peopleLabel}$styleText.$extra',
      ),
      (
        label: '🥗 Léger & équilibré',
        text:
            'Fais-moi 4 repas légers et équilibrés pour ${p.peopleLabel}$styleText.$extra',
      ),
      (
        label: '📋 Coller ma recette',
        text: 'Voici ma recette (à adapter pour ${p.peopleLabel}$adaptParen) :\n',
      ),
    ];
  }

  Future<void> _ensureMealProfileLoaded(String householdId) async {
    if (_loadedProfileHouseholdId == householdId) return;
    _loadedProfileHouseholdId = householdId;
    final loaded = await AiMealProfile.load(householdId);
    if (!mounted) return;
    setState(() {
      _mealProfile = loaded;
      _likesCtrl.text = loaded.likesAndDislikes;
    });
  }

  void _updateMealProfile(AiMealProfile next) {
    final hhId = ref.read(shoppingControllerProvider).snapshot.household.id;
    setState(() => _mealProfile = next);
    AiMealProfile.save(hhId, next);
  }

  static const _bulkExamples = [
    (
      label: '🛒 Essentiels',
      text:
          '2 L lait demi-écrémé, 6 œufs bio, 1 pain au levain, 1 kg pommes, pâtes complètes, beurre doux',
    ),
    (
      label: '💊 Pharmacie',
      text: 'Doliprane 500mg, sérum physiologique, pansements, spray nasal (Pharmacie)',
    ),
    (
      label: '🥂 Apéro amis',
      text: 'Chips, olives vertes, houmous, crackers, saucisson sec, 2 bouteilles jus d’orange, eau pétillante',
    ),
    (
      label: '🔥 Barbecue 6 pers.',
      text: '6 saucisses, 6 merguez, 2 courgettes, 3 poivrons, pain baguette, moutarde, ketchup, charbon',
    ),
    (
      label: '🥐 Brunch dimanche',
      text: 'Croissants, pain au chocolat, 12 œufs, bacon, avocats, confiture fraise, jus d’orange frais, café',
    ),
    (
      label: '🧹 Ménage & maison',
      text: 'Lessive liquide, éponges, liquide vaisselle, sacs poubelle 50L, papier toilette, essuie-tout',
    ),
    (
      label: '👶 Bébé',
      text: 'Couches, lingettes, lait infantile, compotes pomme, petits pots légumes (Pharmacie / Supermarché)',
    ),
  ];

  @override
  void dispose() {
    VoiceDictation.stop();
    _inputCtrl.dispose();
    _inputFocus.dispose();
    _likesCtrl.dispose();
    super.dispose();
  }

  void _applyExamplePrompt(String template) {
    final current = _inputCtrl.text.trim();
    final next = current.isEmpty ? template : '$current\n$template';
    setState(() {
      _inputCtrl.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(
          offset: next.contains(': .') ? next.indexOf(': .') + 2 : next.length,
        ),
      );
    });
    _inputFocus.requestFocus();
  }

  Future<void> _toggleDictation() async {
    if (_isDictating) {
      VoiceDictation.stop();
      if (mounted) setState(() => _isDictating = false);
      return;
    }
    if (!VoiceDictation.isSupported) {
      _inputFocus.requestFocus();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 3),
            content: Text(
              'Appuyez sur le micro 🎙️ du clavier de votre téléphone pour dicter.',
            ),
          ),
        );
      }
      return;
    }
    _dictationBaseText = _inputCtrl.text.trim();
    setState(() => _isDictating = true);
    await VoiceDictation.start(
      onTranscript: (spoken) {
        if (!mounted) return;
        final combined = _dictationBaseText.isEmpty
            ? spoken
            : '$_dictationBaseText $spoken';
        setState(() {
          _inputCtrl.value = TextEditingValue(
            text: combined,
            selection: TextSelection.collapsed(offset: combined.length),
          );
        });
      },
      onError: (msg) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.warning,
            content: Text(msg),
          ),
        );
      },
      onEnd: () {
        if (mounted) setState(() => _isDictating = false);
      },
    );
  }

  String _hintForType(AiRequestType type) => switch (type) {
        AiRequestType.mealPlan =>
          'Collez votre recette, ajoutez une photo (livre/capture) ou demandez une idée : ex. « Lasagnes maison pour 4 personnes » ou « Dîner rapide sans lactose »…',
        AiRequestType.bulkText =>
          'Collez ici une liste SMS/WhatsApp/note ou dictez : ex. « 2L lait, 6 œufs bio, Doliprane (Pharmacie), pâtes Panzani »…',
        AiRequestType.receiptScan =>
          'Ex : Ticket Carrefour d’hier pour mettre à jour les prix et les marques (ajoutez la photo ci-dessous).',
        AiRequestType.enrichIcons =>
          'Tous vos articles sélectionnés seront envoyés automatiquement pour recevoir un bel emoji.',
      };

  Future<void> _pickPhoto() async {
    final dataUrl = await pickItemPhotoWithSheet(
      context,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 72,
    );
    if (dataUrl != null && mounted) {
      setState(() => _photoUrl = dataUrl);
    }
  }

  Future<void> _submit() async {
    final controller = ref.read(shoppingControllerProvider.notifier);
    final state = ref.read(shoppingControllerProvider);

    String submittedText = _inputCtrl.text;
    if (_selectedType == AiRequestType.enrichIcons) {
      final candidates = state.snapshot.products.where((p) {
        if (!_onlyMissingIcons) return true;
        return p.iconEmoji == null || p.iconEmoji!.trim().isEmpty;
      }).toList();
      if (candidates.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.primary,
            content: Text('Tous vos articles ont déjà une icône ! Décochez le filtre pour toutes les améliorer.'),
          ),
        );
        return;
      }
      submittedText = candidates.map((p) => '- ${p.name}').join('\n');
    }

    final isIcons = _selectedType == AiRequestType.enrichIcons;
    final createNew =
        _selectedType == AiRequestType.mealPlan && _createNewListForRecipe;
    final targetListId = (createNew || isIcons)
        ? null
        : (_selectedListId ?? state.activeList?.id);

    setState(() => _submitting = true);
    final err = await controller.submitAiRequest(
      type: _selectedType,
      inputText: submittedText,
      listId: targetListId,
      photoUrl: isIcons ? null : _photoUrl,
      createNewList: createNew,
      mealProfileContext: _selectedType == AiRequestType.mealPlan
          ? _mealProfile.toPromptContextBlock()
          : null,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.danger,
          content: Text(err),
        ),
      );
      return;
    }

    _inputCtrl.clear();
    setState(() => _photoUrl = null);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.primary,
        content: Text('Demande envoyée ! Statut : En attente de traitement.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shoppingControllerProvider);
    final cs = Theme.of(context).colorScheme;
    final isAdmin = state.isAiAdmin;
    final pendingCount = state.pendingAiRequestsCount;
    final recipeCount = state.sortedRecipes.length;

    if (_loadedProfileHouseholdId != state.snapshot.household.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureMealProfileLoaded(state.snapshot.household.id);
      });
    }

    if (!isAdmin && _sectionIndex == 2) {
      _sectionIndex = 0;
    }

    final activeLists = state.activeLists;
    final effectiveListId =
        (_selectedListId != null && activeLists.any((l) => l.id == _selectedListId))
            ? _selectedListId
            : state.activeList?.id;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // En-tête premium SmartPanier IA
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: _aiGradient,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'SmartPanier IA',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'PREMIUM',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Repas, ajout rapide & scan ticket — avec icônes emoji automatiques.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Sélecteur Demandes IA / Mes recettes / Admin (Admin STRICTEMENT visible pour jadesteban@gmail.com)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: cs.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.outline.withValues(alpha: 0.6)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SegmentButton(
                        label: 'Demandes',
                        icon: Icons.auto_awesome_outlined,
                        selected: _sectionIndex == 0,
                        onTap: () => setState(() => _sectionIndex = 0),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _SegmentButton(
                        label: 'Recettes',
                        count: recipeCount,
                        icon: Icons.menu_book_rounded,
                        selected: _sectionIndex == 1,
                        onTap: () => setState(() => _sectionIndex = 1),
                      ),
                    ),
                    if (isAdmin) ...[
                      const SizedBox(width: 4),
                      Expanded(
                        child: _SegmentButton(
                          label: 'Admin',
                          count: pendingCount,
                          icon: Icons.admin_panel_settings_outlined,
                          selected: _sectionIndex == 2,
                          highlightBadge: pendingCount > 0,
                          onTap: () => setState(() => _sectionIndex = 2),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            Expanded(
              child: _sectionIndex == 1
                  ? _RecipesListView(
                      recipes: state.sortedRecipes,
                      onOpenShoppingList: widget.onOpenShoppingList,
                    )
                  : ((isAdmin && _sectionIndex == 2)
                      ? _AdminRequestsView(requests: state.allAiRequests)
                      : Builder(
                          builder: (context) {
                            final scans = state.completedReceiptScans;
                            _selectedReceiptIds
                                .removeWhere((id) => !scans.any((s) => s.id == id));
                            final allScansSelected = scans.isNotEmpty &&
                                scans.every((s) => _selectedReceiptIds.contains(s.id));
                            final selectedScans = scans
                                .where((s) => _selectedReceiptIds.contains(s.id))
                                .toList();
                            return Stack(
                              children: [
                                ListView(
                                  padding: EdgeInsets.fromLTRB(
                                    16,
                                    4,
                                    16,
                                    selectedScans.isNotEmpty ? 96 : 32,
                                  ),
                                  children: [
                        Text(
                          'Que voulez-vous préparer ?',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),

                        // Grille 2x2 des 4 types de demandes IA
                        Row(
                          children: [
                            Expanded(
                              child: _TypeCard(
                                type: AiRequestType.mealPlan,
                                selected: _selectedType == AiRequestType.mealPlan,
                                onTap: () => setState(
                                  () => _selectedType = AiRequestType.mealPlan,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _TypeCard(
                                type: AiRequestType.bulkText,
                                selected: _selectedType == AiRequestType.bulkText,
                                onTap: () => setState(
                                  () => _selectedType = AiRequestType.bulkText,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _TypeCard(
                                type: AiRequestType.receiptScan,
                                selected:
                                    _selectedType == AiRequestType.receiptScan,
                                onTap: () => setState(
                                  () => _selectedType = AiRequestType.receiptScan,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _TypeCard(
                                type: AiRequestType.enrichIcons,
                                selected:
                                    _selectedType == AiRequestType.enrichIcons,
                                onTap: () => setState(
                                  () => _selectedType = AiRequestType.enrichIcons,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Formulaire d'envoi
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: const Color(0xFF7C3AED).withValues(alpha: 0.25),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    _selectedType.emoji,
                                    style: const TextStyle(fontSize: 18),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _selectedType.label,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (_selectedType == AiRequestType.mealPlan) ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: _aiSoftGradient,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '3 façons : collez le texte d’une recette, ajoutez une photo (livre / capture) ou demandez une idée à l’IA. Ça génère la liste de courses ET enregistre la fiche dans « Mes recettes ».',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.32,
                                      color: cs.onSurface.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Material(
                                  color: Colors.transparent,
                                  child: SwitchListTile.adaptive(
                                    contentPadding: EdgeInsets.zero,
                                    dense: true,
                                    title: const Text(
                                      'Créer une nouvelle liste dédiée',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: const Text(
                                      'Générée automatiquement au traitement (sans dupliquer vos articles existants).',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                    value: _createNewListForRecipe,
                                    onChanged: (v) =>
                                        setState(() => _createNewListForRecipe = v),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _MealProfileCard(
                                  profile: _mealProfile,
                                  expanded: _profileExpanded,
                                  likesCtrl: _likesCtrl,
                                  onToggleExpanded: () => setState(
                                    () => _profileExpanded = !_profileExpanded,
                                  ),
                                  onChanged: _updateMealProfile,
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (_selectedType == AiRequestType.bulkText) ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: _aiSoftGradient,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'Copiez-collez une liste (SMS, WhatsApp, note), dictez-la ou choisissez un exemple rapide ci-dessous : chaque article est trié par rayon avec quantités, magasins et icônes.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.32,
                                      color: cs.onSurface.withValues(alpha: 0.85),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (_selectedType == AiRequestType.receiptScan) ...[
                                const _ReceiptPreviewBanner(),
                                const SizedBox(height: 10),
                              ],
                              if (_selectedType == AiRequestType.enrichIcons) ...[
                                Builder(
                                  builder: (context) {
                                    final totalProducts =
                                        state.snapshot.products.length;
                                    final missingIcons = state.snapshot.products
                                        .where((p) =>
                                            p.iconEmoji == null ||
                                            p.iconEmoji!.trim().isEmpty)
                                        .length;
                                    final selectedCount = _onlyMissingIcons
                                        ? missingIcons
                                        : totalProducts;
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            gradient: _aiSoftGradient,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                '✨ Des icônes emoji pour tous vos articles',
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'En 1 clic, nous récupérons les articles de votre catalogue pour attribuer une jolie icône adaptée à chacun (sans rien ajouter à vos listes).',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  height: 1.34,
                                                  color: cs.onSurface
                                                      .withValues(alpha: 0.82),
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 6,
                                                children: [
                                                  _CardMiniChip(
                                                    label:
                                                        '📦 $totalProducts articles',
                                                  ),
                                                  _CardMiniChip(
                                                    label:
                                                        '✨ $missingIcons sans icône',
                                                    accent: const Color(
                                                      0xFF6D28D9,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Material(
                                          color: Colors.transparent,
                                          child: SwitchListTile.adaptive(
                                            contentPadding: EdgeInsets.zero,
                                            dense: true,
                                            title: const Text(
                                              'Seulement les articles sans icône',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            subtitle: Text(
                                              selectedCount > 0
                                                  ? '$selectedCount article${selectedCount > 1 ? 's' : ''} seront envoyés automatiquement.'
                                                  : 'Décochez pour régénérer / améliorer toutes les icônes.',
                                              style:
                                                  const TextStyle(fontSize: 11.5),
                                            ),
                                            value: _onlyMissingIcons,
                                            onChanged: (v) => setState(
                                              () => _onlyMissingIcons = v,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                              if (activeLists.isNotEmpty &&
                                  _selectedType != AiRequestType.enrichIcons &&
                                  !(_selectedType == AiRequestType.mealPlan &&
                                      _createNewListForRecipe)) ...[
                                DropdownButtonFormField<String>(
                                  initialValue: effectiveListId,
                                  decoration: const InputDecoration(
                                    labelText: 'Liste cible',
                                    isDense: true,
                                    prefixIcon: Icon(Icons.list_alt_rounded, size: 19),
                                  ),
                                  items: [
                                    for (final l in activeLists)
                                      DropdownMenuItem(
                                        value: l.id,
                                        child: Text(
                                          l.name,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) => setState(() => _selectedListId = v),
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (_selectedType == AiRequestType.mealPlan ||
                                  _selectedType == AiRequestType.bulkText) ...[
                                Text(
                                  'Exemples rapides (1 tap) :',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: cs.onSurface.withValues(alpha: 0.7),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final ex in (_selectedType ==
                                            AiRequestType.mealPlan
                                        ? _buildMealExamples(_mealProfile)
                                        : _bulkExamples))
                                      ActionChip(
                                        visualDensity: VisualDensity.compact,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        label: Text(
                                          ex.label,
                                          style: const TextStyle(fontSize: 11.5),
                                        ),
                                        onPressed: () =>
                                            _applyExamplePrompt(ex.text),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (_selectedType != AiRequestType.enrichIcons) ...[
                                TextField(
                                  controller: _inputCtrl,
                                  focusNode: _inputFocus,
                                  minLines: 3,
                                  maxLines: 6,
                                  textCapitalization: TextCapitalization.sentences,
                                  onChanged: (_) => setState(() {}),
                                  decoration: InputDecoration(
                                    labelText: _selectedType == AiRequestType.receiptScan
                                        ? 'Précisions (optionnel si photo)'
                                        : (_selectedType == AiRequestType.mealPlan
                                            ? 'Recette, envie ou idée (optionnel si photo)'
                                            : 'Collez ou écrivez votre liste de courses'),
                                    hintText: _hintForType(_selectedType),
                                    alignLabelWithHint: true,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed: _toggleDictation,
                                      style: FilledButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        backgroundColor: _isDictating
                                            ? AppColors.danger
                                                .withValues(alpha: 0.16)
                                            : null,
                                        foregroundColor: _isDictating
                                            ? AppColors.danger
                                            : null,
                                      ),
                                      icon: Icon(
                                        _isDictating
                                            ? Icons.stop_circle_rounded
                                            : Icons.mic_rounded,
                                        size: 18,
                                      ),
                                      label: Text(
                                        _isDictating
                                            ? 'Arrêter la dictée…'
                                            : 'Dicter',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                    if (_isDictating) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        'Écoute en cours…',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.danger,
                                        ),
                                      ),
                                    ],
                                    const Spacer(),
                                    if (_inputCtrl.text.isNotEmpty)
                                      TextButton.icon(
                                        onPressed: () {
                                          VoiceDictation.stop();
                                          setState(() {
                                            _isDictating = false;
                                            _inputCtrl.clear();
                                          });
                                        },
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        icon: const Icon(Icons.clear_rounded, size: 16),
                                        label: const Text(
                                          'Effacer',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                              if (_selectedType == AiRequestType.receiptScan ||
                                  _selectedType == AiRequestType.mealPlan ||
                                  _photoUrl != null) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: _photoUrl != null
                                          ? () => showItemPhotoViewer(
                                                context,
                                                title: 'Photo jointe',
                                                photoUrl: _photoUrl!,
                                                onReplace: _pickPhoto,
                                                onRemove: () =>
                                                    setState(() => _photoUrl = null),
                                              )
                                          : _pickPhoto,
                                      child: Container(
                                        width: 60,
                                        height: 60,
                                        decoration: BoxDecoration(
                                          color: cs.surfaceContainer,
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(
                                            color: cs.outline.withValues(alpha: 0.7),
                                          ),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: _photoUrl != null
                                            ? ItemPhotoImage(photoUrl: _photoUrl!)
                                            : const Icon(Icons.add_a_photo_outlined),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        _photoUrl != null
                                            ? 'Photo prête (touchez pour agrandir)'
                                            : 'Ajoutez la photo du ticket, de la recette ou du frigo.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: cs.onSurface.withValues(alpha: 0.7),
                                        ),
                                      ),
                                    ),
                                    if (_photoUrl != null)
                                      IconButton(
                                        tooltip: 'Supprimer la photo',
                                        onPressed: () =>
                                            setState(() => _photoUrl = null),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: AppColors.danger,
                                          size: 19,
                                        ),
                                      ),
                                  ],
                                ),
                              ] else if (_selectedType != AiRequestType.enrichIcons) ...[
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: _pickPhoto,
                                    icon: const Icon(Icons.add_a_photo_outlined, size: 17),
                                    label: const Text('Joindre une photo (optionnel)'),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  gradient: _aiSoftGradient,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.hourglass_top_rounded,
                                      size: 16,
                                      color: Color(0xFF7C3AED),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Votre demande sera mise en file « En attente de traitement » et vous recevrez une notification dès qu’elle sera prête.',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: cs.onSurface.withValues(alpha: 0.8),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: _aiGradient,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: FilledButton.icon(
                                    onPressed: _submitting ? null : _submit,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    icon: _submitting
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.auto_awesome_rounded, size: 19),
                                    label: Text(
                                      _submitting
                                          ? 'Envoi en cours…'
                                          : 'Envoyer la demande IA',
                                      style: const TextStyle(fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        if (scans.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Tickets scannés (${scans.length})',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              if (!_receiptSelectionMode)
                                ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(Icons.checklist_rounded, size: 15),
                                  label: const Text(
                                    'Sélectionner',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  onPressed: () =>
                                      setState(() => _receiptSelectionMode = true),
                                )
                              else ...[
                                ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    allScansSelected
                                        ? 'Aucune'
                                        : 'Tout (${scans.length})',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onPressed: () => setState(() {
                                    if (allScansSelected) {
                                      _selectedReceiptIds
                                          .removeAll(scans.map((s) => s.id));
                                    } else {
                                      _selectedReceiptIds
                                          .addAll(scans.map((s) => s.id));
                                    }
                                  }),
                                ),
                                ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(Icons.close_rounded, size: 15),
                                  label: const Text(
                                    'Quitter',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  onPressed: _exitReceiptSelection,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (final scan in scans) ...[
                            _ReceiptScanCard(
                              scan: scan,
                              selectionMode: _receiptSelectionMode,
                              isSelected: _selectedReceiptIds.contains(scan.id),
                              onToggleSelect: () => _toggleReceiptSelection(scan.id),
                              onGenerateSingle: () =>
                                  _generateListFromReceiptScans([scan]),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],

                        const SizedBox(height: 20),
                        Builder(
                          builder: (context) {
                            final myReqs = state.myAiRequests;
                            final grouped = <AiRequestType, List<AiRequest>>{};
                            for (final t in AiRequestType.values) {
                              final items = myReqs
                                  .where((r) => r.requestType == t)
                                  .toList();
                              if (items.isNotEmpty) grouped[t] = items;
                            }
                            final nonEmptyTypes = grouped.keys.toList();
                            final allCollapsed = nonEmptyTypes.isNotEmpty &&
                                nonEmptyTypes.every(
                                  (t) => _collapsedRequestTypes.contains(t),
                                );

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Mes demandes (${myReqs.length})',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ),
                                    if (nonEmptyTypes.length > 1)
                                      CollapseAllSectionsRow(
                                        allCollapsed: allCollapsed,
                                        onToggleAll: () => setState(() {
                                          if (allCollapsed) {
                                            _collapsedRequestTypes.clear();
                                          } else {
                                            _collapsedRequestTypes
                                                .addAll(nonEmptyTypes);
                                          }
                                        }),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                if (myReqs.isEmpty)
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: cs.surface.withValues(alpha: 0.75),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color:
                                            cs.outline.withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.auto_awesome_outlined,
                                          size: 32,
                                          color: cs.onSurface
                                              .withValues(alpha: 0.35),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Aucune demande IA pour le moment.',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium,
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  for (final type in nonEmptyTypes) ...[
                                    Builder(
                                      builder: (context) {
                                        final reqs = grouped[type]!;
                                        final collapsed =
                                            _collapsedRequestTypes
                                                .contains(type);
                                        final typePending = reqs
                                            .where((r) => r.isPending)
                                            .length;
                                        return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Material(
                                              color: cs.surfaceContainer
                                                  .withValues(alpha: 0.75),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                side: BorderSide(
                                                  color: cs.outline
                                                      .withValues(alpha: 0.45),
                                                ),
                                              ),
                                              clipBehavior: Clip.antiAlias,
                                              child: InkWell(
                                                onTap: () => setState(() {
                                                  if (collapsed) {
                                                    _collapsedRequestTypes
                                                        .remove(type);
                                                  } else {
                                                    _collapsedRequestTypes
                                                        .add(type);
                                                  }
                                                }),
                                                child: Padding(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 12,
                                                    vertical: 9,
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Text(
                                                        type.emoji,
                                                        style: const TextStyle(
                                                          fontSize: 17,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child: Text(
                                                          type.label,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 13.5,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                      if (typePending > 0) ...[
                                                        Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 7,
                                                            vertical: 2,
                                                          ),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: AppColors
                                                                .warning
                                                                .withValues(
                                                              alpha: 0.18,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              999,
                                                            ),
                                                          ),
                                                          child: Text(
                                                            '$typePending en attente',
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 10.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              color: Color(
                                                                0xFFB45309,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                      ],
                                                      Text(
                                                        '(${reqs.length})',
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: cs.onSurface
                                                              .withValues(
                                                            alpha: 0.55,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      AnimatedRotation(
                                                        turns: collapsed
                                                            ? -0.25
                                                            : 0,
                                                        duration:
                                                            const Duration(
                                                          milliseconds: 180,
                                                        ),
                                                        curve:
                                                            Curves.easeOutCubic,
                                                        child: const Icon(
                                                          Icons
                                                              .keyboard_arrow_down_rounded,
                                                          size: 19,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                            AnimatedSize(
                                              duration: const Duration(
                                                milliseconds: 220,
                                              ),
                                              curve: Curves.easeOutCubic,
                                              alignment: Alignment.topCenter,
                                              child: collapsed
                                                  ? const SizedBox.shrink()
                                                  : Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                        top: 8,
                                                      ),
                                                      child: Column(
                                                        children: [
                                                          for (final req
                                                              in reqs) ...[
                                                            _UserRequestCard(
                                                              request: req,
                                                            ),
                                                            const SizedBox(
                                                              height: 8,
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ),
                                            ),
                                            const SizedBox(height: 8),
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                              ],
                            );
                          },
                        ),
                                  ],
                                ),
                                if (selectedScans.isNotEmpty)
                                  Positioned(
                                    bottom: 14,
                                    left: 16,
                                    right: 16,
                                    child: Material(
                                      elevation: 10,
                                      shadowColor:
                                          Colors.black.withValues(alpha: 0.3),
                                      color: cs.surface,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(999),
                                        side: BorderSide(
                                          color: cs.primary.withValues(alpha: 0.55),
                                        ),
                                      ),
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.fromLTRB(14, 8, 8, 8),
                                        child: Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: cs.primary
                                                    .withValues(alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                '${selectedScans.length} sélectionné${selectedScans.length > 1 ? 's' : ''}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w800,
                                                  color: cs.primary,
                                                ),
                                              ),
                                            ),
                                            const Spacer(),
                                            FilledButton.icon(
                                              onPressed: () =>
                                                  _generateListFromReceiptScans(
                                                selectedScans,
                                              ),
                                              style: FilledButton.styleFrom(
                                                shape: const StadiumBorder(),
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                  vertical: 10,
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.playlist_add_rounded,
                                                size: 18,
                                              ),
                                              label: Text(
                                                selectedScans.length == 1
                                                    ? 'Générer la liste'
                                                    : 'Liste globale',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        )),
            ),
          ],
        ),
      ),
    );
  }
}

class _MealProfileCard extends StatelessWidget {
  const _MealProfileCard({
    required this.profile,
    required this.expanded,
    required this.likesCtrl,
    required this.onToggleExpanded,
    required this.onChanged,
  });

  final AiMealProfile profile;
  final bool expanded;
  final TextEditingController likesCtrl;
  final VoidCallback onToggleExpanded;
  final ValueChanged<AiMealProfile> onChanged;

  void _toggleItem(List<String> source, String item, ValueChanged<List<String>> apply) {
    final next = [...source];
    if (next.contains(item)) {
      next.remove(item);
    } else {
      next.add(item);
    }
    apply(next);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainer.withValues(alpha: 0.65),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cs.outline.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggleExpanded,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Text('👨‍👩‍👧‍👦', style: TextStyle(fontSize: 17)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Foyer, préférences & allergies',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          profile.summaryLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: cs.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.tune_rounded,
                    size: 20,
                    color: const Color(0xFF7C3AED),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: !expanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 1),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _CompactStepper(
                                label: 'Adultes',
                                value: profile.adults,
                                min: 1,
                                onChanged: (v) =>
                                    onChanged(profile.copyWith(adults: v)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _CompactStepper(
                                label: 'Enfants',
                                value: profile.children,
                                min: 0,
                                onChanged: (v) =>
                                    onChanged(profile.copyWith(children: v)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Préférences & styles',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final pref in AiMealProfile.availablePreferences)
                              FilterChip(
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                label: Text(
                                  pref,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                selected: profile.preferences.contains(pref),
                                onSelected: (_) => _toggleItem(
                                  profile.preferences,
                                  pref,
                                  (list) => onChanged(
                                    profile.copyWith(preferences: list),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Allergies & intolérances',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface.withValues(alpha: 0.8),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final all in AiMealProfile.availableAllergies)
                              FilterChip(
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                selectedColor:
                                    AppColors.danger.withValues(alpha: 0.16),
                                checkmarkColor: AppColors.danger,
                                label: Text(
                                  all,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: profile.allergies.contains(all)
                                        ? AppColors.danger
                                        : null,
                                  ),
                                ),
                                selected: profile.allergies.contains(all),
                                onSelected: (_) => _toggleItem(
                                  profile.allergies,
                                  all,
                                  (list) => onChanged(
                                    profile.copyWith(allergies: list),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: likesCtrl,
                          onChanged: (v) => onChanged(
                            profile.copyWith(likesAndDislikes: v),
                          ),
                          decoration: const InputDecoration(
                            labelText: 'On aime / à éviter (optionnel)',
                            hintText: 'Ex : pas de coriandre, adore les pâtes…',
                            isDense: true,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CompactStepper extends StatelessWidget {
  const _CompactStepper({
    required this.label,
    required this.value,
    required this.min,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outline.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: value > min ? () => onChanged(value - 1) : null,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                Icons.remove_rounded,
                size: 16,
                color: value > min
                    ? cs.onSurface
                    : cs.onSurface.withValues(alpha: 0.3),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '$value',
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onChanged(value + 1),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.add_rounded, size: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecipesListView extends ConsumerStatefulWidget {
  const _RecipesListView({
    required this.recipes,
    this.onOpenShoppingList,
  });

  final List<Recipe> recipes;
  final VoidCallback? onOpenShoppingList;

  @override
  ConsumerState<_RecipesListView> createState() => _RecipesListViewState();
}

class _RecipesListViewState extends ConsumerState<_RecipesListView> {
  bool _favoritesOnly = false;
  bool _archiveExpanded = true;
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
      if (_selectedIds.isEmpty) {
        _selectionMode = false;
      } else {
        _selectionMode = true;
      }
    });
  }

  void _exitSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _generateListFromSelected(List<Recipe> all) async {
    final chosen = all.where((r) => _selectedIds.contains(r.id)).toList();
    if (chosen.isEmpty) return;

    final defaultName = chosen.length == 1
        ? chosen.first.title
        : 'Menu ${chosen.length} repas';
    final nameCtrl = TextEditingController(text: defaultName);

    final confirmedName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          chosen.length == 1
              ? 'Générer la liste'
              : 'Liste globale (${chosen.length} recettes)',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              chosen.length == 1
                  ? 'Tous les ingrédients de cette recette seront ajoutés dans une nouvelle liste (sans dupliquer les articles du catalogue).'
                  : 'Les ingrédients des ${chosen.length} recettes seront fusionnés intelligemment dans une seule liste (sans dupliquer les articles du catalogue).',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nom de la liste',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(
              ctx,
              nameCtrl.text.trim().isEmpty ? defaultName : nameCtrl.text.trim(),
            ),
            icon: const Icon(Icons.playlist_add_rounded, size: 18),
            label: const Text('Créer'),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    if (confirmedName == null || !mounted) return;

    ref.read(shoppingControllerProvider.notifier).createShoppingListFromRecipes(
          chosen,
          customName: confirmedName,
        );
    _exitSelection();
    widget.onOpenShoppingList?.call();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final all = widget.recipes;
    if (all.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.menu_book_rounded,
                size: 46,
                color: cs.onSurface.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 10),
              Text(
                'Aucune recette pour le moment',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Envoyez une recette ou un menu (texte, photo ou idée) dans l’onglet « Demandes ». Chaque plat apparaîtra ici en jolie carte avec photo, temps et étapes !',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    // Retire les IDs supprimés si besoin
    _selectedIds.removeWhere((id) => !all.any((r) => r.id == id));

    final favCount = all.where((r) => r.isFavorite).length;
    final filtered = _favoritesOnly ? all.where((r) => r.isFavorite).toList() : all;
    final todo = filtered.where((r) => !r.isDone).toList();
    final done = filtered.where((r) => r.isDone).toList();
    final allFilteredSelected = filtered.isNotEmpty &&
        filtered.every((r) => _selectedIds.contains(r.id));

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            4,
            16,
            _selectedIds.isNotEmpty ? 96 : 36,
          ),
          children: [
            // Filtres Toutes / Favoris + bouton Sélection multiple
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    'Toutes (${all.length})',
                    style: const TextStyle(fontSize: 12),
                  ),
                  selected: !_favoritesOnly,
                  onSelected: (_) => setState(() => _favoritesOnly = false),
                ),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(
                    Icons.star_rounded,
                    size: 15,
                    color: _favoritesOnly ? Colors.white : AppColors.warning,
                  ),
                  label: Text(
                    'Favoris ($favCount)',
                    style: const TextStyle(fontSize: 12),
                  ),
                  selected: _favoritesOnly,
                  selectedColor: AppColors.warning,
                  onSelected: (_) => setState(() => _favoritesOnly = true),
                ),
                if (!_selectionMode)
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.checklist_rounded, size: 15),
                    label: const Text(
                      'Sélectionner',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () => setState(() => _selectionMode = true),
                  )
                else ...[
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      allFilteredSelected ? 'Aucune' : 'Tout (${filtered.length})',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () => setState(() {
                      if (allFilteredSelected) {
                        _selectedIds.removeAll(filtered.map((r) => r.id));
                      } else {
                        _selectedIds.addAll(filtered.map((r) => r.id));
                      }
                    }),
                  ),
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.close_rounded, size: 15),
                    label: const Text(
                      'Quitter',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: _exitSelection,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),

            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Center(
                  child: Text(
                    'Aucune recette en favori pour l’instant.\nTouchez l’étoile ⭐ d’une recette pour la retrouver ici et regénérer sa liste facilement.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
                  ),
                ),
              )
            else ...[
              for (final r in todo) ...[
                _RecipeCard(
                  recipe: r,
                  onOpenShoppingList: widget.onOpenShoppingList,
                  selectionMode: _selectionMode,
                  isSelected: _selectedIds.contains(r.id),
                  onToggleSelect: () => _toggleSelection(r.id),
                ),
                const SizedBox(height: 12),
              ],

              // Archive des recettes réalisées (en dessous, SANS texte barré)
              if (done.isNotEmpty) ...[
                const SizedBox(height: 6),
                Material(
                  color: cs.surfaceContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => setState(() => _archiveExpanded = !_archiveExpanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Recettes réalisées (${done.length})',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Icon(
                            _archiveExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: !_archiveExpanded
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                            children: [
                              for (final r in done) ...[
                                _RecipeCard(
                                  recipe: r,
                                  onOpenShoppingList: widget.onOpenShoppingList,
                                  selectionMode: _selectionMode,
                                  isSelected: _selectedIds.contains(r.id),
                                  onToggleSelect: () => _toggleSelection(r.id),
                                ),
                                const SizedBox(height: 10),
                              ],
                            ],
                          ),
                        ),
                ),
              ],
            ],
          ],
        ),

        // Barre flottante de génération de liste (1 seule ou globale multi-recettes)
        if (_selectedIds.isNotEmpty)
          Positioned(
            bottom: 14,
            left: 16,
            right: 16,
            child: Material(
              elevation: 10,
              shadowColor: Colors.black.withValues(alpha: 0.3),
              color: cs.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
                side: BorderSide(color: cs.primary.withValues(alpha: 0.55)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${_selectedIds.length} sélectionnée${_selectedIds.length > 1 ? 's' : ''}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                        ),
                      ),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: () => _generateListFromSelected(all),
                      style: FilledButton.styleFrom(
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      icon: const Icon(Icons.playlist_add_rounded, size: 18),
                      label: Text(
                        _selectedIds.length == 1
                            ? 'Générer la liste'
                            : 'Liste globale',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RecipeCard extends ConsumerWidget {
  const _RecipeCard({
    required this.recipe,
    this.onOpenShoppingList,
    this.selectionMode = false,
    this.isSelected = false,
    this.onToggleSelect,
  });

  final Recipe recipe;
  final VoidCallback? onOpenShoppingList;
  final bool selectionMode;
  final bool isSelected;
  final VoidCallback? onToggleSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final controller = ref.read(shoppingControllerProvider.notifier);
    final r = recipe;

    return Material(
      color: isSelected
          ? cs.primaryContainer.withValues(alpha: 0.25)
          : cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected
              ? cs.primary
              : (r.isDone
                  ? AppColors.primary.withValues(alpha: 0.45)
                  : cs.outline.withValues(alpha: 0.65)),
          width: isSelected ? 2.2 : (r.isDone ? 1.3 : 1),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onLongPress: onToggleSelect,
        onTap: () {
          if (selectionMode && onToggleSelect != null) {
            onToggleSelect!();
            return;
          }
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RecipeDetailScreen(
                recipe: r,
                onOpenShoppingList: onOpenShoppingList,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Vraie photo de la recette (auto-résolue via TheMealDB / Wikipédia si absente)
            SizedBox(
              height: 164,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RecipeCoverImage(recipe: r, emojiSize: 48),
                  if (selectionMode)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? cs.primary
                              : Colors.black.withValues(alpha: 0.45),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: isSelected
                            ? const Icon(
                                Icons.check_rounded,
                                size: 17,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    )
                  else if (r.isDone)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_rounded, size: 14, color: Colors.white),
                            SizedBox(width: 4),
                            Text(
                              'Faite',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: r.isFavorite
                            ? 'Retirer des favoris'
                            : 'Mettre en favori',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => controller.toggleRecipeFavorite(r.id),
                        icon: Icon(
                          r.isFavorite
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: r.isFavorite ? AppColors.warning : Colors.white,
                          size: 21,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Temps / portions / difficulté AU-DESSUS du titre de CHAQUE recette
                  if (r.prepMinutes != null ||
                      r.cookMinutes != null ||
                      r.servings != null ||
                      (r.difficulty != null && r.difficulty!.isNotEmpty)) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (r.prepMinutes != null)
                          _CardMiniChip(label: '⏱ Prépa ${r.prepMinutes} min'),
                        if (r.cookMinutes != null)
                          _CardMiniChip(label: '🔥 Cuisson ${r.cookMinutes} min'),
                        if (r.servings != null)
                          _CardMiniChip(label: '👥 ${r.servings} pers.'),
                        if (r.difficulty != null && r.difficulty!.isNotEmpty)
                          _CardMiniChip(
                            label: r.difficulty!,
                            accent: const Color(0xFF6D28D9),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],

                  // Titre (jamais barré même une fois faite)
                  Text(
                    r.title,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (r.description != null && r.description!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      r.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: cs.onSurface.withValues(alpha: 0.72),
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (r.tags.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        for (final t in r.tags.take(4))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              t,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6D28D9),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 10),
                  // Barre d'actions : Fait (archive en dessous) + Liste (régénère depuis favori)
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => controller.toggleRecipeDone(r.id),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: r.isDone ? AppColors.primary : cs.onSurface,
                          backgroundColor: r.isDone
                              ? AppColors.primary.withValues(alpha: 0.1)
                              : null,
                          side: BorderSide(
                            color: r.isDone
                                ? AppColors.primary
                                : cs.outline.withValues(alpha: 0.7),
                          ),
                        ),
                        icon: Icon(
                          r.isDone
                              ? Icons.check_circle_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 16,
                        ),
                        label: Text(
                          r.isDone ? 'Faite' : 'Marquer faite',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Spacer(),
                      FilledButton.tonalIcon(
                        onPressed: () {
                          controller.createShoppingListFromRecipe(r);
                          onOpenShoppingList?.call();
                        },
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.playlist_add_rounded, size: 17),
                        label: const Text(
                          'Liste',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardMiniChip extends StatelessWidget {
  const _CardMiniChip({required this.label, this.accent});

  final String label;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = accent ?? cs.onSurface.withValues(alpha: 0.85);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent != null
            ? accent!.withValues(alpha: 0.11)
            : cs.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.count = 0,
    this.highlightBadge = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final int count;
  final bool highlightBadge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? const Color(0xFF7C3AED) : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected
                    ? Colors.white
                    : (highlightBadge ? AppColors.warning : cs.onSurface),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : cs.onSurface,
                  ),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.25)
                        : (highlightBadge
                            ? AppColors.warning.withValues(alpha: 0.2)
                            : cs.surfaceContainer),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? Colors.white
                          : (highlightBadge ? AppColors.warning : cs.onSurface),
                    ),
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

class _ReceiptPreviewBanner extends StatelessWidget {
  const _ReceiptPreviewBanner();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: _aiSoftGradient,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mini ticket de caisse illustré avec prix
          Container(
            width: 112,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.black.withValues(alpha: 0.12)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(
                  child: Text(
                    'E.LECLERC',
                    style: TextStyle(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                      color: Colors.black87,
                    ),
                  ),
                ),
                const Divider(height: 6, thickness: 0.6, color: Colors.black26),
                const _TicketLine(name: '🥛 Lait bio', price: '1,45€'),
                const _TicketLine(name: '🍅 Tomates', price: '2,90€'),
                const _TicketLine(name: '🍝 Pâtes', price: '1,20€'),
                const Divider(height: 6, thickness: 0.6, color: Colors.black26),
                const _TicketLine(name: 'TOTAL', price: '5,55€', bold: true),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Scan ticket de caisse',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Photographiez votre ticket : nous récupérons tous les articles, prix, marques et magasin. Vous pourrez créer la liste (nom modifiable) et combiner plusieurs tickets en sélection multiple.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.32,
                    color: cs.onSurface.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketLine extends StatelessWidget {
  const _TicketLine({
    required this.name,
    required this.price,
    this.bold = false,
  });

  final String name;
  final String price;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 8,
      fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
      color: Colors.black87,
      height: 1.45,
    );
    return Row(
      children: [
        Expanded(
          child: Text(name, style: style, overflow: TextOverflow.ellipsis),
        ),
        Text(price, style: style),
      ],
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final AiRequestType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final shortTitle = switch (type) {
      AiRequestType.mealPlan => 'Recette / Repas',
      AiRequestType.bulkText => 'Texte vrac',
      AiRequestType.receiptScan => 'Scan ticket',
      AiRequestType.enrichIcons => 'Icônes articles',
    };
    return Material(
      color: selected
          ? const Color(0xFF7C3AED).withValues(alpha: 0.12)
          : cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected
              ? const Color(0xFF7C3AED)
              : cs.outline.withValues(alpha: 0.6),
          width: selected ? 1.8 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: Column(
            children: [
              Text(type.emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(height: 5),
              Text(
                shortTitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? const Color(0xFF6D28D9) : cs.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final AiRequestStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (status) {
      AiRequestStatus.pending => (
          AppColors.warning.withValues(alpha: 0.16),
          const Color(0xFFB45309),
          Icons.hourglass_top_rounded,
        ),
      AiRequestStatus.completed => (
          AppColors.primary.withValues(alpha: 0.16),
          AppColors.primary,
          Icons.check_circle_rounded,
        ),
      AiRequestStatus.rejected => (
          AppColors.danger.withValues(alpha: 0.15),
          AppColors.danger,
          Icons.cancel_rounded,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptScanCard extends StatefulWidget {
  const _ReceiptScanCard({
    required this.scan,
    required this.selectionMode,
    required this.isSelected,
    required this.onToggleSelect,
    required this.onGenerateSingle,
  });

  final AiRequest scan;
  final bool selectionMode;
  final bool isSelected;
  final VoidCallback onToggleSelect;
  final VoidCallback onGenerateSingle;

  @override
  State<_ReceiptScanCard> createState() => _ReceiptScanCardState();
}

class _ReceiptScanCardState extends State<_ReceiptScanCard> {
  bool _expanded = false;

  String _formatDate(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    return '$dd/$mm';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final scan = widget.scan;
    final items = scan.resultItems;
    final store = scan.detectedStoreName ?? 'Ticket du ${_formatDate(scan.createdAt)}';
    final total = scan.estimatedTotalPrice;

    return Material(
      color: widget.isSelected
          ? cs.primaryContainer.withValues(alpha: 0.25)
          : cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: widget.isSelected
              ? cs.primary
              : cs.outline.withValues(alpha: 0.65),
          width: widget.isSelected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onLongPress: widget.onToggleSelect,
        onTap: () {
          if (widget.selectionMode) {
            widget.onToggleSelect();
            return;
          }
          setState(() => _expanded = !_expanded);
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (widget.selectionMode) ...[
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: widget.isSelected ? cs.primary : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: widget.isSelected
                              ? cs.primary
                              : cs.outline.withValues(alpha: 0.9),
                          width: 2,
                        ),
                      ),
                      child: widget.isSelected
                          ? const Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: Colors.white,
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (scan.photoUrl != null && scan.photoUrl!.isNotEmpty) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => showItemPhotoViewer(
                        context,
                        title: store,
                        photoUrl: scan.photoUrl!,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: ItemPhotoImage(photoUrl: scan.photoUrl!),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ] else ...[
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cs.surfaceContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text('🧾', style: TextStyle(fontSize: 22)),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _CardMiniChip(
                              label:
                                  '${items.length} article${items.length > 1 ? 's' : ''}',
                            ),
                            if (total != null)
                              _CardMiniChip(
                                label: AppUnits.formatPrice(total),
                                accent: AppColors.primary,
                              ),
                            _CardMiniChip(label: _formatDate(scan.createdAt)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (!widget.selectionMode)
                    FilledButton.tonalIcon(
                      onPressed: widget.onGenerateSingle,
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      icon: const Icon(Icons.playlist_add_rounded, size: 17),
                      label: const Text(
                        'Liste',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: !_expanded
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Divider(height: 1),
                            const SizedBox(height: 8),
                            for (final raw in items) ...[
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  children: [
                                    Text(
                                      ((raw['icon'] ?? raw['icon_emoji'] ?? '🛒')
                                              .toString()
                                              .trim()
                                              .isEmpty)
                                          ? '🛒'
                                          : (raw['icon'] ?? raw['icon_emoji'])
                                              .toString()
                                              .trim(),
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        (raw['name'] ?? '').toString(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                    if (raw['price'] != null ||
                                        raw['unit_price'] != null)
                                      Text(
                                        () {
                                          final p = AppUnits.parsePrice(
                                            (raw['price'] ?? raw['unit_price'])
                                                .toString(),
                                          );
                                          return p != null
                                              ? AppUnits.formatPrice(p)
                                              : '';
                                        }(),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: cs.onSurface
                                              .withValues(alpha: 0.75),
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
              if (!widget.selectionMode) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.center,
                  child: Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: cs.onSurface.withValues(alpha: 0.45),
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

class _UserRequestCard extends ConsumerWidget {
  const _UserRequestCard({required this.request});

  final AiRequest request;

  String _formatDate(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd/$mm à $hh:$min';
  }

  Future<void> _confirmAndDelete(BuildContext context, WidgetRef ref) async {
    if (request.isPending) {
      await ref
          .read(shoppingControllerProvider.notifier)
          .deleteAiRequest(request.id);
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette demande ?'),
        content: Text(
          request.requestType == AiRequestType.receiptScan
              ? 'Ce ticket sera retiré de votre historique IA (et de « Tickets scannés »). Les articles et listes déjà créés sont conservés.'
              : 'Cette demande sera retirée de votre historique IA. Les recettes, articles et listes déjà créés sont conservés.',
          style: const TextStyle(fontSize: 13),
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
    if (confirm == true) {
      await ref
          .read(shoppingControllerProvider.notifier)
          .deleteAiRequest(request.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final state = ref.read(shoppingControllerProvider);
    final canDelete = state.isAiAdmin ||
        request.requesterUserId == state.snapshot.currentUserId;
    final listName = request.listId == null
        ? null
        : state.snapshot.lists
            .where((l) => l.id == request.listId)
            .firstOrNull
            ?.name;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(request.requestType.emoji, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  request.requestType.label,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
              _StatusBadge(status: request.status),
            ],
          ),
          if (request.inputText.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              request.inputText,
              style: TextStyle(
                fontSize: 13,
                color: cs.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ],
          if (request.photoUrl != null && request.photoUrl!.isNotEmpty) ...[
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => showItemPhotoViewer(
                context,
                title: request.requestType.label,
                photoUrl: request.photoUrl!,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 84,
                  width: 84,
                  child: ItemPhotoImage(photoUrl: request.photoUrl!),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _formatDate(request.createdAt),
                style: TextStyle(
                  fontSize: 11.5,
                  color: cs.onSurface.withValues(alpha: 0.55),
                ),
              ),
              if (listName != null)
                Text(
                  '• Liste : $listName',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cs.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              if (request.isCompleted && request.appliedCount > 0)
                Text(
                  '• ${request.appliedCount} article${request.appliedCount > 1 ? 's' : ''} ajouté${request.appliedCount > 1 ? 's' : ''}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
          if (request.adminNote != null && request.adminNote!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Note : ${request.adminNote!}',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
          if (canDelete)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _confirmAndDelete(context, ref),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 16,
                  color: AppColors.danger,
                ),
                label: Text(
                  request.isPending ? 'Annuler' : 'Supprimer',
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AdminRequestsView extends ConsumerWidget {
  const _AdminRequestsView({required this.requests});

  final List<AiRequest> requests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    if (requests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 44,
                color: cs.onSurface.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 10),
              Text(
                'Aucune demande IA à traiter.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      itemCount: requests.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _AdminRequestCard(request: requests[i]),
    );
  }
}

class _AdminRequestCard extends ConsumerStatefulWidget {
  const _AdminRequestCard({required this.request});

  final AiRequest request;

  @override
  ConsumerState<_AdminRequestCard> createState() => _AdminRequestCardState();
}

class _AdminRequestCardState extends ConsumerState<_AdminRequestCard> {
  final _jsonCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _listNameCtrl = TextEditingController();
  bool _createListFromReceipt = true;
  bool _listNameEditedManually = false;
  String? _detectedStore;
  int _detectedItemCount = 0;
  double? _detectedTotal;
  bool _applying = false;
  String? _error;

  @override
  void dispose() {
    _jsonCtrl.dispose();
    _noteCtrl.dispose();
    _listNameCtrl.dispose();
    super.dispose();
  }

  void _onJsonChanged(String raw) {
    if (widget.request.requestType != AiRequestType.receiptScan) return;
    final parsed = AiPromptBuilder.parseResultJson(raw);
    if (parsed.error != null || parsed.json == null) {
      if (_detectedItemCount != 0 || _detectedStore != null || _detectedTotal != null) {
        setState(() {
          _detectedItemCount = 0;
          _detectedStore = null;
          _detectedTotal = null;
        });
      }
      return;
    }
    final store = AiRequest.detectStoreNameFromJson(parsed.json);
    final total = AiRequest.estimateTotalFromJson(parsed.json);
    setState(() {
      _detectedItemCount = parsed.itemCount;
      _detectedStore = store;
      _detectedTotal = total;
      if (!_listNameEditedManually && store != null && store.isNotEmpty) {
        _listNameCtrl.text = store;
      }
    });
  }

  Future<void> _showPromptDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Prompt IA complet'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: SelectableText(
              widget.request.aiPrompt,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final ok = await ClipboardHelper.copy(widget.request.aiPrompt);
              if (!ctx.mounted) return;
              if (ok) {
                Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppColors.primary,
                      content: Text('Prompt IA complet copié !'),
                    ),
                  );
                }
              }
            },
            icon: const Icon(Icons.copy_all_rounded, size: 17),
            label: const Text('Copier'),
          ),
        ],
      ),
    );
  }

  Future<void> _sharePhotoAndPrompt() async {
    final url = widget.request.photoUrl;
    if (url == null || url.isEmpty) return;
    final ok = await ImageExportHelper.shareImageWithPrompt(
      url,
      prompt: widget.request.aiPrompt,
      filename: 'smartpanier-${widget.request.requestType.dbValue}.jpg',
    );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.primary,
          duration: Duration(seconds: 4),
          content: Text(
            'Photo + prompt envoyés au partage (et prompt copié en secours si besoin) !',
          ),
        ),
      );
      return;
    }
    await _copyPrompt();
  }

  Future<void> _copyPhoto() async {
    final url = widget.request.photoUrl;
    if (url == null || url.isEmpty) return;
    final ok = await ImageExportHelper.copyImageToClipboard(url);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.primary,
          content: Text('Photo copiée ! Collez-la dans votre chatbot (Ctrl+V / Coller).'),
        ),
      );
      return;
    }
    // Fallback fiable sur Android APK / HTTP local : partage ou télécharge le fichier image
    final dl = await ImageExportHelper.downloadImage(
      url,
      filename: 'smartpanier-${widget.request.requestType.dbValue}.jpg',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: dl ? AppColors.primary : AppColors.warning,
        content: Text(
          dl
              ? 'Menu de partage / téléchargement ouvert ! Enregistrez ou envoyez la photo à votre chatbot.'
              : 'Touchez la miniature pour afficher / enregistrer la photo.',
        ),
      ),
    );
  }

  Future<void> _downloadPhoto() async {
    final url = widget.request.photoUrl;
    if (url == null || url.isEmpty) return;
    final ok = await ImageExportHelper.downloadImage(
      url,
      filename: 'smartpanier-${widget.request.requestType.dbValue}.jpg',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppColors.primary : AppColors.warning,
        content: Text(
          ok
              ? 'Photo prête ! Enregistrez-la ou envoyez-la à votre chatbot.'
              : 'Impossible d’exporter automatiquement sur cette plateforme.',
        ),
      ),
    );
  }

  Future<void> _copyPrompt() async {
    final ok = await ClipboardHelper.copy(widget.request.aiPrompt);
    if (!mounted) return;
    final hasPhoto = widget.request.photoUrl != null &&
        widget.request.photoUrl!.isNotEmpty;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          duration: Duration(seconds: hasPhoto ? 5 : 3),
          content: Text(
            hasPhoto
                ? 'Prompt copié ! (Le texte et l’image ne peuvent pas être copiés en même temps : utilisez « Copier photo » ou « Télécharger » juste au-dessus pour la joindre.)'
                : 'Prompt IA complet copié ! Collez-le dans votre chatbot.',
          ),
        ),
      );
      return;
    }
    // Si le navigateur bloque la copie auto (HTTP local), ouvre le prompt sélectionnable.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.warning,
        content: Text('Copie auto bloquée sur HTTP local — sélectionnez le texte affiché.'),
      ),
    );
    await _showPromptDialog();
  }

  Future<void> _applyJson() async {
    setState(() {
      _applying = true;
      _error = null;
    });
    final isReceipt = widget.request.requestType == AiRequestType.receiptScan;
    final res = await ref
        .read(shoppingControllerProvider.notifier)
        .applyAiRequestResult(
          requestId: widget.request.id,
          rawJson: _jsonCtrl.text,
          adminNote: _noteCtrl.text,
          createListFromReceipt: isReceipt ? _createListFromReceipt : null,
          customListName: isReceipt ? _listNameCtrl.text.trim() : null,
        );
    if (!mounted) return;
    setState(() {
      _applying = false;
      _error = res.error;
    });
    if (res.error == null) {
      _jsonCtrl.clear();
      _noteCtrl.clear();
      _listNameCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text(
            res.listName != null
                ? '${res.applied} article${res.applied > 1 ? 's' : ''} appliqué${res.applied > 1 ? 's' : ''} + liste « ${res.listName} » créée !'
                : '${res.applied} article${res.applied > 1 ? 's' : ''} appliqué${res.applied > 1 ? 's' : ''} pour ${widget.request.requesterName} ! (Liste + fiche recette si fournie)',
          ),
        ),
      );
    }
  }

  Future<void> _reject() async {
    final noteCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Refuser cette demande ?'),
        content: TextField(
          controller: noteCtrl,
          decoration: const InputDecoration(
            labelText: 'Motif / note pour l’utilisateur (optionnel)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Refuser'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await ref.read(shoppingControllerProvider.notifier).rejectAiRequest(
            requestId: widget.request.id,
            adminNote: noteCtrl.text,
          );
    }
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: req.isPending
              ? const Color(0xFF7C3AED).withValues(alpha: 0.45)
              : cs.outline.withValues(alpha: 0.55),
          width: req.isPending ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(req.requestType.emoji, style: const TextStyle(fontSize: 19)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${req.requesterName} • ${req.requestType.label}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      '${req.createdAt.day.toString().padLeft(2, '0')}/${req.createdAt.month.toString().padLeft(2, '0')} à ${req.createdAt.hour.toString().padLeft(2, '0')}:${req.createdAt.minute.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              _StatusBadge(status: req.status),
            ],
          ),
          if (req.inputText.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                req.inputText,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
          if (req.photoUrl != null && req.photoUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.surfaceContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.outline.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => showItemPhotoViewer(
                      context,
                      title: 'Photo — ${req.requesterName}',
                      photoUrl: req.photoUrl!,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 68,
                        height: 68,
                        child: ItemPhotoImage(photoUrl: req.photoUrl!),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Photo jointe (zoom au clic)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'À joindre séparément du texte dans le chatbot.',
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            FilledButton.icon(
                              onPressed: _sharePhotoAndPrompt,
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                              ),
                              icon: const Icon(Icons.share_rounded, size: 14),
                              label: const Text(
                                'Partager photo + prompt',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _copyPhoto,
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                              ),
                              icon: const Icon(Icons.copy_rounded, size: 14),
                              label: const Text(
                                'Copier photo',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _downloadPhoto,
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                              ),
                              icon: const Icon(Icons.download_rounded, size: 14),
                              label: const Text(
                                'Télécharger',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (req.isPending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _copyPrompt,
                    icon: const Icon(Icons.copy_all_rounded, size: 18),
                    label: const Text('Copier le prompt complet'),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.outlined(
                  tooltip: 'Afficher le prompt',
                  onPressed: _showPromptDialog,
                  icon: const Icon(Icons.visibility_outlined, size: 19),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _jsonCtrl,
              onChanged: _onJsonChanged,
              minLines: 4,
              maxLines: 8,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(
                labelText: 'Coller le résultat IA (JSON)',
                hintText: '{"items":[{"name":"Tomates","quantity":500,"unit":"g","category":"Fruits & Légumes","icon":"🍅"}]}',
                alignLabelWithHint: true,
              ),
            ),
            if (req.requestType == AiRequestType.receiptScan) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: cs.outline.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          'Créer une liste de courses',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        subtitle: Text(
                          _detectedItemCount > 0
                              ? '$_detectedItemCount article${_detectedItemCount > 1 ? 's' : ''}${_detectedStore != null ? ' • Magasin : $_detectedStore' : ''}${_detectedTotal != null ? ' • Total : ${AppUnits.formatPrice(_detectedTotal!)}' : ''}'
                              : 'Nom pré-rempli automatiquement avec le magasin dès le collage du JSON.',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        value: _createListFromReceipt,
                        onChanged: (v) =>
                            setState(() => _createListFromReceipt = v),
                      ),
                    ),
                    if (_createListFromReceipt) ...[
                      const SizedBox(height: 6),
                      TextField(
                        controller: _listNameCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => _listNameEditedManually = true,
                        decoration: InputDecoration(
                          labelText: 'Nom de la liste (modifiable)',
                          hintText: _detectedStore ?? 'Ex : Picard, E.Leclerc…',
                          isDense: true,
                          prefixIcon:
                              const Icon(Icons.storefront_rounded, size: 18),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Note optionnelle pour l’utilisateur',
                isDense: true,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _applying ? null : _reject,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: AppColors.danger,
                  ),
                  label: const Text(
                    'Refuser',
                    style: TextStyle(color: AppColors.danger),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _applying ? null : _applyJson,
                    icon: _applying
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      _applying ? 'Application…' : 'Appliquer pour l’utilisateur',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (req.adminNote != null && req.adminNote!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Note : ${req.adminNote!}',
              style: TextStyle(
                fontSize: 12,
                color: cs.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
