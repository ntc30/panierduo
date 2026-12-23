# SmartPanier — Documentation Technique & Guide de Reprise (IA / Dev)

> **Dernière mise à jour :** 23 décembre 2026  
> **Application :** SmartPanier (liste de courses collaborative temps réel, hors-ligne, freemium)  
> **Codebase :** Flutter unique (Web PWA · Android APK · iOS PWA) + Supabase (PostgreSQL · Auth · Realtime · Edge Functions)

> **Règle obligatoire (IA / Dev) :** à chaque nouvelle mise à jour (fonctionnalité, schéma Supabase, migration, Edge Function, workflow CI/CD, déploiement ou correction importante), **mettre immédiatement à jour `DOCUMENTATION_SMARTPANIER.md`** (date, section concernée, migrations, changelog et prompt de reprise si nécessaire) avant de clôturer la tâche.

---

## 1. Liens et Ressources en Production

| Ressource | URL / Identifiant |
| --- | --- |
| **Application Web / PWA (HTTPS)** | https://panierduo.pages.dev/ |
| **Téléchargement APK Android (direct)** | https://github.com/ntc30/panierduo/releases/latest/download/panierduo-android.apk |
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
- **Design system :** Material 3 épuré, Dark / Light mode, **6 palettes de thèmes** + **6 arrière-plans `CustomPainter`**
- **Backend / BDD / Auth / Realtime :** Supabase (`supabase_flutter: ^2.18.6`)
- **Offline-first / Cache local :** `shared_preferences: ^2.5.6` (cache isolé `panierduo_cloud_cache_v1` en mode cloud)
- **PDF & Impression :** `pdf: ^3.14.0`, `printing: ^6.0.0` (Modèle 03 — Cartes Couleur par Rayon)
- **Utilitaires :** `wakelock_plus: ^1.8.2`, `url_launcher: ^6.3.3`, `uuid: ^4.7.0`, `crypto: ^3.0.8`, `web: ^1.1.2`
- **Hébergement Web PWA :** Cloudflare Pages (déploiement direct via API + `_headers` optimisé)
- **CI/CD Android APK :** GitHub Actions (`.github/workflows/android-apk.yml`) → GitHub Releases (`tag: latest`)
- **Push notifications fermées (préparé) :** Table `device_push_tokens` + Edge Function Deno `send-push-notification` (FCM HTTP v1)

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
│   │   │   ├── calendar_export*.dart  # Google Calendar URL + export .ics Apple Calendar
│   │   │   ├── haptics*.dart          # Retour haptique multi-plateforme
│   │   │   ├── pdf_export_service.dart# Génération PDF A4 Modèle 03 (Cartes Couleur par Rayon)
│   │   │   ├── pwa_install*.dart      # Détection Android/iOS/standalone + beforeinstallprompt
│   │   │   ├── system_notifications*.dart # Alertes système Web Notification API
│   │   │   └── wakelock_service.dart  # Écran allumé en mode En magasin
│   │   └── theme/
│   │       ├── app_colors.dart        # 6 AppThemePalette + 6 AppBackgroundStyle + 12 listPalette + hex helpers
│   │       ├── app_theme.dart         # Thèmes Dark & Light dynamiques par palette
│   │       └── themed_background.dart # ThemedBackground & BackgroundPreviewTile (CustomPainter)
│   ├── data/
│   │   ├── models/
│   │   │   ├── app_user.dart
│   │   │   ├── category.dart          # 43 iconOptions + 24 colorPalette
│   │   │   ├── household.dart         # HouseholdRole (owner, admin, member, child)
│   │   │   ├── household_notification.dart
│   │   │   ├── join_request.dart      # Demandes d'adhésion au foyer
│   │   │   ├── product.dart           # Marque, prix optionnels, favoris, purchaseCount (sans quantité catalogue)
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
│       │   ├── home_shell.dart                    # Navigation 5 onglets, auto-sync lifecycle + timer 25s, badge demandes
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
   - Email / mot de passe, **Google Sign-In OAuth (PKCE)** avec `redirectTo: '${Uri.base.origin}/'` sur Web (`LaunchMode.platformDefault`) et `io.panierduo.app://login-callback` sur Android/iOS.
   - Mode local démo disponible uniquement lorsque Supabase n'est pas configuré (`--dart-define-from-file`).
