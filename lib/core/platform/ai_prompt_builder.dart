import 'dart:convert';

import '../../data/models/ai_request.dart';
import '../constants/app_units.dart';

/// Email administrateur autorisé à traiter les demandes IA (identique au RLS Supabase).
const String kSmartPanierAdminEmail = 'jadesteban@gmail.com';

/// Construit un prompt IA complet et auto-portant (à copier-coller dans ChatGPT/Gemini/Claude)
/// et nettoie / parse la réponse JSON renvoyée par le chatbot.
class AiPromptBuilder {
  AiPromptBuilder._();

  static const List<String> _defaultStores = [
    'Carrefour',
    'E.Leclerc',
    'Intermarché',
    'Auchan',
    'Lidl',
    'Super U',
    'Pharmacie',
    'Boulangerie',
    'Boucherie',
    'Marché',
    'Biocoop',
  ];

  static String buildCompletePrompt({
    required AiRequestType type,
    required String inputText,
    required List<String> aisleNames,
    required List<String> knownStores,
    String? targetListName,
    String? requesterName,
    bool hasPhoto = false,
    bool createNewList = false,
    String? mealProfileContext,
  }) {
    final stores = <String>{
      ..._defaultStores,
      ...knownStores.where((s) => s.trim().isNotEmpty),
    }.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final aisles = aisleNames.isNotEmpty
        ? aisleNames
        : const [
            'Fruits & Légumes',
            'Boulangerie',
            'Frais & Crèmerie',
            'Viandes & Poissons',
            'Épicerie salée',
            'Huiles & Condiments',
            'Petit-déj & Sucré',
            'Apéro & Snacks',
            'Boissons',
            'Surgelés',
            'Hygiène & Beauté',
            'Maison & Entretien',
            'Fêtes & Cadeaux',
          ];

    final isRecipe = type == AiRequestType.mealPlan;
    final isEnrichIcons = type == AiRequestType.enrichIcons;
    final hasText = inputText.trim().isNotEmpty;

    final String taskInstruction;
    if (isEnrichIcons) {
      taskInstruction =
          'Pour CHAQUE article listé ci-dessous, choisis UN seul bel emoji parfaitement représentatif, moderne et distinct (en évitant l’emoji générique 🛒 sauf si vraiment rien ne correspond). Retourne exactement le même nom d’article tel que fourni avec son champ "icon". Ne rajoute et ne supprime aucun article.';
    } else if (isRecipe) {
      if (hasPhoto && hasText) {
        taskInstruction =
            'Analyse la photo jointe (recette manuscrite, livre de cuisine ou capture d’écran) ET les instructions utilisateur ci-dessous. Extrais la fiche recette complète et structurée (titre, description, temps, difficulté, étapes claires numérotées, astuce) AINSI que tous les ingrédients propres pour générer la liste de courses.';
      } else if (hasPhoto && !hasText) {
        taskInstruction =
            'Analyse la photo jointe (recette, livre de cuisine ou capture d’écran). Extrais la fiche recette complète et structurée (titre, description, temps, difficulté, étapes claires numérotées, astuce) AINSI que tous les ingrédients propres pour générer la liste de courses.';
      } else {
        taskInstruction =
            'Selon le texte ci-dessous : s’il contient déjà une recette, structure-la fidèlement sans rien oublier ; s’il s’agit d’une demande/idée à l’IA (ex: "un plat italien rapide pour 4"), invente une excellente recette réaliste et complète. Retourne la fiche recette bien présentée (titre, description, portions, temps de préparation/cuisson, difficulté, tags, étapes numérotées claires, astuce) ET la liste complète des ingrédients pour générer la liste de courses.';
      }
    } else if (type == AiRequestType.bulkText) {
      taskInstruction =
          'Analyse le texte libre / dictée ci-dessous et extrais chaque article distinct avec sa quantité, son unité, son rayon exact, sa marque éventuelle, son magasin éventuel (ex: Pharmacie pour médicaments/soins) et un emoji pertinent par article.';
    } else {
      taskInstruction =
          'Analyse la photo jointe (ticket de caisse, photo de produit ou contenu du frigo) et le contexte ci-dessous. Extrais chaque produit lisible avec son nom propre (en français courant), sa marque si visible, son prix unitaire en euros, son magasin (enseigne du ticket), son rayon exact et un emoji pertinent. TRÈS IMPORTANT : sur un ticket, le prix imprimé est presque toujours le prix d’UNE pièce/boîte/paquet : mets "unit": "pièce" et "quantity": 1 (mets le grammage éventuel dans "note", ex: "400 g"). N’utilise "kg"/"g" QUE pour un produit pesé en vrac au kg (ex: fruits, légumes, boucherie). Mets "add_to_list": false pour un ticket de caisse (mise à jour catalogue/prix) ou true si c’est une photo de liste à acheter.';
    }

    final unitsList = AppUnits.all.join(', ');
    final listLabel = createNewList
        ? 'NOUVELLE LISTE DÉDIÉE (générée automatiquement à partir de "list_name")'
        : ((targetListName != null && targetListName.trim().isNotEmpty)
            ? targetListName.trim()
            : 'Nouvelle liste dédiée ou catalogue');
    final requester = (requesterName != null && requesterName.trim().isNotEmpty)
        ? requesterName.trim()
        : 'Utilisateur';

    final jsonSchema = isEnrichIcons
        ? '''
```json
{
  "add_to_list": false,
  "items": [
    {
      "name": "Nom exact de l'article fourni",
      "icon": "🥛"
    }
  ]
}
```'''
        : (isRecipe
            ? '''
```json
{
  "list_name": "Nom court de la liste (ex: Menu 5 repas ou Lasagnes maison)",
  "create_new_list": ${createNewList ? 'true' : 'false'},
  "add_to_list": true,
  "recipes": [
    {
      "title": "Titre du plat",
      "description": "Courte présentation appétissante en 1 phrase.",
      "emoji": "🍝",
      "image_url": "https://upload.wikimedia.org/... ou lien direct HTTPS d'une vraie photo du plat",
      "servings": 4,
      "prep_minutes": 20,
      "cook_minutes": 35,
      "difficulty": "Facile",
      "tags": ["Italien", "Familial"],
      "ingredients": [
        {
          "name": "Pâtes à lasagnes",
          "quantity": 1,
          "unit": "pack",
          "category": "Épicerie salée",
          "icon": "🍝",
          "note": null
        }
      ],
      "steps": [
        "Préchauffez le four à 180 °C.",
        "Émincez l'oignon et faites-le revenir 5 minutes dans l'huile d'olive."
      ],
      "tips": "Une astuce pratique pour réussir ou varier la recette."
    }
  ],
  "items": [
    {
      "name": "Nom propre de l'ingrédient (toutes recettes confondues, DOUBLONS FUSIONNÉS)",
      "quantity": 1,
      "unit": "pièce",
      "category": "${aisles.first}",
      "store": null,
      "brand": null,
      "price": null,
      "icon": "🍅",
      "note": null
    }
  ]
}
```'''
        : '''
```json
{
  "add_to_list": ${type == AiRequestType.receiptScan ? 'false' : 'true'},${type == AiRequestType.receiptScan ? '\n  "store": "Nom de l\'enseigne du ticket ou null",' : ''}
  "items": [
    {
      "name": "Nom propre de l'article",
      "quantity": 1,
      "unit": "pièce",
      "category": "${aisles.first}",
      "store": null,
      "brand": null,
      "price": null,
      "icon": "🛒",
      "note": null
    }
  ]
}
```''');

    final buffer = StringBuffer()
      ..writeln('Tu es l’assistant intelligent de l’application de courses SmartPanier.')
      ..writeln(taskInstruction)
      ..writeln()
      ..writeln('CONTEXTE DE LA DEMANDE')
      ..writeln('- Type : ${type.label} (${type.dbValue})')
      ..writeln('- Demandeur : $requester');
    if (!isEnrichIcons) {
      buffer
        ..writeln('- Liste cible : $listLabel')
        ..writeln('- Photo jointe : ${hasPhoto ? "OUI (pense à joindre/analyser l’image)" : "NON"}');
    }
    buffer.writeln();
    if (isRecipe &&
        mealProfileContext != null &&
        mealProfileContext.trim().isNotEmpty) {
      buffer
        ..writeln(mealProfileContext.trim())
        ..writeln();
    }
    buffer
      ..writeln(isEnrichIcons ? 'ARTICLES À ENRICHIR' : 'DEMANDE UTILISATEUR')
      ..writeln('"""')
      ..writeln(hasText ? inputText.trim() : '(Voir la photo jointe)')
      ..writeln('"""')
      ..writeln();
    if (!isEnrichIcons) {
      buffer
        ..writeln('RAYONS AUTORISÉS (utilise exactement l’un de ces noms)')
        ..writeln(aisles.map((a) => '- $a').join('\n'))
        ..writeln()
        ..writeln('UNITÉS AUTORISÉES')
        ..writeln(unitsList)
        ..writeln()
        ..writeln('MAGASINS CONNUS (optionnel, laisse null si non précisé)')
        ..writeln(stores.join(', '))
        ..writeln();
    }
    buffer
      ..writeln('FORMAT DE RÉPONSE OBLIGATOIRE')
      ..writeln('Réponds UNIQUEMENT par un JSON valide (sans texte avant ni après) suivant exactement ce schéma :')
      ..writeln(jsonSchema)
      ..writeln()
      ..writeln('RÈGLES STRICTES');
    if (isEnrichIcons) {
      buffer
        ..writeln('1. Conserve exactement le champ "name" identique à la liste fournie (casse et accents).')
        ..writeln('2. "icon" : UN seul emoji pertinent, varié et lisible pour chaque article (évite le 🛒 générique).')
        ..writeln('3. Ne rajoute et ne supprime aucun article.')
        ..writeln('4. Aucune explication hors du JSON.');
    } else {
      buffer
        ..writeln('1. "name" : nom court et propre en français avec majuscule initiale (ex: "Lait demi-écrémé", "Tomates cerises", "Doliprane 500mg"). FUSIONNE obligatoirement les ingrédients identiques utilisés plusieurs fois (ex: oignon, huile d’olive, crème) en UNE SEULE ligne avec la quantité additionnée (et convertis g/kg ou cL/L si besoin).')
        ..writeln('2. "quantity" : nombre décimal (ex: 1, 2, 0.5, 500).')
        ..writeln('3. "unit" : uniquement parmi la liste des unités autorisées.')
        ..writeln('4. "category" : exactement un des rayons autorisés ci-dessus.')
        ..writeln('5. "price" : nombre en euros (point décimal, ex: 2.45) ou null.')
        ..writeln('6. "store" : chaîne de caractères (ex: "Pharmacie", "E.Leclerc") ou null.')
        ..writeln('7. "icon" : UN seul emoji représentatif et lisible pour chaque article (ex: 🍅, 🥛, 🍞, 💊, 🧴, 🍝, 🍗).')
        ..writeln(isRecipe
            ? '8. IMPORTANT : si l’utilisateur demande plusieurs repas (ex: 5 repas), crée 5 objets distincts dans "recipes" — chacun avec SES propres "ingredients", SES propres temps ("prep_minutes", "cook_minutes"), SES propres "steps" et un "image_url" UNIQUEMENT s’il s’agit d’une VRAIE URL HTTPS publique vérifiée de photo du plat (ex: themealdb.com, upload.wikimedia.org). NE JAMAIS inventer une URL : mets null si tu n’as pas un lien 100 % vérifié (SmartPanier cherchera alors automatiquement une vraie photo).'
            : '8. Extrais uniquement les articles pertinents, sans doublons.')
        ..writeln('9. Aucune explication hors du JSON.');
    }

    return buffer.toString();
  }

