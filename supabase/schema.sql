-- =============================================================================
-- PanierDuo — Schéma PostgreSQL durci pour Supabase (Auth, RLS, Realtime)
-- =============================================================================

create extension if not exists "pgcrypto";

-- =============================================================================
-- 1. ENUMS
-- =============================================================================
do $$ begin
  create type public.subscription_tier as enum ('free', 'pro');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.household_role as enum ('owner', 'admin', 'member');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.shopping_list_status as enum ('active', 'archived');
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.shopping_list_visibility as enum ('personal', 'household');
exception when duplicate_object then null;
end $$;

-- =============================================================================
-- 2. TABLES
-- =============================================================================

create table if not exists public.users (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) > 0),
  avatar_url text,
  color text not null default '#10B981',
  subscription_tier public.subscription_tier not null default 'free',
  subscription_expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.households (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) > 0),
  invite_code text not null unique
    default upper(substring(replace(gen_random_uuid()::text, '-', ''), 1, 6)),
  owner_id uuid not null references public.users (id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.household_members (
  household_id uuid not null references public.households (id) on delete cascade,
  user_id uuid not null references public.users (id) on delete cascade,
  role public.household_role not null default 'member',
  joined_at timestamptz not null default now(),
  primary key (household_id, user_id)
);

create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  household_id uuid references public.households (id) on delete cascade,
  name text not null check (char_length(trim(name)) > 0),
  icon text not null default 'category',
  color_hex text not null default '#64748B',
  kind text not null default 'aisle' check (kind in ('aisle', 'person', 'event')),
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.household_category_orders (
  household_id uuid not null references public.households (id) on delete cascade,
  category_id uuid not null references public.categories (id) on delete cascade,
  sort_order integer not null,
  custom_name text check (custom_name is null or char_length(trim(custom_name)) > 0),
  custom_icon text,
  custom_color_hex text check (custom_color_hex is null or custom_color_hex ~ '^#[0-9A-Fa-f]{6}$'),
  custom_kind text check (custom_kind is null or custom_kind in ('aisle', 'person', 'event')),
  is_hidden boolean not null default false,
  primary key (household_id, category_id)
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  name text not null check (char_length(trim(name)) > 0),
  normalized_name text generated always as (lower(trim(name))) stored,
  default_category_id uuid references public.categories (id) on delete set null,
  default_unit text not null default 'pièce',
  default_quantity numeric(10, 2) not null default 1 check (default_quantity > 0),
  brand text,
  default_price numeric(10, 2) check (default_price is null or default_price >= 0),
  photo_url text,
  is_favorite boolean not null default false,
  purchase_count integer not null default 0 check (purchase_count >= 0),
  last_purchased_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (household_id, normalized_name)
);

create table if not exists public.shopping_lists (
  id uuid primary key default gen_random_uuid(),
  household_id uuid references public.households (id) on delete cascade,
  owner_id uuid not null references public.users (id) on delete cascade,
  visibility public.shopping_list_visibility not null default 'household',
  name text not null check (char_length(trim(name)) > 0),
  status public.shopping_list_status not null default 'active',
  color_hex text check (color_hex is null or color_hex ~ '^#[0-9A-Fa-f]{6}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  completed_at timestamptz,
  constraint personal_or_household_check check (
    (visibility = 'personal' and household_id is null) or
    (visibility = 'household' and household_id is not null)
  )
);

create table if not exists public.shopping_list_items (
  id uuid primary key default gen_random_uuid(),
  list_id uuid not null references public.shopping_lists (id) on delete cascade,
  product_id uuid references public.products (id) on delete set null,
  name text not null check (char_length(trim(name)) > 0),
  category_id uuid references public.categories (id) on delete set null,
  quantity numeric(10, 2) not null default 1 check (quantity > 0),
  unit text not null default 'pièce',
  brand text,
  unit_price numeric(10, 2) check (unit_price is null or unit_price >= 0),
  photo_url text,
  note text,
  added_by_user_id uuid not null references public.users (id) on delete restrict,
  is_checked boolean not null default false,
  checked_by_user_id uuid references public.users (id) on delete set null,
  checked_at timestamptz,
  needs_vote boolean not null default false,
  votes jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.plan_limits (
  tier public.subscription_tier primary key,
  max_households integer not null,
  max_members_per_household integer not null,
  max_active_lists integer not null,
  custom_categories_enabled boolean not null,
  unlimited_history_enabled boolean not null
);

insert into public.plan_limits (
  tier, max_households, max_members_per_household, max_active_lists,
  custom_categories_enabled, unlimited_history_enabled
) values
  ('free', 10, 20, 100, true, true),
  ('pro',  50, 100, 1000, true, true)
on conflict (tier) do nothing;

-- =============================================================================
-- 3. INDEXES
-- =============================================================================
create unique index if not exists idx_categories_global_name
  on public.categories (lower(name)) where household_id is null;
create index if not exists idx_household_members_user on public.household_members (user_id);
create index if not exists idx_categories_household on public.categories (household_id, sort_order);
create index if not exists idx_products_household_freq on public.products (household_id, purchase_count desc, last_purchased_at desc);
create index if not exists idx_products_household_fav on public.products (household_id, is_favorite) where is_favorite = true;
create index if not exists idx_products_default_cat on public.products (default_category_id);
create index if not exists idx_shopping_lists_household on public.shopping_lists (household_id, status);
create index if not exists idx_shopping_lists_owner on public.shopping_lists (owner_id, status);
create index if not exists idx_shopping_items_list on public.shopping_list_items (list_id, is_checked, category_id);
create index if not exists idx_shopping_items_product on public.shopping_list_items (product_id);
create index if not exists idx_shopping_items_category on public.shopping_list_items (category_id);
create index if not exists idx_shopping_items_checked_by on public.shopping_list_items (checked_by_user_id);
create index if not exists idx_shopping_items_added_by on public.shopping_list_items (added_by_user_id);
create index if not exists idx_hco_category on public.household_category_orders (category_id);
create index if not exists idx_households_owner on public.households (owner_id);

-- =============================================================================
-- 4. FONCTIONS UTILITAIRES & TRIGGERS
-- =============================================================================

create or replace function public.handle_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_users_updated_at on public.users;
create trigger trg_users_updated_at before update on public.users
  for each row execute function public.handle_updated_at();

drop trigger if exists trg_households_updated_at on public.households;
create trigger trg_households_updated_at before update on public.households
  for each row execute function public.handle_updated_at();

drop trigger if exists trg_products_updated_at on public.products;
create trigger trg_products_updated_at before update on public.products
  for each row execute function public.handle_updated_at();

drop trigger if exists trg_lists_updated_at on public.shopping_lists;
create trigger trg_lists_updated_at before update on public.shopping_lists
  for each row execute function public.handle_updated_at();

drop trigger if exists trg_items_updated_at on public.shopping_list_items;
create trigger trg_items_updated_at before update on public.shopping_list_items
  for each row execute function public.handle_updated_at();

create or replace function public.handle_new_auth_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.users (id, display_name, avatar_url, color)
  values (
    new.id,
    coalesce(
      new.raw_user_meta_data ->> 'display_name',
      new.raw_user_meta_data ->> 'full_name',
      new.raw_user_meta_data ->> 'name',
      split_part(new.email, '@', 1),
      'Membre'
    ),
    new.raw_user_meta_data ->> 'avatar_url',
    coalesce(new.raw_user_meta_data ->> 'color', '#10B981')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

create or replace function public.handle_item_checked_stats()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.is_checked = true and coalesce(old.is_checked, false) = false then
    new.checked_at = coalesce(new.checked_at, now());
    if new.product_id is not null then
      update public.products
      set purchase_count = purchase_count + 1,
          last_purchased_at = now(),
          default_quantity = new.quantity,
          default_unit = new.unit,
          default_category_id = coalesce(new.category_id, default_category_id)
      where id = new.product_id;
    end if;
  elsif new.is_checked = false and coalesce(old.is_checked, false) = true then
    new.checked_at = null;
    new.checked_by_user_id = null;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_item_checked_stats on public.shopping_list_items;
create trigger trg_item_checked_stats
  before update on public.shopping_list_items
  for each row execute function public.handle_item_checked_stats();

-- Helpers RLS SECURITY DEFINER avec search_path verrouillé et accès restreint à authenticated
create or replace function public.is_household_member(p_household_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.household_members hm
    where hm.household_id = p_household_id
      and hm.user_id = (select auth.uid())
  );
$$;

create or replace function public.can_access_list(p_list_id uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.shopping_lists l
    where l.id = p_list_id
      and (
        (l.visibility = 'personal' and l.owner_id = (select auth.uid())) or
        (l.visibility = 'household' and public.is_household_member(l.household_id))
      )
  );
$$;

create or replace function public.join_household_by_code(p_code text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid;
  v_household_id uuid;
  v_member_count integer;
  v_owner_tier public.subscription_tier;
  v_max_members integer;
begin
  v_uid := (select auth.uid());
  if v_uid is null then
    raise exception 'Authentification requise.';
  end if;

  select h.id, u.subscription_tier
  into v_household_id, v_owner_tier
  from public.households h
  join public.users u on u.id = h.owner_id
  where upper(h.invite_code) = upper(trim(p_code));

  if v_household_id is null then
    raise exception 'Code d''invitation invalide.';
  end if;

  select max_members_per_household into v_max_members
  from public.plan_limits where tier = v_owner_tier;

  select count(*) into v_member_count
  from public.household_members where household_id = v_household_id;

  if v_member_count >= v_max_members and not exists (
    select 1 from public.household_members
    where household_id = v_household_id and user_id = v_uid
  ) then
    raise exception 'Limite de membres atteinte pour le plan actuel.';
  end if;

  insert into public.household_members (household_id, user_id, role)
  values (v_household_id, v_uid, 'member')
  on conflict (household_id, user_id) do nothing;

  return v_household_id;
end;
$$;

-- Restriction d'exécution des fonctions privilégiées
revoke execute on function public.handle_new_auth_user() from public, anon, authenticated;
revoke execute on function public.handle_item_checked_stats() from public, anon, authenticated;
revoke execute on function public.is_household_member(uuid) from public, anon;
revoke execute on function public.can_access_list(uuid) from public, anon;
revoke execute on function public.join_household_by_code(text) from public, anon;
grant execute on function public.is_household_member(uuid) to authenticated;
grant execute on function public.can_access_list(uuid) to authenticated;
grant execute on function public.join_household_by_code(text) to authenticated;

-- Droits Data API explicites
grant select, insert, update, delete on
  public.users,
  public.households,
  public.household_members,
  public.categories,
  public.household_category_orders,
  public.products,
  public.shopping_lists,
  public.shopping_list_items
to authenticated;
grant select on public.plan_limits to anon, authenticated;

-- =============================================================================
-- 5. ROW LEVEL SECURITY (RLS)
-- =============================================================================
alter table public.users enable row level security;
alter table public.households enable row level security;
alter table public.household_members enable row level security;
alter table public.categories enable row level security;
alter table public.household_category_orders enable row level security;
alter table public.products enable row level security;
alter table public.shopping_lists enable row level security;
alter table public.shopping_list_items enable row level security;
alter table public.plan_limits enable row level security;

-- USERS
create policy "users_select_self_or_household" on public.users
  for select to authenticated using (
    id = (select auth.uid()) or exists (
      select 1
      from public.household_members hm1
      join public.household_members hm2 on hm1.household_id = hm2.household_id
      where hm1.user_id = (select auth.uid()) and hm2.user_id = users.id
    )
  );

create policy "users_insert_self" on public.users
  for insert to authenticated with check (id = (select auth.uid()));

create policy "users_update_self" on public.users
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- HOUSEHOLDS
create policy "households_select_member" on public.households
  for select to authenticated
  using (public.is_household_member(id) or owner_id = (select auth.uid()));

create policy "households_insert_owner" on public.households
  for insert to authenticated with check (owner_id = (select auth.uid()));

create policy "households_update_owner" on public.households
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy "households_delete_owner" on public.households
  for delete to authenticated using (owner_id = (select auth.uid()));

-- HOUSEHOLD_MEMBERS
create policy "hm_select_member" on public.household_members
  for select to authenticated using (public.is_household_member(household_id));

create policy "hm_insert_owner_self" on public.household_members
  for insert to authenticated with check (
    user_id = (select auth.uid()) and exists (
      select 1 from public.households h
      where h.id = household_id and h.owner_id = (select auth.uid())
    )
  );

create policy "hm_delete_self_or_owner" on public.household_members
  for delete to authenticated using (
    user_id = (select auth.uid()) or exists (
      select 1 from public.households h
      where h.id = household_id and h.owner_id = (select auth.uid())
    )
  );

-- CATEGORIES
create policy "categories_select" on public.categories
  for select to authenticated
  using (household_id is null or public.is_household_member(household_id));

create policy "categories_insert" on public.categories
  for insert to authenticated
  with check (household_id is not null and public.is_household_member(household_id));

create policy "categories_update" on public.categories
  for update to authenticated
  using (household_id is not null and public.is_household_member(household_id))
  with check (household_id is not null and public.is_household_member(household_id));

create policy "categories_delete" on public.categories
  for delete to authenticated
  using (household_id is not null and public.is_household_member(household_id));

-- HOUSEHOLD_CATEGORY_ORDERS
create policy "hco_all_member" on public.household_category_orders
  for all to authenticated
  using (public.is_household_member(household_id))
  with check (public.is_household_member(household_id));

-- PRODUCTS
create policy "products_all_member" on public.products
  for all to authenticated
  using (public.is_household_member(household_id))
  with check (public.is_household_member(household_id));

-- SHOPPING_LISTS
create policy "lists_select" on public.shopping_lists
  for select to authenticated using (
    (visibility = 'personal' and owner_id = (select auth.uid())) or
    (visibility = 'household' and public.is_household_member(household_id))
  );

create policy "lists_insert" on public.shopping_lists
  for insert to authenticated with check (
    owner_id = (select auth.uid()) and (
      visibility = 'personal' or public.is_household_member(household_id)
    )
  );

create policy "lists_update" on public.shopping_lists
  for update to authenticated
  using (
    (visibility = 'personal' and owner_id = (select auth.uid())) or
    (visibility = 'household' and public.is_household_member(household_id))
  )
  with check (
    (visibility = 'personal' and owner_id = (select auth.uid())) or
    (visibility = 'household' and public.is_household_member(household_id))
  );

create policy "lists_delete" on public.shopping_lists
  for delete to authenticated using (owner_id = (select auth.uid()));

-- SHOPPING_LIST_ITEMS
create policy "items_select" on public.shopping_list_items
  for select to authenticated using (public.can_access_list(list_id));

create policy "items_insert" on public.shopping_list_items
  for insert to authenticated with check (
    public.can_access_list(list_id) and added_by_user_id = (select auth.uid())
  );

create policy "items_update" on public.shopping_list_items
  for update to authenticated
  using (public.can_access_list(list_id))
  with check (public.can_access_list(list_id));

create policy "items_delete" on public.shopping_list_items
  for delete to authenticated using (public.can_access_list(list_id));

-- PLAN_LIMITS
create policy "plan_limits_read" on public.plan_limits
  for select to anon, authenticated using (true);

-- DEVICE_PUSH_TOKENS (FCM HTTP v1 pour notifications push fermées)
create table if not exists public.device_push_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users (id) on delete cascade,
  household_id uuid references public.households (id) on delete cascade,
  token text not null unique,
  platform text not null check (platform in ('android', 'ios', 'web')),
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
create index if not exists idx_device_push_tokens_user on public.device_push_tokens (user_id);
create index if not exists idx_device_push_tokens_household on public.device_push_tokens (household_id);
alter table public.device_push_tokens enable row level security;
create policy "dpt_select_self" on public.device_push_tokens for select to authenticated using (user_id = (select auth.uid()));
create policy "dpt_insert_self" on public.device_push_tokens for insert to authenticated with check (user_id = (select auth.uid()) and (household_id is null or public.is_household_member(household_id)));
create policy "dpt_update_self" on public.device_push_tokens for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()) and (household_id is null or public.is_household_member(household_id)));
create policy "dpt_delete_self" on public.device_push_tokens for delete to authenticated using (user_id = (select auth.uid()));

-- HOUSEHOLD_JOIN_REQUESTS (demandes d'adhésion soumises à validation du propriétaire)
create table if not exists public.household_join_requests (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  user_id uuid not null references public.users (id) on delete cascade,
  requester_name text not null,
  requester_color text not null default '#38BDF8',
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now(),
  unique (household_id, user_id)
);
create index if not exists idx_hjr_household_status on public.household_join_requests (household_id, status);
create index if not exists idx_hjr_user on public.household_join_requests (user_id);
alter table public.household_join_requests enable row level security;

-- =============================================================================
-- 6. REALTIME
-- =============================================================================
do $$
declare t text;
begin
  foreach t in array array[
    'shopping_lists',
    'shopping_list_items',
    'products',
    'household_category_orders',
    'categories'
  ] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- =============================================================================
-- 7. DONNÉES GLOBALES (Rayons par défaut)
-- =============================================================================
insert into public.categories (household_id, name, icon, color_hex, sort_order) values
  (null, 'Fruits & Légumes', 'eco',               '#22C55E', 1),
  (null, 'Boulangerie',      'bakery_dining',     '#F59E0B', 2),
  (null, 'Frais & Crèmerie', 'egg',               '#38BDF8', 3),
  (null, 'Viandes & Poissons','set_meal',         '#FB7185', 4),
  (null, 'Épicerie',         'inventory_2',       '#A78BFA', 5),
  (null, 'Boissons',         'local_bar',         '#2DD4BF', 6),
  (null, 'Surgelés',         'ac_unit',           '#60A5FA', 7),
  (null, 'Hygiène & Beauté', 'spa',               '#F472B6', 8),
  (null, 'Maison & Entretien','cleaning_services','#94A3B8', 9)
on conflict do nothing;
