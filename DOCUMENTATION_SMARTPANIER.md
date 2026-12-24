# SmartPanier — Documentation Technique & Guide de Reprise (IA / Dev)

> **Dernière mise à jour :** 24 décembre 2026 (Nettoyage auto du jeton FCM au `signOut()` pour éviter tout conflit multi-compte ; `FLUTTER_NOTIFICATION_CLICK` Android + sync à froid ; demandes d’avis ciblées masquées dès réponse et sans auto-affichage pour la personne ciblée ; correctif RLS `upsert` live)  
> **Application :** SmartPanier (liste de courses collaborative temps réel, hors-ligne, freemium)  
> **Codebase :** Flutter unique (Web PWA · Android APK · iOS PWA) + Supabase (PostgreSQL · Auth · Realtime · Edge Functions)

> **Règle obligatoire (IA / Dev) :** à chaque nouvelle mise à jour (fonctionnalité, schéma Supabase, migration, Edge Function, workflow CI/CD, déploiement ou correction importante), **mettre immédiatement à jour `DOCUMENTATION_SMARTPANIER.md`** (date, section concernée, migrations, changelog et prompt de reprise si nécessaire) avant de clôturer la tâche.

---

## 1. Liens et Ressources en Production

| Ressource | URL / Identifiant |
| --- | --- |
| **Application Web / PWA (HTTPS)** | https://panierduo.pages.dev/ |
| **Téléchargement APK Android (direct)** | https://github.com/ntc30/panierduo/releases/latest/download/smartpanier.apk |
| **Page Releases GitHub** | https://github.com/ntc30/panierduo/releases/tag/latest |
| **Dépôt GitHub** | https://github.com/ntc30/panierduo (compte `ntc30`, branche `main`) |
| **GitHub Actions (build APK)** | https://github.com/ntc30/panierduo/actions |
| **Projet Cloudflare Pages** | `panierduo` (`panierduo.pages.dev`) |
| **Projet Supabase** | `panierduo` · ref `chnetcjknfavetvrchje` · région `eu-west-3` (org `MaProg`) |
| **URL Supabase API** | `https://chnetcjknfavetvrchje.supabase.co` |
| **Dashboard Auth / Redirect URLs** | https://supabase.com/dashboard/project/chnetcjknfavetvrchje/auth/url-configuration |
| **Dashboard Auth Providers (Google)** | https://supabase.com/dashboard/project/chnetcjknfavetvrchje/auth/providers |
| **Dashboard Edge Functions Secrets** | https://supabase.com/dashboard/project/chnetcjknfavetvrchje/settings/functions |

> **Important sécurité :** aucune clé `service_role`, aucun mot de passe et aucun secret privé ne figure dans ce fichier ni dans Git. Le fichier local `supabase_config.json` (ignoré par `.gitignore`) ne contient que la clé publique `publishable` protégée par Row Level Security (RLS).

---

## 2. Stack Technique

- **Frontend :** Flutter `3.50.4` (stable), Dart `3.14.4` (nom de package Dart : `courses_app`)
- **State management :** Riverpod (`flutter_riverpod: ^3.5.0`)
- **Design system :** Material 3 épuré, **Light mode par défaut** (bascule Dark/Light), **6 palettes de thèmes** + **9 arrière-plans `CustomPainter`** (incluant *Fruits*, *Légumes*, *Nature*)
- **Photos articles :** `image_picker: ^1.2.4` (Web + Android + iOS, JPEG compressé 640px hors-ligne)
- **Backend / BDD / Auth / Realtime :** Supabase (`supabase_flutter: ^2.18.6`)
- **Offline-first / Cache local :** `shared_preferences: ^2.5.6` (cache isolé `panierduo_cloud_cache_v1` en mode cloud)
- **PDF & Impression :** `pdf: ^3.14.0`, `printing: ^6.0.0` (Modèle 03 — Cartes Couleur par Rayon)
- **Utilitaires :** `wakelock_plus: ^1.8.2`, `url_launcher: ^6.3.3`, `uuid: ^4.7.0`, `crypto: ^3.0.8`, `web: ^1.1.2`
- **Hébergement Web PWA :** Cloudflare Pages (déploiement direct via API + `_headers` optimisé)
- **CI/CD Android APK :** GitHub Actions (`.github/workflows/android-apk.yml`) → GitHub Releases (`tag: latest`, fichier **`smartpanier.apk` signé** avec keystore release persistant)
- **Push notifications fermées (FCM HTTP v1) :** `firebase_core: ^5.3.0`, `firebase_messaging: ^17.2.0` (projet `smartpanier-2eeb1`), table `device_push_tokens` + Edge Function Deno `send-push-notification` + `web/firebase-messaging-sw.js` (Firebase JS SDK `13.4.0`)

---

## 3. Structure Complète du Projet

