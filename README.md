# PanierDuo — Liste de courses collaborative

Application Flutter (Android / iOS / Web PWA) pensée pour être publiée sur les stores et monétisée en freemium, avec architecture offline-first et schéma Supabase (PostgreSQL + Auth + RLS + Realtime).

## Structure du projet

```text
lib/
├── core/
│   ├── constants/        # Unités & quotas freemium (plan_tier: free | pro)
│   ├── platform/         # Haptique cross-platform (imports conditionnels) & Wake Lock
│   └── theme/            # Material 3 Dark Mode (défaut) & Light Mode
├── data/
│   ├── models/           # Modèles alignés sur PostgreSQL (JSON + copyWith)
│   ├── repositories/     # Abstraction ShoppingRepository (Local & squelette Supabase)
│   └── seed/             # Données réalistes de démonstration
└── features/
    ├── shopping/         # Écran principal (Préparation / En magasin), ajout rapide, essentiels
    ├── lists/            # Listes actives / archivées, perso / partagées
    ├── catalog/          # Favoris, Top achats & réorganisation drag & drop des rayons
    ├── household/        # Foyer, code d'invitation, simulation temps réel, aperçu Free/Pro
    └── shell/            # Navigation principale
supabase/
└── schema.sql            # Schéma PostgreSQL complet, triggers, RLS et Realtime
```

## Tester rapidement sur votre téléphone (Hot Reload)

### 1. Flutter Web (PWA mobile-first) sur le réseau Wi-Fi local
Connectez votre PC et votre téléphone au **même Wi-Fi**, puis lancez :

```powershell
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080 --no-version-check
```

Ouvrez ensuite dans le navigateur de votre téléphone (Chrome / Safari) :
- **`http://192.168.1.145:8080`** *(IP locale détectée sur ce PC — vérifiable avec `ipconfig`)*

Dans le terminal Flutter, appuyez sur `r` (Hot Reload) ou `R` (Hot Restart) après chaque modification.

> **Astuce pare-feu Windows** : si la page ne charge pas sur le téléphone, autorisez le port `8080` en entrée dans le pare-feu Windows (réseau privé).

### 2. Android natif (USB ou Wi-Fi)
- **Par câble USB** (avec le débogage USB activé sur le téléphone) :
  ```powershell
  flutter devices
  flutter run --no-version-check
  ```
- **Sans fil (Android 11+)** : activez *Débogage sans fil* dans les options développeur, puis :
  ```powershell
  adb pair <IP_TELEPHONE>:<PORT_ASSOCIATION>
  adb connect <IP_TELEPHONE>:<PORT_CONNEXION>
  flutter run --no-version-check
  ```

### 3. Build Web PWA (production)
```powershell
flutter build web --release --no-version-check
```

## Brancher Supabase (Temps réel multi-utilisateurs & Auth)
1. Créez un projet sur [Supabase](https://supabase.com).
2. Exécutez `supabase/schema.sql` dans l'éditeur SQL.
3. Activez les fournisseurs d'auth souhaités (Email/Mot de passe, Google, Apple).
4. Ajoutez `supabase_flutter` à `pubspec.yaml` et implémentez `SupabaseShoppingRepository` dans `lib/data/repositories/supabase_shopping_repository.dart`.
5. Lancez avec :
   ```powershell
   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
   ```
