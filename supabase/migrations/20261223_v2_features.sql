-- =============================================================================
-- SmartPanier — Migration v2 :
-- 1. Plan Free étendu sans blocage (10 foyers, 20 membres, 100 listes, tout inclus)
-- 2. Sous-groupes de catégories (aisle / person / event)
-- 3. Photos sur les produits et articles de liste (data URL compressée ou URL)
-- 4. Votes pouce vert / pouce rouge (needs_vote + votes jsonb)
-- =============================================================================

-- 1. Plan Free sans blocage
update public.plan_limits
set max_households = 10,
    max_members_per_household = 20,
    max_active_lists = 100,
    custom_categories_enabled = true,
    unlimited_history_enabled = true
where tier = 'free';

update public.plan_limits
set max_households = 50,
    max_members_per_household = 100,
    max_active_lists = 1000,
    custom_categories_enabled = true,
    unlimited_history_enabled = true
where tier = 'pro';

-- 2. Type de catégorie : Rayons / Personnes / Événements
alter table public.categories
  add column if not exists kind text not null default 'aisle'
    check (kind in ('aisle', 'person', 'event'));

alter table public.household_category_orders
  add column if not exists custom_kind text
    check (custom_kind is null or custom_kind in ('aisle', 'person', 'event'));

-- 3. Photos sur les produits et les articles de liste
alter table public.products
  add column if not exists photo_url text;

alter table public.shopping_list_items
  add column if not exists photo_url text;

-- 4. Validation collaborative par vote (pouce vert / pouce rouge)
alter table public.shopping_list_items
  add column if not exists needs_vote boolean not null default false,
  add column if not exists votes jsonb not null default '{}'::jsonb;