```text
d:\PROGRAMMATION\Courses\
├── .github/workflows/
│   └── android-apk.yml                # Build APK Release + publication GitHub Release "latest"
├── android/
│   └── app/src/main/
│       ├── AndroidManifest.xml        # label="SmartPanier", roundIcon, deep link io.panierduo.app://login-callback
│       └── res/
│           ├── drawable/ic_launcher_background.xml
│           ├── mipmap-anydpi-v26/     # ic_launcher.xml + ic_launcher_round.xml (adaptive icons)
│           └── mipmap-{mdpi..xxxhdpi}/# ic_launcher.png, ic_launcher_round.png, ic_launcher_foreground.png (plein écran)
├── ios/Runner/Info.plist              # CFBundleDisplayName = SmartPanier
├── web/
│   ├── index.html                     # hooks PWA beforeinstallprompt + Notification Web API + ?v=3 icons
│   ├── manifest.json                  # SmartPanier PWA manifest
│   ├── favicon.png
│   └── icons/                         # Icon-192/512 + maskable-192/512
├── lib/
│   ├── main.dart                      # Appel SupabaseConfig.tryInitialize()
│   ├── app.dart                       # MaterialApp + AppTheme(palette) + ThemedBackground + routage Auth
│   ├── core/
│   │   ├── constants/
│   │   │   ├── app_units.dart         # Pluriels français (pièces, packs…), prix, totaux
│   │   │   └── feature_flags.dart     # PlanTier.free | pro, PlanEntitlements (prêt RevenueCat/Stripe)
│   │   ├── platform/                  # Imports conditionnels Web / IO / Stub
│   │   │   ├── ai_prompt_builder.dart # Génération prompt IA complet + parsing JSON tolérant aux fences markdown
│   │   │   ├── calendar_export*.dart  # Google Calendar URL + export .ics Apple Calendar
│   │   │   ├── clipboard_helper*.dart # Copie presse-papiers compatible HTTP LAN (`execCommand` fallback)
│   │   │   ├── haptics*.dart          # Retour haptique multi-plateforme
│   │   │   ├── http_text*.dart        # Requête HTTP GET légère multi-plateforme (Web fetch / IO)
│   │   │   ├── image_export_helper*.dart # Copie PNG (ClipboardItem) & téléchargement photo pour demandes IA Admin
│   │   │   ├── pdf_export_service.dart# Génération PDF A4 Modèle 03 (Cartes Couleur par Rayon)
│   │   │   ├── pwa_install*.dart      # Détection Android/iOS/standalone + beforeinstallprompt
│   │   │   ├── recipe_image_resolver.dart # Résolution auto de vraies photos de plats (TheMealDB / Wikipédia + cache)
│   │   │   ├── system_notifications*.dart # Alertes système Web Notification API
│   │   │   ├── voice_dictation*.dart  # Dictée vocale Web Speech API fr-FR (+ guidage micro clavier mobile)
│   │   │   └── wakelock_service.dart  # Écran allumé en mode En magasin
│   │   └── theme/
│   │       ├── app_colors.dart        # 6 AppThemePalette + 6 AppBackgroundStyle + 12 listPalette + hex helpers
│   │       ├── app_theme.dart         # Thèmes Dark & Light dynamiques par palette
│   │       └── themed_background.dart # ThemedBackground & BackgroundPreviewTile (CustomPainter)
│   ├── data/
│   │   ├── models/
│   │   │   ├── ai_meal_profile.dart   # Profil repas du foyer (convives, préférences, allergies, goûts)
│   │   │   ├── ai_request.dart        # AiRequestType, AiRequestStatus, AiRequest
│   │   │   ├── app_user.dart
│   │   │   ├── category.dart          # 43 iconOptions + 24 colorPalette
│   │   │   ├── household.dart         # HouseholdRole (owner, admin, member, child)
│   │   │   ├── household_notification.dart
│   │   │   ├── join_request.dart      # Demandes d'adhésion au foyer
│   │   │   ├── product.dart           # Marque, prix optionnels, favoris, purchaseCount, iconEmoji
│   │   │   ├── recipe.dart            # Recipe, RecipeIngredient (titre, temps, étapes, tags, liste liée)
│   │   │   ├── shopping_list.dart     # scheduledDate, ListRecurrence, colorHex
│   │   │   └── shopping_list_item.dart# brand, unitPrice, ItemApprovalStatus (pending/approved)
│   │   ├── repositories/
│   │   │   ├── shopping_repository.dart
│   │   │   ├── local_shopping_repository.dart
│   │   │   └── supabase_shopping_repository.dart # CRUD cloud, Realtime idempotent, overrides rayons, invitations, FCM
│   │   └── seed/
│   │       ├── common_articles.dart   # ~70 articles courants français prédéfinis
│   │       └── initial_seed.dart      # AppSnapshot (+ AppSnapshot.empty() pour isolation cloud)
│   └── features/
│       ├── agenda/screens/agenda_screen.dart      # 3 vues (Semaine, Mois, À venir), drag&drop, Google/.ics, poubelle
│       ├── ai/screens/ai_screen.dart              # Onglet premium IA (Demandes, Mes recettes, Admin)
│       ├── ai/screens/recipe_detail_screen.dart   # Vue cuisine complète (étapes cochables, ingrédients, lien liste)
│       ├── auth/
│       │   ├── state/auth_controller.dart         # Email/password, Google OAuth PKCE redirectTo dynamique
│       │   └── screens/
│       │       ├── auth_screen.dart
│       │       └── household_onboarding_screen.dart # Création foyer ou demande via ?invite=CODE
│       ├── catalog/
│       │   ├── screens/catalog_screen.dart        # 3 onglets : Mes articles / Suggestions / Rayons
│       │   └── widgets/
│       │       ├── category_editor_sheet.dart     # 43 icônes, 24 couleurs + HSL libre + #RRGGBB + suppression
│       │       └── category_section_header.dart   # En-têtes repliables/dépliables
│       ├── household/screens/household_screen.dart# Onglet "Mon compte" : profil, apparence, foyer, invitations
│       ├── lists/screens/lists_screen.dart        # Cartes teintées transparentes (sans barre interne), couleurs, CRUD
│       ├── shell/
│       │   ├── appearance_controller.dart         # Persistance SharedPreferences du thème & arrière-plan
│       │   ├── home_shell.dart                    # Navigation 6 onglets (dont badge premium IA), auto-sync 25s
│       │   └── install_prompt_sheet.dart          # Guide installation PWA Android/iOS + bouton APK direct
│       └── shopping/
│           ├── state/shopping_controller.dart     # Logique métier complète, anti-doublon récurrence, sync cloud
│           ├── screens/shopping_list_screen.dart  # Interface 02 : Hero ring + onglets rayons + pill Panier (X)
│           └── widgets/                           # quick_add, cart, item_editor, new_list, notifications, pdf_export…
├── scripts/
│   ├── show_qr.py                     # Génération QR code UTF-8 + PNG
│   └── start_phone_server.ps1         # Serveur dev Wi-Fi local (raccourci bureau)
├── supabase/
│   ├── schema.sql                     # Schéma SQL documenté complet
│   └── functions/send-push-notification/index.ts  # Edge Function FCM HTTP v1 (RS256 Web Crypto)
├── test/
│   ├── ai_prompt_builder_test.dart    # Prompt complet IA, fences markdown, validation JSON
│   ├── category_management_test.dart  # Icônes, palette hex, édition & réaffectation à la suppression
│   ├── pdf_export_test.dart           # Validation octets %PDF- Modèle 03
│   ├── recurrence_dedup_test.dart     # Anti-doublon désarchivage + re-clôture liste récurrente
│   └── widget_test.dart               # Parcours démo Auth → Interface 02 → En magasin → Panier (2)
├── supabase_config.example.json
├── supabase_config.json               # GITIGNORED (local seulement)
└── DOCUMENTATION_SMARTPANIER.md       # Ce fichier
```