  /// Supprime les balises markdown ```json ... ``` ou le texte parasite autour du JSON.
  static String stripMarkdownJsonFences(String raw) {
    var text = raw.trim();
    final fenced = RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false)
        .firstMatch(text);
    if (fenced != null && fenced.group(1) != null) {
      text = fenced.group(1)!.trim();
    }
    if (!text.startsWith('{') && !text.startsWith('[')) {
      final firstObj = text.indexOf('{');
      final firstArr = text.indexOf('[');
      int start = -1;
      String closeChar = '}';
      if (firstObj >= 0 && (firstArr < 0 || firstObj < firstArr)) {
        start = firstObj;
        closeChar = '}';
      } else if (firstArr >= 0) {
        start = firstArr;
        closeChar = ']';
      }
      if (start >= 0) {
        final end = text.lastIndexOf(closeChar);
        if (end > start) {
          text = text.substring(start, end + 1).trim();
        }
      }
    }
    return text;
  }

  /// Parse et valide le JSON collé par l'administrateur.
  /// Retourne `(parsedJson, itemCount, hasRecipe, errorMessage)`.
  static ({dynamic json, int itemCount, bool hasRecipe, String? error})
      parseResultJson(String raw) {
    final cleaned = stripMarkdownJsonFences(raw);
    if (cleaned.isEmpty) {
      return (
        json: null,
        itemCount: 0,
        hasRecipe: false,
        error: 'Collez d’abord le JSON renvoyé par l’IA.',
      );
    }
    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is List) {
        if (decoded.isEmpty) {
          return (
            json: null,
            itemCount: 0,
            hasRecipe: false,
            error: 'La liste d’articles JSON est vide.',
          );
        }
        return (
          json: {'items': decoded},
          itemCount: decoded.whereType<Map>().length,
          hasRecipe: false,
          error: null,
        );
      }
      if (decoded is Map<String, dynamic>) {
        final items = decoded['items'];
        if (items is! List) {
          return (
            json: null,
            itemCount: 0,
            hasRecipe: false,
            error: 'Le JSON doit contenir un tableau "items".',
          );
        }
        if (items.isEmpty) {
          return (
            json: null,
            itemCount: 0,
            hasRecipe: false,
            error: 'Le tableau "items" est vide.',
          );
        }
        final recipeObj = decoded['recipe'];
        final recipesArr = decoded['recipes'];
        final hasRecipe = (recipeObj is Map &&
                (recipeObj['title'] ?? '').toString().trim().isNotEmpty) ||
            (recipesArr is List &&
                recipesArr.any((e) =>
                    e is Map && (e['title'] ?? '').toString().trim().isNotEmpty));
        return (
          json: decoded,
          itemCount: items.whereType<Map>().length,
          hasRecipe: hasRecipe,
          error: null,
        );
      }
      return (
        json: null,
        itemCount: 0,
        hasRecipe: false,
        error: 'Format JSON non reconnu (objet ou tableau attendu).',
      );
    } on FormatException catch (e) {
      return (
        json: null,
        itemCount: 0,
        hasRecipe: false,
        error: 'JSON invalide : ${e.message}',
      );
    }
  }
}