2. **Foyer, Invitations & Validation du Propriétaire**
   - Code d'invitation unique à 6 caractères + bouton **Partager** (copie message + lien `https://panierduo.pages.dev/?invite=CODE`).
   - Bouton **Rejoindre** dans **Mon compte** (accessible à tout compte existant) + pré-remplissage automatique via `?invite=CODE` à l'onboarding.
   - Toute demande passe par validation du propriétaire : carte **Demandes en attente (X)** + badge rouge sur l'onglet **Mon compte** → **Accepter (Adulte)** / **Accepter (Enfant)** / **Refuser**.
   - `fetchUserHouseholdId()` trie par `joined_at desc` : dès validation, le proche bascule automatiquement dans le foyer partagé.
3. **Profils Adulte / Enfant & Notifications**
   - Les ajouts d'un profil `Enfant` (`HouseholdRole.child`) passent en `approval_status = 'pending'` dans un bandeau **À valider (X)** pour les parents.
   - Panneau **Notifications** : suppression **une par une** (balayage gauche ou icône poubelle), **Tout lire**, **Tout effacer**, et bouton **Activer** pour les alertes système Web/PWA (`Notification` API).
   - Edge Function **`send-push-notification`** déployée (prête pour Firebase FCM dès ajout du secret `FIREBASE_SERVICE_ACCOUNT_JSON` + `google-services.json`).
4. **Synchronisation Temps Réel & Hors-Ligne**
   - Canal WebSocket `smartpanier_<householdId>` **idempotent** (ne se recrée plus à chaque évènement).
   - **Toutes les 10 tables** sont publiées dans `supabase_realtime`.
   - Filet de sécurité mobile : resynchronisation sur `AppLifecycleState.resumed` + timer **25 s** tant que l'app est ouverte + **pull-to-refresh** sur *Mes listes* et *Mon compte*.
   - Cache local isolé (`panierduo_cloud_cache_v1`) pour fonctionner en supermarché sans réseau.
5. **Courses (Interface 02 — Onglets Rayons + Carte Hero)**
   - Barre supérieure compacte sans nom d'app : bouton *Mode magasin / En magasin*, PDF, Notifications, Thème clair/sombre, Nouvelle liste.
   - Carte Hero teintée par la couleur de la liste : anneau de progression, date/récurrence, total estimé, avatars.
   - Catégories repliables/dépliables, feuille d'ajout rapide anti-fermeture accidentelle (`enableDrag: false`), tiroir **Panier (X)** avec total, pluriels français automatiques.
6. **Mes listes**
   - Cartes au **fond teinté transparent** (dégradé subtil selon `color_hex`, **sans barre/trait horizontal intérieur**).
   - Création & édition avec palette de **12 couleurs**, visibilité partagée/perso, planification, archivage, suppression et garde-fou anti-doublon lors de la clôture d'une liste récurrente.
7. **Agenda**
   - 3 vues commutables (**Semaine**, **Mois**, **À venir**).
   - Barre horizontale scrollable des listes (appui long pour glisser-déposer sur un jour), récurrences projetées `(réc.)`.
   - **Icône poubelle rouge** pour retirer une date + couleurs des listes + export **Google Agenda** et **Apple / `.ics`**.
8. **Articles & Rayons**
   - 3 onglets : **Mes articles** (catégorie + marque + prix optionnels, **pas de quantité**), **Suggestions** (~70 articles français prédéfinis avec interrupteurs), **Rayons** (glisser-déposer).
   - Éditeur de rayon complet : **43 icônes**, **24 couleurs rapides + palette libre HSL + code `#RRGGBB`**, aperçu en direct, édition et suppression avec réaffectation automatique des articles.
   - **Astuce architecture :** modifier ou supprimer un des 9 rayons globaux par défaut écrit une surcharge dans `household_category_orders` (`custom_name`, `custom_icon`, `custom_color_hex`, `is_hidden`) sans jamais impacter les autres foyers.
9. **Personnalisation (`Mon compte → Apparence & thèmes`)**
   - Mode sombre / clair
   - **6 thèmes :** *Émeraude*, *Océan*, *Indigo*, *Corail*, *Ambre*, *Lavande*
   - **6 arrière-plans `CustomPainter` :** *Uni*, *Lueur douce*, *Dégradé*, *Points*, *Grille fine*, *Formes douces*