---

## 4. Fonctionnalités Implémentées (État Actuel)

1. **Authentification & Comptes**
   - Email / mot de passe (messages de validation en **vert émeraude**), **Google Sign-In OAuth (PKCE)** avec `redirectTo: '${Uri.base.origin}/'` sur Web (`LaunchMode.platformDefault`) et `io.panierduo.app://login-callback` sur Android/iOS.
   - Mode local démo disponible uniquement lorsque Supabase n'est pas configuré (`--dart-define-from-file`).
2. **Foyer, Invitations Pré-remplies & Validation du Propriétaire**
   - `InviteLinkService` persiste `?invite=CODE` dans `SharedPreferences` dès le démarrage (`main.dart`) : conservé même après redirection Google OAuth ou inscription email !
   - Bannière verte sur `AuthScreen`, onglet *Rejoindre* pré-rempli sur `HouseholdOnboardingScreen`, et ouverture automatique de la popup **Invitation au foyer** pré-remplie sur `HomeShell` pour les comptes déjà connectés.
   - **Gestion complète des membres du foyer (`Mon compte → MEMBRES DU FOYER`)** : menu `⋮` pour le propriétaire (**Parent admin**, **Adulte**, **Enfant (à valider)**, **Retirer du foyer** avec confirmation), choix du rôle à l'acceptation d'une demande, et bouton **Quitter le foyer** pour les autres membres (appuyé sur RLS `hm_update_owner` & `hm_delete_self_or_owner`).
   - **Gestion complète des `Personnes` (cadeaux & événements)** : ajout, modification (nom, icône, couleur) et suppression avec confirmation & réaffectation, accessibles dans **`Mon compte → PERSONNES`** *et* dans **`Personnes de la liste`** d’une liste Événement.
   - Code d'invitation unique à 6 caractères + bouton **Partager** (**Web Share API `navigator.share`** sur mobile/navigateurs compatibles avec fallback presse-papiers) + bouton **Rejoindre** + carte **Demandes en attente (X)**.
   - **Plan Free sans blocage** : 10 foyers, 20 membres/foyer, 100 listes actives, catégories personnalisées et historique illimités.
3. **Validation par vote (Pouce vert 👍 / Pouce rouge 👎) & Notifications**
   - Les ajouts d'un profil `Enfant` (`HouseholdRole.child`) passent en `approval_status = 'pending'` dans un bandeau **À valider (X)** avec **pouce vert / pouce rouge**.
   - **Bouton rapide `👍👎` directement sur chaque ligne d'article en mode Préparation *ET* en mode Magasin** (à côté de l'appareil photo) : permet de **choisir la personne ciblée** (*Tout le foyer* ou un membre précis), prendre/joindre une photo et voter `👍` / `👎`.
   - Bandeau **`Avis demandés (X)`** en haut de la liste + affichage explicite sur la ligne (`⏳ Avis de Julie`, `👍 Validé par Julie`, `👎 Refusé par Julie` + prénoms des votants).
4. **Photos sur les ingrédients**
   - Bouton appareil photo sur chaque ligne de liste, dans `ItemEditorSheet` et dans `ArticleCreatorSheet` (caméra ou galerie, compression JPEG 640px hors-ligne, miniature cliquable pour agrandir / remplacer / retirer).
