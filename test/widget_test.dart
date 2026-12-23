import 'package:courses_app/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Auth flow leads to Interface 02 with Hero card, rayon tabs and cart pill', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      const ProviderScope(child: PanierDuoApp()),
    );
    await tester.pumpAndSettle();

    // Démarre sur l'écran d'inscription / connexion
    expect(find.text('Créez votre compte'), findsOneWidget);
    expect(find.text('Entrer directement (Démo Camille)'), findsOneWidget);

    // Connexion démo rapide
    final demoBtn = find.text('Entrer directement (Démo Camille)');
    await tester.ensureVisible(demoBtn);
    await tester.pumpAndSettle();
    await tester.tap(demoBtn);
    await tester.pumpAndSettle();

    // Interface 02 : Barre des listes + Carte Hero + Onglets Rayons + Pilule flottante
    expect(find.text('Courses de la semaine'), findsAtLeastNWidgets(1));
    expect(find.text('Tous'), findsOneWidget);
    expect(find.text('Article'), findsOneWidget);
    expect(find.text('Panier (2)'), findsOneWidget);

    // Toggle Mode magasin
    await tester.tap(find.text('Mode magasin'));
    await tester.pumpAndSettle();
    expect(find.text('En magasin'), findsOneWidget);

    // Ouverture du tiroir Panier
    await tester.tap(find.text('Panier (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Déjà dans le panier (2)'), findsOneWidget);
  });
}