10. **Export PDF (Modèle 03 — Cartes Couleur par Rayon)**
    - A4 avec bannière émeraude, cartes arrondies colorées par rayon, cases circulaires, marque/note/quantité/prix/total, impression & partage multi-plateforme.
11. **Installation Android & iOS**
    - Feuille d'installation au premier lancement Web (et dans *Mon compte → Installer sur Android / iPhone*).
    - **Android :** PWA en 1 tap (`beforeinstallprompt`) + bouton direct **Télécharger l’APK Android**.
    - **iOS :** guide Safari (*Partager → Sur l’écran d’accueil*) — installation **permanente et gratuite** en PWA (pas d'expiration 7 jours contrairement à un `.ipa` sideloadé sans compte Apple Developer à 99 €/an).
    - Icône émeraude adaptative **plein écran** (`mipmap-anydpi-v26` + full-bleed `ic_launcher_foreground.png`).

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
| `products` | Catalogue intelligent | `id`, `household_id`, `name`, `default_category_id`, `default_unit`, `brand`, `default_price`, `is_favorite`, `purchase_count`, `last_purchased_at` |
| `shopping_lists` | Listes perso & partagées | `id`, `household_id`, `owner_id`, `visibility`, `name`, `status`, `scheduled_date`, `recurrence`, `color_hex`, `completed_at` |
| `shopping_list_items` | Articles d'une liste | `id`, `list_id`, `product_id`, `name`, `category_id`, `quantity`, `unit`, `brand`, `unit_price`, `note`, `added_by_user_id`, `is_checked`, `approval_status` |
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

### Supabase Auth URL Configuration (à vérifier dans le dashboard)
- **Site URL :** `https://panierduo.pages.dev`
- **Redirect URLs :**
  - `https://panierduo.pages.dev/**`
  - `https://panierduo.pages.dev/`
  - `http://localhost:8080/**`
  - `http://192.168.1.145:8080/**`
  - `io.panierduo.app://login-callback`

### Pour finaliser les vrais push écran verrouillé (FCM) — étape restante
1. Créer un projet gratuit sur https://console.firebase.google.com/ et ajouter une app Android (`com.panierduo.courses_app`) → télécharger `google-services.json`.
2. Générer une clé privée de compte de service JSON → l'ajouter en secret **`FIREBASE_SERVICE_ACCOUNT_JSON`** dans Supabase Edge Functions Secrets.
3. Ajouter `firebase_core` + `firebase_messaging` côté Flutter + `android/app/google-services.json` + service worker Web Push.

---

## 7. Commandes de Développement, Test & Déploiement

> Toujours passer **`--no-version-check`** à `flutter` sur cette machine (évite un blocage réseau).

### Lancer les tests (5/5)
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
Résultat publié sur : https://github.com/ntc30/panierduo/releases/latest/download/panierduo-android.apk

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

---

## 9. Prompt de Reprise Rapide (à copier-coller pour une autre IA)

```text
Tu reprends le projet Flutter "SmartPanier" (package Dart `courses_app`) dans `d:\PROGRAMMATION\Courses`.
Lis d'abord `DOCUMENTATION_SMARTPANIER.md` à la racine du projet.
Points clés :
- Frontend Flutter 3.50.4 / Dart 3.14.4 / Riverpod 3.5, déployé en Web PWA sur Cloudflare Pages (https://panierduo.pages.dev/) avec `--base-href /`.
- APK Android compilé via GitHub Actions sur `ntc30/panierduo` -> GitHub Release `latest` (`panierduo-android.apk`).
- Backend Supabase `panierduo` (`chnetcjknfavetvrchje`, eu-west-3) : RLS actif sur toutes les tables, 10 tables dans `supabase_realtime`, Edge Function `send-push-notification` déployée (FCM HTTP v1).
- Toujours lancer flutter avec `--no-version-check`.
- Ne jamais committer `supabase_config.json` ni exposer de clé `service_role`.
- **Règle obligatoire : à chaque nouvelle mise à jour, mets à jour `DOCUMENTATION_SMARTPANIER.md` (date, fonctionnalités, schéma/migrations, déploiement et pièges éventuels) avant de terminer.**
- Réponds en français de façon concise avec des liens file:// cliquables.

Voici ma nouvelle demande :
[Décris ici la modification ou la fonctionnalité souhaitée]
```