5. **Navigation & Barre de listes verrouillable**
   - Bouton **Précédent** (Android / navigateur) géré via `PopScope` + pile `_tabHistory` (revient à l'onglet précédent au lieu de quitter l'app).
   - Barre horizontale scrollable des listes actives en haut de **Courses** (défilement tactile, souris et trackpad via `scrollBehavior`) + **glissement gauche/droite sur la carte principale** pour passer à la liste suivante/précédente + bouton **cadenas** (verrouille barre & swipe pour éviter les changements accidentels).
   - **Tri alphabétique français** (insensible à la casse et aux accents) dans **`Articles → Mes articles`** et **`Articles → Suggestions`**.
   - **Bouton `Tout replier` / `Tout ouvrir`** (`CollapseAllSectionsRow`) dans `Courses`, `_QuickAddSheet`, `Articles → Mes articles` et `Articles → Suggestions`.
   - **Filtre par rayons scrollable verticalement** dans `Choisir un article` (`_QuickAddSheet`) sous `Tous` / `Favoris` / `Top achats` (rangée `Tous/Favoris/Top` scrollable horizontalement, hauteur calculée dynamiquement au-dessus du clavier virtuel sans overflow, et filtres rayons repliés automatiquement pendant une recherche avec clavier ouvert pour afficher immédiatement les résultats).
   - **Bouton `Annuler` (`↩️`) à côté de `Panier` dans la pilule flottante** (`undoLastRemoveItem`) : restaure les 15 derniers articles supprimés par erreur (local + Supabase).
   - **Suppression d'un article du catalogue** : supprime aussi automatiquement toutes ses occurrences dans les listes (local + Supabase), avec confirmation indiquant le nombre d'occurrences retirées.
   - **Magasins par article (optionnel, incluant `Pharmacie`)** : sélection rapide sur chaque article et ligne de liste (`StoreSelectorField`, `StoreDirectory.suggestions` avec *Pharmacie*, *Leclerc*, *Carrefour*, *Lidl*, *Boulangerie*, *Boucherie*, *Primeur*, *Biocoop*… + ajout libre), **propagation immédiate** aux articles non cochés déjà présents dans les listes actives lors de l'édition dans le catalogue, et **filtre par magasin dans `Courses`** (modes Préparation et Magasin) affiché automatiquement dès qu’au moins un article a un magasin.
6. **Rayons propres & Modèles de listes Événements / Cadeaux**
   - Onglet catalogue remis sur **`Rayons`** (uniquement les rayons de magasin : *Fruits & Légumes*, *Frais*, *Épicerie*…, avec 51 icônes, 24 couleurs + palette libre HSL + `#RRGGBB`, suppression avec réaffectation et suggestions de rayons).
   - **`Nouvelle liste`** propose un type (`Courses` vs **`Événement / Cadeaux`**), une date optionnelle, des **modèles rapides affichés en `Wrap` sans coupure** en 1 tap (*Courses semaine*, *Noël*, *Anniversaire*, *Cadeaux*, *Soirée / Repas*, *Barbecue*, *Vacances*, *Rentrée scolaire*), et un sélecteur **« Pour qui ? »** (toutes les personnes enregistrées + suggestions + **`+ Personne`**) qui **ajoute automatiquement la personne au nom de la liste** (ex. *Anniversaire Lucas*).
   - **Réorganisation haut/bas des listes actives (`Mes listes`)** par glisser-déposer (`ReorderableListView`, ordre persisté dans `SharedPreferences` et reflété dans `Courses`).
   - Dans une liste **`Événement / Cadeaux`**, **toutes les personnes créées restent visibles** dans la barre horizontale (même à 0 article) avec le bouton **`+ Personne`** sur place — sans jamais polluer les listes de courses.
7. **Thème clair par défaut & 9 arrière-plans**
   - Light mode par défaut + 6 thèmes + 9 arrière-plans `CustomPainter` (*Uni*, *Lueur douce*, *Dégradé*, *Points*, *Grille fine*, *Formes douces*, *Fruits*, *Légumes*, *Nature*).
8. **APK `smartpanier.apk` signé**
   - Renommé `smartpanier.apk` et signé avec un keystore release persistant (secrets GitHub Actions `ANDROID_KEYSTORE_*`) pour des mises à jour Android fluides par-dessus l'ancienne version.
