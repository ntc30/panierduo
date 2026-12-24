import 'package:courses_app/core/platform/ai_prompt_builder.dart';
import 'package:courses_app/data/models/ai_meal_profile.dart';
import 'package:courses_app/data/models/ai_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AiPromptBuilder', () {
    test('builds complete self-contained French recipe prompt for new dedicated list', () {
      final prompt = AiPromptBuilder.buildCompletePrompt(
        type: AiRequestType.mealPlan,
        inputText: 'Lasagnes maison pour 4 personnes',
        aisleNames: const ['Fruits & Légumes', 'Frais & Crèmerie', 'Épicerie salée'],
        knownStores: const ['Biocoop', 'Pharmacie'],
        requesterName: 'Julien',
        createNewList: true,
      );

      expect(prompt, contains('SmartPanier'));
      expect(prompt, contains('Lasagnes maison pour 4 personnes'));
      expect(prompt, contains('Fruits & Légumes'));
      expect(prompt, contains('Frais & Crèmerie'));
      expect(prompt, contains('Pharmacie'));
      expect(prompt, contains('Biocoop'));
      expect(prompt, contains('"create_new_list": true'));
      expect(prompt, contains('"recipes"'));
      expect(prompt, contains('"image_url"'));
      expect(prompt, contains('"steps"'));
      expect(prompt, contains('"icon"'));
      expect(prompt, contains('NOUVELLE LISTE DÉDIÉE'));
    });

    test('adapts recipe prompt when a photo is attached without text', () {
      final prompt = AiPromptBuilder.buildCompletePrompt(
        type: AiRequestType.mealPlan,
        inputText: '',
        aisleNames: const ['Fruits & Légumes', 'Épicerie salée'],
        knownStores: const [],
        hasPhoto: true,
        createNewList: true,
      );

      expect(prompt, contains('photo jointe'));
      expect(prompt, contains('OUI'));
      expect(prompt, contains('"recipes"'));
    });

    test('strips markdown json fences and detects recipe object', () {
      const raw = '''
Voici le résultat demandé :
```json
{
  "list_name": "Lasagnes maison",
  "create_new_list": true,
  "add_to_list": true,
  "recipe": {
    "title": "Lasagnes maison",
    "servings": 4,
    "steps": ["Préchauffez le four à 180 °C."]
  },
  "items": [
    {"name": "Tomates", "quantity": 500, "unit": "g", "category": "Fruits & Légumes", "icon": "🍅"}
  ]
}
```
Bon appétit !
''';
      final parsed = AiPromptBuilder.parseResultJson(raw);
      expect(parsed.error, isNull);
      expect(parsed.itemCount, 1);
      expect(parsed.hasRecipe, isTrue);
      expect((parsed.json as Map<String, dynamic>)['items'], isA<List>());
    });

    test('accepts bare JSON array and rejects invalid/empty input', () {
      const arr = '[{"name":"Doliprane","quantity":1,"unit":"boîte","store":"Pharmacie","icon":"💊"}]';
      final ok = AiPromptBuilder.parseResultJson(arr);
      expect(ok.error, isNull);
      expect(ok.itemCount, 1);
      expect(ok.hasRecipe, isFalse);

      final empty = AiPromptBuilder.parseResultJson('   ');
      expect(empty.error, isNotNull);

      final bad = AiPromptBuilder.parseResultJson('{"hello":"world"}');
      expect(bad.error, isNotNull);
    });

    test('injects family meal profile, preferences, and allergies into recipe prompt', () {
      const profile = AiMealProfile(
        adults: 2,
        children: 2,
        preferences: ['Italien', 'Rapide (20 min)'],
        allergies: ['Gluten', 'Lactose'],
        likesAndDislikes: 'pas de coriandre',
      );
      expect(profile.totalPeople, 4);
      expect(profile.summaryLabel, contains('4 pers. (2 ad. + 2 enf.)'));
      final ctx = profile.toPromptContextBlock();
      final prompt = AiPromptBuilder.buildCompletePrompt(
        type: AiRequestType.mealPlan,
        inputText: 'Idées de dîners',
        aisleNames: const ['Fruits & Légumes', 'Épicerie salée'],
        knownStores: const [],
        createNewList: true,
        mealProfileContext: ctx,
      );
      expect(prompt, contains('PROFIL FOYER, PRÉFÉRENCES & ALLERGIES'));
      expect(prompt, contains('2 adultes et 2 enfants'));
      expect(prompt, contains('Italien, Rapide (20 min)'));
      expect(prompt, contains('Gluten, Lactose'));
      expect(prompt, contains('pas de coriandre'));
    });

    test('builds dedicated enrich_icons prompt with add_to_list false', () {
      final prompt = AiPromptBuilder.buildCompletePrompt(
        type: AiRequestType.enrichIcons,
        inputText: '- Lait demi-écrémé\n- Tomates cerises',
        aisleNames: const ['Frais & Crèmerie', 'Fruits & Légumes'],
        knownStores: const [],
      );
      expect(prompt, contains('"add_to_list": false'));
      expect(prompt, contains('Lait demi-écrémé'));
      expect(prompt, contains('Tomates cerises'));
      expect(prompt, contains('emoji'));
      expect(prompt, isNot(contains('RAYONS AUTORISÉS')));
      expect(prompt, isNot(contains('UNITÉS AUTORISÉES')));
      expect(prompt, isNot(contains('MAGASINS CONNUS')));
    });

    test('detects dominant store, total price, and suggested list names for receipt scans', () {
      const picardJson = {
        'add_to_list': false,
        'items': [
          {'name': 'Mezze', 'store': 'Picard', 'price': 7.99},
          {'name': 'Bibimbap', 'store': 'Picard', 'price': '5,99'},
          {'name': 'Yakitori', 'store': 'Picard', 'price': 6.6},
        ],
      };
      expect(AiRequest.detectStoreNameFromJson(picardJson), 'Picard');
      expect(AiRequest.estimateTotalFromJson(picardJson), 20.58);
      expect(
        AiRequest.detectStoreNameFromJson({
          'store': 'E.Leclerc',
          'items': [
            {'name': 'Lait', 'store': 'Autre'},
          ],
        }),
        'E.Leclerc',
      );

      final scan1 = AiRequest(
        id: 's1',
        householdId: 'h1',
        requesterUserId: 'u1',
        requesterName: 'Julien',
        requestType: AiRequestType.receiptScan,
        inputText: '',
        aiPrompt: '',
        status: AiRequestStatus.completed,
        resultJson: picardJson,
        createdAt: DateTime(2026, 12, 24),
      );
      final scan2 = AiRequest(
        id: 's2',
        householdId: 'h1',
        requesterUserId: 'u1',
        requesterName: 'Julien',
        requestType: AiRequestType.receiptScan,
        inputText: '',
        aiPrompt: '',
        status: AiRequestStatus.completed,
        resultJson: const {
          'items': [
            {'name': 'Tomates', 'store': 'E.Leclerc', 'price': 2.9},
          ],
        },
        createdAt: DateTime(2026, 12, 24),
      );
      expect(AiRequest.suggestReceiptListName([scan1]), 'Picard');
      expect(
        AiRequest.suggestReceiptListName([scan1, scan2]),
        'Picard + E.Leclerc',
      );
      expect(
        AiRequest.suggestReceiptListName([
          scan1,
          scan2,
          scan1.copyWith(resultJson: const {
            'items': [
              {'name': 'A', 'store': 'Carrefour'},
            ],
          }),
          scan1.copyWith(resultJson: const {
            'items': [
              {'name': 'B', 'store': 'Lidl'},
            ],
          }),
        ]),
        'Courses (4 tickets)',
      );
    });
  });
}