9. **SmartPanier IA (workflow humain-dans-la-boucle, zéro coût d'API) & icônes emoji par article**
   - **Onglet dédié `IA` au style premium** (badge dégradé violet/or dans la barre de navigation + compteur des demandes en attente pour l'admin).
   - **3 types de demandes (Top 3)** : *🍽️ Idée repas / menu*, *📝 Ajout texte / dictée*, *📸 Scan ticket / photo* (photo compressée en `1280px` qualité `72` pour garder les prix lisibles).
   - **Suivi utilisateur (`Mes demandes`)** avec badges explicites : **`En attente de traitement`** (ambre), **`Traitée ✓`** (émeraude), **`Refusée`** (rouge), nombre d'articles appliqués et note admin. **Regroupement par catégorie** (`Idée repas`, `Ajout texte`, `Scan ticket`, `Enrichir les icônes`) avec sections **repliables/dépliables** (`Tout replier`/`Tout ouvrir`) et bouton **`Annuler` / `Supprimer`** (avec confirmation pour les demandes déjà traitées/refusées ; les recettes, articles et listes déjà créés sont conservés grâce à `ON DELETE SET NULL`).
   - **Onglet `Admin` strictement réservé à `jadesteban@gmail.com`** (vérifié côté UI *et* RLS / RPC `SECURITY DEFINER` Postgres) : aperçu/zoom photo, bouton **`Copier le prompt complet`** (inclut les rayons du foyer, les magasins dont `Pharmacie`, les unités, la liste cible et le schéma JSON avec emoji `icon`), champ **`Coller le résultat IA (JSON)`** + **`Appliquer pour l’utilisateur`** (retire automatiquement les fences ```` ```json ```` et applique même cross-foyer), et **`Refuser`** avec motif optionnel.
   - **Enrichissement `icon_emoji`** : colonne `icon_emoji text` sur `products` et `shopping_list_items`, affichée dans les tuiles de `Courses` (Préparation & Magasin), `Choisir un article` et `Articles → Mes articles` dès qu'aucune photo n'est définie. Édition manuelle dans `ArticleCreatorSheet` avec champ compact `62px` et pastille `×` flottante (ne tronque plus l’emoji).
   - **Scan ticket (`receipt_scan`) en `pièce` par défaut + listes & sélection multiple** : le prompt `AiPromptBuilder` impose `"unit": "pièce"` et `"quantity": 1` (avec le grammage éventuel dans `"note"`) pour les produits emballés à prix fixe afin d’éviter un affichage erroné `€ / kg` ; `"kg"`/`"g"` est réservé au vrac pesé. Les articles Picard `Bibimbap` et `Mezze` déjà importés en `g` ont été corrigés en `pièce` (`default_quantity = 1`) dans `public.products` et dans `public.ai_requests.result_json`.
     - **Avant validation (Admin)** : interrupteur **`Créer une liste de courses`** (activé par défaut) + champ **`Nom de la liste (modifiable)`** pré-rempli automatiquement avec le magasin détecté dès le collage du JSON (+ résumé articles / magasin / total estimé).
     - **Après validation (`IA → Demandes → Tickets scannés`)** : cartes dépliables par ticket (magasin, date, miniature zoomable, nombre d’articles, total estimé, bouton `Liste` en 1 tap) + mode **sélection multiple** (`Sélectionner` / appui long, `Tout`/`Aucune`, pilule flottante **`Générer la liste`** / **`Liste globale`**) via `createShoppingListFromReceiptScans` (déduplication stricte catalogue + fusion intelligente des quantités + respect de l’unité corrigée du catalogue).
   - **Notifications bidirectionnelles** : trigger SQL `ai_request_created` vers l'admin lors d'un envoi, et notifications `ai_request_completed` / `ai_request_rejected` vers le demandeur après traitement.
   - **Recettes complètes & `Mes recettes`** :
     - Dans *Recette / Repas*, l’utilisateur peut **coller le texte de sa recette**, **ajouter une photo** (livre / capture) ou **demander une idée à l’IA**, avec **exemples rapides en 1 tap** (*5 repas famille*, *J’ai ça dans le frigo*, *Express 20 min*, *Léger & équilibré*, *Coller ma recette*) et **dictée vocale (`🎙️ Dicter`)** via Web Speech API `fr-FR` sur Web (et focus instantané + guidage micro clavier sur APK/iOS). Le prompt généré s’adapte automatiquement au cas et demande la fusion préalable des ingrédients en double.
     - **Exemples rapides dynamiques** adaptés au **mini-formulaire repliable `Foyer, préférences & allergies`** (`AiMealProfile`, persisté par foyer : *Adultes/Enfants*, *13 préférences/styles*, *9 allergies/intolérances*, champ libre *On aime / à éviter*) — ces réglages sont aussi injectés automatiquement dans le prompt complet copié par l’admin (`PROFIL FOYER, PRÉFÉRENCES & ALLERGIES`).
     - **Fusion intelligente des ingrédients dans les listes** (`AppUnits.normalizeIngredientKey` + `AppUnits.tryMergeQuantities` côté Dart, et `normalize_ingredient_key` + `try_merge_qty_unit` côté Supabase) : fusionne par `product_id` ou nom normalisé (casse, accents, `œ→oe`, singulier/pluriel), additionne les unités identiques et convertit `g ↔ kg` / `cL ↔ L` (ex. `500 g + 1 kg → 1,5 kg`, `20 cL + 1 L → 1,2 L`). Les unités incompatibles (`pack` vs `g`) restent sur deux lignes distinctes.
     - Option **« Créer une nouvelle liste dédiée »** (activée par défaut) : la liste de courses est créée **au moment où l’admin applique le JSON** (pas de liste vide en attente).
     - **Déduplication stricte dans le catalogue `products`** : si un article existe déjà (insensible à la casse), il **n’est pas recréé** et ses réglages sont conservés (on réutilise son `product_id`, et on complète `icon_emoji` uniquement s’il était vide ; pour `receipt_scan`, prix/marque/magasin sont enrichis).
     - Rubrique **`Mes recettes`** dans l’onglet `IA` (`Demandes` | `Recettes (X)` | `Admin`) ouvrant `RecipeDetailScreen` (bannière hero, portions/temps/difficulté, ingrédients avec emoji, **étapes numérotées cochables**, astuce, ouverture de la liste liée ou création d’une nouvelle liste en 1 tap).

---

## 5. Modèle de Données Supabase (`public`)

### Tables (toutes avec RLS activé + publiées dans `supabase_realtime`)

| Table | Rôle | Colonnes clés |
| --- | --- | --- |
| `users` | Profils utilisateurs | `id (uuid)`, `display_name`, `avatar_url`, `color`, `subscription_tier (free/pro)` |
| `households` | Foyers collaboratifs | `id`, `name`, `invite_code (unique)`, `owner_id` |
| `household_members` | Membres & rôles | `(household_id, user_id)`, `role (owner/admin/member/child)`, `joined_at` |
| `household_join_requests` | Demandes en attente | `id`, `household_id`, `user_id`, `requester_name`, `requester_color`, `status (pending/approved/rejected)` |
| `categories` | Rayons globaux (9) & custom | `id`, `household_id (nullable)`, `name`, `icon`, `color_hex`, `sort_order` |
| `household_category_orders` | Ordre & surcharges par foyer | `(household_id, category_id)`, `sort_order`, `custom_name`, `custom_icon`, `custom_color_hex`, `is_hidden` |
| `products` | Catalogue intelligent | `id`, `household_id`, `name`, `default_category_id`, `default_unit`, `brand`, `default_price`, `default_store`, `photo_url`, **`icon_emoji`**, `is_favorite`, `purchase_count`, `last_purchased_at` |
| `shopping_lists` | Listes perso & partagées | `id`, `household_id`, `owner_id`, `visibility`, `name`, `kind`, `status`, `scheduled_date`, `recurrence`, `color_hex`, `completed_at` |
| `shopping_list_items` | Articles d'une liste | `id`, `list_id`, `product_id`, `name`, `category_id`, `quantity`, `unit`, `brand`, `unit_price`, `store`, `photo_url`, **`icon_emoji`**, `note`, `added_by_user_id`, `is_checked`, `approval_status`, `needs_vote`, `vote_target_user_id`, `votes` |
| **`ai_requests`** | **Demandes IA (humain-dans-la-boucle)** | `id`, `household_id`, `list_id`, `requester_user_id`, `requester_name`, `request_type`, `input_text`, `photo_url`, `ai_prompt`, `status`, `result_json`, `admin_note`, `applied_count`, `created_at`, `completed_at` |
| **`recipes`** | **Recettes du foyer** | `id`, `household_id`, `created_by_user_id`, `source_request_id`, `linked_list_id`, `title`, `description`, `emoji`, `photo_url`, `servings`, `prep_minutes`, `cook_minutes`, `difficulty`, `tags`, `ingredients (jsonb)`, `steps (jsonb)`, `tips`, `created_at` |
| `household_notifications` | Fil d'activité temps réel | `id`, `household_id`, `actor_user_id`, `type`, `title`, `body`, `list_id`, `read_by` (politique `DELETE` active) |
| `device_push_tokens` | Jetons FCM par appareil | `id`, `user_id`, `household_id`, `token (unique)`, `platform (android/ios/web)` |
| `plan_limits` | Limites freemium | `tier (free/pro)`, `max_households`, `max_members_per_household`, `max_active_lists`, `custom_categories_enabled`, `unlimited_history_enabled` |

### Fonctions / RPC `SECURITY DEFINER` (`search_path = ''`, `authenticated` uniquement)
- `is_household_member(p_household_id uuid)` → `boolean`
- `can_access_list(p_list_id uuid)` → `boolean`
- `join_household_by_code(p_code text)` → *(ancienne RPC conservée, remplacée côté app par le flux avec validation)*
- `request_join_household_by_code(p_code text)` → crée/met à jour la demande `pending` + notifie le propriétaire
- `approve_join_request(p_request_id uuid, p_role household_role)` → réserve propriétaire, insère dans `household_members` (`joined_at = now()`) + notifie
- `reject_join_request(p_request_id uuid)` → réserve propriétaire, passe en `rejected`
- `apply_ai_request_result(p_request_id uuid, p_result jsonb, p_admin_note text)` → réservée admin (`jadesteban@gmail.com`), upsert `products` (avec `icon_emoji`, `default_store`, `brand`, `default_price`), ajoute/met à jour `shopping_list_items` si applicable, passe la demande à `completed` et notifie le foyer demandeur (`ai_request_completed`)
- `reject_ai_request(p_request_id uuid, p_admin_note text)` → réservée admin, passe à `rejected` et notifie (`ai_request_rejected`)
- Trigger `trg_notify_admin_on_ai_request` → notifie l'admin (`ai_request_created`) à chaque insertion dans `public.ai_requests`

### Edge Function déployée
- `send-push-notification` (`verify_jwt: true`, `ACTIVE`) : vérifie JWT + appartenance au foyer, lit `FIREBASE_SERVICE_ACCOUNT_JSON`, envoie via **FCM HTTP v1** à tous les autres appareils du foyer et supprime automatiquement les jetons `UNREGISTERED` / `INVALID_ARGUMENT`.

### Migrations appliquées (chronologique)
1. `panierduo_tables_and_triggers`
2. `panierduo_rls_functions_realtime_seed`
3. `add_missing_fk_indexes`
4. `add_brand_and_price_columns`
5. `family_roles_approvals_notifications_agenda`
6. `household_category_overrides_and_realtime`
7. `household_notifications_delete_policy`
8. `shopping_lists_color_hex`
9. `device_push_tokens_table`
10. `household_join_requests_and_approval`
11. `add_missing_tables_to_realtime`
12. `v2_features` (`supabase/migrations/20261223_v2_features.sql`) — appliquée et vérifiée le 23/12/2026 (plan Free étendu, `categories.kind`, `custom_kind`, `photo_url`, `needs_vote`, `votes`)
13. `shopping_list_kind` (`supabase/migrations/20261223_list_kind.sql`) — appliquée le 23/12/2026 (`shopping_lists.kind`: `'shopping' | 'event'`)
14. `vote_target_user_id` (`supabase/migrations/20261223_vote_target.sql`) — appliquée le 23/12/2026 (`shopping_list_items.vote_target_user_id`)
15. `article_stores` (`supabase/migrations/20261223_article_stores.sql`) — appliquée le 23/12/2026 (`products.default_store`, `shopping_list_items.store`)
16. `split_epicerie_and_align_milk` & `reclassify_epicerie_and_milk` (`supabase/migrations/20261224_split_epicerie.sql`) — appliquées le 24/12/2026 (*Épicerie* → *Épicerie salée*, ajout *Huiles & Condiments*, *Petit-déj & Sucré*, *Apéro & Snacks*, *Fêtes & Cadeaux*, laits alignés en *Frais & Crèmerie*)
17. `ai_requests_and_emoji` (`supabase/migrations/20261224_ai_requests_and_emoji.sql`) — appliquée et vérifiée le 24/12/2026 (`products.icon_emoji`, `shopping_list_items.icon_emoji`, table `public.ai_requests` + RLS + Realtime + trigger `trg_notify_admin_on_ai_request` + RPCs `apply_ai_request_result` & `reject_ai_request`)
18. `recipes_and_dedup` (`supabase/migrations/20261224_recipes_and_dedup.sql`) — appliquée et vérifiée le 24/12/2026 (table `public.recipes` + RLS + Realtime + mise à jour `apply_ai_request_result` : déduplication stricte `products`, création auto liste dédiée `create_new_list`, sauvegarde fiche recette)
19. `smart_ingredient_merge` (`supabase/migrations/20261224_smart_ingredient_merge.sql`) — appliquée et vérifiée le 24/12/2026 (fonctions SQL `normalize_ingredient_key`, `normalize_unit_label`, `try_merge_qty_unit` + fusion intelligente dans `apply_ai_request_result` avec compteur de fusions dans la notification)
20. `fix_notifications_type_check` (`supabase/migrations/20261224_fix_notifications_type_check.sql`) — appliquée et vérifiée le 24/12/2026 (ajout de `ai_request_created`, `ai_request_completed`, `ai_request_rejected`, `join_request`, `join_approved` à la contrainte `CHECK` de `household_notifications`)
21. `multi_recipes_images_status` (`supabase/migrations/20261224_multi_recipes_images_status.sql`) — appliquée et vérifiée le 24/12/2026 (`recipes.image_url`, `is_favorite`, `is_done`, `done_at` + support tableau `"recipes": [...]` par plat dans `apply_ai_request_result` avec rétrocompatibilité `"recipe"`)
22. `ai_enrich_icons` (`supabase/migrations/20261224_ai_enrich_icons.sql`) — appliquée et vérifiée le 24/12/2026 (`enrich_icons` ajouté à `ai_requests_request_type_check` + `notify_admin_on_ai_request` + `apply_ai_request_result` mettant à jour `products.icon_emoji` et `shopping_list_items.icon_emoji` sans créer d’articles)
23. `audit_hardening` (`supabase/migrations/20261224_audit_hardening.sql`) — appliquée et vérifiée le 24/12/2026 (suppression RPC legacy `join_household_by_code`, `revoke` REST sur `notify_admin_on_ai_request`, index `idx_shopping_items_vote_target`, normalisation `Coca zero`)
24. `ai_requests_allow_delete_own_all_statuses` (`supabase/migrations/20261224_ai_requests_delete_own.sql`) — appliquée et vérifiée le 24/12/2026 (politique RLS `ai_requests_delete` autorisant le demandeur à supprimer ses propres demandes quel que soit leur statut, en plus de l’admin)
25. `fix_items_insert_upsert_rls` (`supabase/migrations/20261224_fix_items_insert_upsert_rls.sql`) — appliquée et vérifiée le 24/12/2026 (corrige le rejet silencieux `42501` lors d’un `upsert()` par un autre membre du foyer : validation enfant, coche, vote, édition, photo)
26. `fix_lists_insert_upsert_rls` (`supabase/migrations/20261224_fix_lists_insert_upsert_rls.sql`) — appliquée et vérifiée le 24/12/2026 (même correctif `upsert()` pour les listes partagées du foyer)

---

## 6. Configuration & Secrets Requis

### Local (`supabase_config.json`, gitignoré)
```json
{
  "SUPABASE_URL": "https://chnetcjknfavetvrchje.supabase.co",
  "SUPABASE_ANON_KEY": "<clé publishable Supabase>"
}
```

### GitHub Actions Secrets (`ntc30/panierduo`)
- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` *(keystore release persistant pour signer `smartpanier.apk`)*

### Supabase Auth URL Configuration (à vérifier dans le dashboard)
- **Site URL :** `https://panierduo.pages.dev`
- **Redirect URLs :**
  - `https://panierduo.pages.dev/**`
  - `https://panierduo.pages.dev/`
  - `http://localhost:8080/**`
  - `http://192.168.1.145:8080/**`
  - `io.panierduo.app://login-callback`

### Pour finaliser les vrais push écran verrouillé (FCM) — étape restante
- **Android : prêt côté code** (`android/app/google-services.json` présent, plugin Gradle `com.google.gms.google-services: 4.6.0`, `POST_NOTIFICATIONS`, `firebase_core`, `firebase_messaging`, `PushNotificationService`).
- **Serveur Supabase :** coller le contenu de la clé privée de compte de service (`smartpanier-2eeb1-firebase-adminsdk-*.json`) dans le secret **`FIREBASE_SERVICE_ACCOUNT_JSON`** sur https://supabase.com/dashboard/project/chnetcjknfavetvrchje/settings/functions (jamais dans Git !).
- **Web Push PWA (prêt côté code) :** clé publique VAPID et `webAppId` (`1:112136437507:web:9b744717cd37fd8f56f336`) intégrés dans `PushNotificationService` et `web/firebase-messaging-sw.js`. Fonctionne sur Chrome/Edge/Android et sur **iPhone / iPad (iOS 16.4+) une fois la PWA ajoutée à l’écran d’accueil**.

---

## 7. Commandes de Développement, Test & Déploiement

> Toujours passer **`--no-version-check`** à `flutter` sur cette machine (évite un blocage réseau).

### Lancer les tests (14/14)
```powershell
flutter --no-version-check test
```

### Compiler le Web release pour Cloudflare Pages
```powershell
flutter --no-version-check build web --release --base-href / --dart-define-from-file=supabase_config.json
```

### Test rapide sur téléphone en Wi-Fi local
Utiliser le raccourci bureau **`PanierDuo - Serveur Tel.lnk`** ou :
```powershell
powershell -ExecutionPolicy Bypass -File scripts/start_phone_server.ps1
```

### Déploiement APK Android
Automatique sur chaque `push` vers `main` modifiant `lib/**`, `android/**`, `pubspec.yaml`, `pubspec.lock` ou `.github/workflows/android-apk.yml`.  
Résultat publié sur : https://github.com/ntc30/panierduo/releases/latest/download/smartpanier.apk

---

## 8. Pièges Connus & Conventions Verrouillées

1. **Ne pas utiliser `package:panier_duo/...`** : le nom du package dans `pubspec.yaml` est **`courses_app`**.
2. **`supabase_flutter 2.18.6`** utilise `publishableKey:` (pas `anonKey:`).
3. **`dart_pdf` (`pdf 3.14.0`)** : Helvetica standard ne gère pas `œ`/`€`/`’`/`•` → toujours passer le texte dans `PdfExportService._safe()`. Ne pas définir à la fois `pageFormat`/`margin` et `pageTheme` sur `pw.MultiPage`.
4. **Clés `SharedPreferences` & URLs historiques conservées** : les clés internes (`panierduo_*`), le deep link `io.panierduo.app://`, l'URL Cloudflare `panierduo.pages.dev` et le dépôt `ntc30/panierduo` gardent leurs noms techniques pour éviter de déconnecter les comptes existants.
5. **Authentification Git locale vs plugin GitHub** : sur ce PC, le `gh` plugin est connecté à `ntc30`, tandis que le credential manager `git` est sur `jadesteban-prog`. Pour pousser sur `ntc30/panierduo` sans toucher aux credentials Windows, utiliser l'API Git Data via `gh`.
6. **Environnement local** : Node `v16.15.0` (trop ancien pour `wrangler` récent) et **pas d'Android SDK local** → déploiement Web via API Cloudflare Pages Direct Upload, compilation APK via GitHub Actions.
7. **Ne pas afficher le mot « PanierDuo » ni « SmartPanier »** dans la barre supérieure de l'onglet **Courses** (choix utilisateur pour garder la barre compacte sur mobile).
8. **Ne pas remettre de barre de progression horizontale** à l'intérieur des cartes de **Mes listes** (choix utilisateur).
9. **Ne compiler / déployer le site Web et l’APK Android que lorsque l’utilisateur le demande explicitement.**
10. **CI Android (`android-apk.yml`)** : utiliser **Java 21** (`temurin`) car AGP `9.3.1` / Lint (`image_picker_android`) appelle `List.removeLast()` (API Java 21).

---

## 9. Prompt de Reprise Rapide (à copier-coller pour une autre IA)

```text
Tu reprends le projet Flutter "SmartPanier" (package Dart `courses_app`) dans `d:\PROGRAMMATION\Courses`.
Lis d'abord `DOCUMENTATION_SMARTPANIER.md` à la racine du projet.
Points clés :
- Frontend Flutter 3.50.4 / Dart 3.14.4 / Riverpod 3.5, déployé en Web PWA sur Cloudflare Pages (https://panierduo.pages.dev/) avec `--base-href /`.
- APK Android compilé via GitHub Actions sur `ntc30/panierduo` -> GitHub Release `latest` (`smartpanier.apk`).
- Backend Supabase `panierduo` (`chnetcjknfavetvrchje`, eu-west-3) : RLS actif sur toutes les tables, 10 tables dans `supabase_realtime`, Edge Function `send-push-notification` déployée (FCM HTTP v1).
- Toujours lancer flutter avec `--no-version-check`.
- Ne jamais committer `supabase_config.json` ni exposer de clé `service_role`.
- **Règle obligatoire : à chaque nouvelle mise à jour, mets à jour `DOCUMENTATION_SMARTPANIER.md` (date, fonctionnalités, schéma/migrations, déploiement et pièges éventuels) avant de terminer.**
- Réponds en français de façon concise avec des liens file:// cliquables.

Voici ma nouvelle demande :
[Décris ici la modification ou la fonctionnalité souhaitée]
```
