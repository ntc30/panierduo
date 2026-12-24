-- SmartPanier : Table des recettes + génération auto de liste dédiée + déduplication stricte des articles

-- 1) Table des recettes du foyer
create table if not exists public.recipes (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  created_by_user_id uuid not null references public.users(id) on delete cascade,
  source_request_id uuid references public.ai_requests(id) on delete set null,
  linked_list_id uuid references public.shopping_lists(id) on delete set null,
  title text not null,
  description text,
  emoji text,
  photo_url text,
  servings integer,
  prep_minutes integer,
  cook_minutes integer,
  difficulty text,
  tags text[] not null default '{}',
  ingredients jsonb not null default '[]'::jsonb,
  steps jsonb not null default '[]'::jsonb,
  tips text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_recipes_household_id
  on public.recipes(household_id);
create index if not exists idx_recipes_created_by_user_id
  on public.recipes(created_by_user_id);
create index if not exists idx_recipes_linked_list_id
  on public.recipes(linked_list_id);
create index if not exists idx_recipes_source_request_id
  on public.recipes(source_request_id);

-- 2) RLS stricte par foyer
alter table public.recipes enable row level security;

drop policy if exists recipes_select on public.recipes;
create policy recipes_select on public.recipes
  for select to authenticated
  using (
    public.is_household_member(household_id)
    or created_by_user_id = (select auth.uid())
  );

drop policy if exists recipes_insert on public.recipes;
create policy recipes_insert on public.recipes
  for insert to authenticated
  with check (
    public.is_household_member(household_id)
    and created_by_user_id = (select auth.uid())
  );

drop policy if exists recipes_update on public.recipes;
create policy recipes_update on public.recipes
  for update to authenticated
  using (public.is_household_member(household_id))
  with check (public.is_household_member(household_id));

drop policy if exists recipes_delete on public.recipes;
create policy recipes_delete on public.recipes
  for delete to authenticated
  using (public.is_household_member(household_id));

-- 3) Realtime
do $$
begin
  alter publication supabase_realtime add table public.recipes;
exception
  when duplicate_object then null;
  when undefined_object then null;
end $$;

-- 4) Mise à jour de apply_ai_request_result :
--    - Si l'article existe déjà dans products : NE PAS le recréer (réutiliser son id)
--      et ne remplir icon_emoji que s'il était vide (ou enrichir prix/marque/magasin pour un ticket de caisse).
--    - Si la réponse contient create_new_list=true ou une recette sans list_id :
--      crée une nouvelle shopping_lists dédiée !
--    - Si la réponse contient un objet "recipe" : crée la fiche recette dans public.recipes.
create or replace function public.apply_ai_request_result(
  p_request_id uuid,
  p_result jsonb,
  p_admin_note text default null
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_caller_email text;
  v_caller_id uuid;
  v_req public.ai_requests%rowtype;
  v_items jsonb;
  v_recipe jsonb;
  v_global_add_to_list boolean;
  v_create_new_list boolean := false;
  v_target_list_id uuid;
  v_new_list_name text;
  v_recipe_title text;
  v_recipe_id uuid;
  v_item jsonb;
  v_name text;
  v_qty numeric;
  v_unit text;
  v_cat_name text;
  v_cat_id uuid;
  v_fallback_cat_id uuid;
  v_store text;
  v_brand text;
  v_price_text text;
  v_price numeric;
  v_icon text;
  v_note text;
  v_item_add_to_list boolean;
  v_product_id uuid;
  v_existing_item_id uuid;
  v_applied integer := 0;
  v_created_products integer := 0;
  v_type_label text;
  v_servings integer;
  v_prep integer;
  v_cook integer;
  v_tags text[];
  v_steps jsonb;
  v_ingredients jsonb := '[]'::jsonb;
  v_summary text;
begin
  v_caller_email := lower(coalesce((select auth.jwt()) ->> 'email', ''));
  v_caller_id := (select auth.uid());

  if v_caller_email <> 'jadesteban@gmail.com' then
    raise exception 'Action réservée à l’administrateur.';
  end if;

  select * into v_req
  from public.ai_requests
  where id = p_request_id;

  if not found then
    raise exception 'Demande IA introuvable.';
  end if;

  if jsonb_typeof(p_result) = 'array' then
    v_items := p_result;
    v_recipe := null;
    v_global_add_to_list := (v_req.request_type <> 'receipt_scan');
  elsif jsonb_typeof(p_result) = 'object' and jsonb_typeof(p_result -> 'items') = 'array' then
    v_items := p_result -> 'items';
    v_recipe := case when jsonb_typeof(p_result -> 'recipe') = 'object' then p_result -> 'recipe' else null end;
    v_global_add_to_list := coalesce(
      case
        when p_result ? 'add_to_list' and jsonb_typeof(p_result -> 'add_to_list') = 'boolean'
          then (p_result ->> 'add_to_list')::boolean
        else null
      end,
      (v_req.request_type <> 'receipt_scan')
    );
    v_create_new_list := coalesce(
      case
        when p_result ? 'create_new_list' and jsonb_typeof(p_result -> 'create_new_list') = 'boolean'
          then (p_result ->> 'create_new_list')::boolean
        else null
      end,
      (v_req.request_type = 'meal_plan' and v_req.list_id is null)
    );
  else
    raise exception 'Format JSON invalide : tableau "items" manquant.';
  end if;

  -- Détermine ou crée la liste de courses cible
  v_target_list_id := v_req.list_id;
  v_recipe_title := nullif(trim(coalesce(v_recipe ->> 'title', '')), '');
  v_new_list_name := nullif(trim(coalesce(
    p_result ->> 'list_name',
    v_recipe_title,
    case when v_req.request_type = 'meal_plan' then left(trim(v_req.input_text), 50) else null end
  )), '');

  if v_global_add_to_list and (v_create_new_list or v_target_list_id is null) then
    if v_new_list_name is null or v_new_list_name = '' then
      v_new_list_name := case v_req.request_type
        when 'meal_plan' then 'Recette IA'
        else 'Courses IA'
      end;
    end if;

    insert into public.shopping_lists (
      household_id,
      owner_id,
      visibility,
      name,
      kind,
      status
    ) values (
      v_req.household_id,
      v_req.requester_user_id,
      'household',
      v_new_list_name,
      'shopping',
      'active'
    )
    returning id into v_target_list_id;
  end if;

  -- Rayon de repli (Épicerie salée ou premier rayon disponible)
  select c.id into v_fallback_cat_id
  from public.categories c
  where (c.household_id is null or c.household_id = v_req.household_id)
    and coalesce(c.kind, 'aisle') = 'aisle'
  order by
    case when lower(c.name) like '%épicerie%' then 0 else 1 end,
    c.sort_order asc
  limit 1;

  for v_item in select * from jsonb_array_elements(v_items)
  loop
    v_name := trim(coalesce(v_item ->> 'name', ''));
    if v_name = '' then
      continue;
    end if;

    v_qty := 1;
    begin
      if v_item ? 'quantity' and v_item ->> 'quantity' is not null and trim(v_item ->> 'quantity') <> '' then
        v_qty := greatest(0.1, replace(v_item ->> 'quantity', ',', '.')::numeric);
      end if;
    exception when others then
      v_qty := 1;
    end;

    v_unit := coalesce(nullif(trim(v_item ->> 'unit'), ''), 'pièce');
    v_cat_name := trim(coalesce(v_item ->> 'category', ''));
    v_store := nullif(trim(coalesce(v_item ->> 'store', '')), '');
    v_brand := nullif(trim(coalesce(v_item ->> 'brand', '')), '');
    v_icon := nullif(trim(coalesce(v_item ->> 'icon', v_item ->> 'icon_emoji', '')), '');
    v_note := nullif(trim(coalesce(v_item ->> 'note', '')), '');

    v_price := null;
    v_price_text := trim(coalesce(v_item ->> 'price', v_item ->> 'unit_price', ''));
    if v_price_text <> '' then
      begin
        v_price := replace(replace(v_price_text, '€', ''), ',', '.')::numeric;
        if v_price <= 0 then
          v_price := null;
        end if;
      exception when others then
        v_price := null;
      end;
    end if;

    -- Résolution du rayon
    v_cat_id := null;
    if v_cat_name <> '' then
      select c.id into v_cat_id
      from public.categories c
      where (c.household_id is null or c.household_id = v_req.household_id)
        and lower(trim(c.name)) = lower(v_cat_name)
      limit 1;

      if v_cat_id is null then
        select c.id into v_cat_id
        from public.categories c
        where (c.household_id is null or c.household_id = v_req.household_id)
          and (
            lower(c.name) like '%' || lower(v_cat_name) || '%'
            or lower(v_cat_name) like '%' || lower(c.name) || '%'
          )
        order by length(c.name) desc
        limit 1;
      end if;
    end if;
    v_cat_id := coalesce(v_cat_id, v_fallback_cat_id);

    -- Déduplication stricte dans le catalogue products :
    -- SI présent -> ne pas le recréer ! (On enrichit seulement icon_emoji s'il est null,
    -- et pour receipt_scan on met à jour prix/marque/magasin si renseignés.)
    select p.id into v_product_id
    from public.products p
    where p.household_id = v_req.household_id
      and lower(trim(p.name)) = lower(v_name)
    limit 1;

    if v_product_id is not null then
      if v_req.request_type = 'receipt_scan' then
        update public.products
        set
          brand = coalesce(v_brand, brand),
          default_price = coalesce(v_price, default_price),
          default_store = coalesce(v_store, default_store),
          icon_emoji = coalesce(icon_emoji, v_icon)
        where id = v_product_id;
      elsif v_icon is not null then
        update public.products
        set icon_emoji = coalesce(icon_emoji, v_icon)
        where id = v_product_id and icon_emoji is null;
      end if;
    else
      insert into public.products (
        household_id,
        name,
        default_category_id,
        default_unit,
        default_quantity,
        brand,
        default_price,
        default_store,
        icon_emoji,
        is_favorite,
        purchase_count
      ) values (
        v_req.household_id,
        v_name,
        v_cat_id,
        v_unit,
        v_qty,
        v_brand,
        v_price,
        v_store,
        v_icon,
        false,
        0
      )
      returning id into v_product_id;
      v_created_products := v_created_products + 1;
    end if;

    -- Accumule l'ingrédient propre pour la fiche recette
    v_ingredients := v_ingredients || jsonb_build_array(
      jsonb_build_object(
        'name', v_name,
        'quantity', v_qty,
        'unit', v_unit,
        'category', nullif(v_cat_name, ''),
        'store', v_store,
        'icon', v_icon,
        'note', v_note
      )
    );

    -- Ajout dans la liste de courses
    v_item_add_to_list := coalesce(
      case
        when v_item ? 'add_to_list' and jsonb_typeof(v_item -> 'add_to_list') = 'boolean'
          then (v_item ->> 'add_to_list')::boolean
        else null
      end,
      v_global_add_to_list
    );

    if v_item_add_to_list and v_target_list_id is not null then
      select i.id into v_existing_item_id
      from public.shopping_list_items i
      where i.list_id = v_target_list_id
        and i.is_checked = false
        and lower(trim(i.name)) = lower(v_name)
        and lower(trim(i.unit)) = lower(v_unit)
      limit 1;

      if v_existing_item_id is not null then
        update public.shopping_list_items
        set
          quantity = case when v_req.request_type = 'receipt_scan' then quantity else quantity + v_qty end,
          product_id = coalesce(product_id, v_product_id),
          brand = coalesce(brand, v_brand),
          unit_price = coalesce(unit_price, v_price),
          store = coalesce(store, v_store),
          icon_emoji = coalesce(icon_emoji, v_icon),
          note = coalesce(note, v_note)
        where id = v_existing_item_id;
      else
        insert into public.shopping_list_items (
          list_id,
          product_id,
          name,
          category_id,
          quantity,
          unit,
          brand,
          unit_price,
          store,
          icon_emoji,
          note,
          added_by_user_id,
          is_checked,
          approval_status
        ) values (
          v_target_list_id,
          v_product_id,
          v_name,
          v_cat_id,
          v_qty,
          v_unit,
          v_brand,
          v_price,
          v_store,
          v_icon,
          v_note,
          v_req.requester_user_id,
          false,
          'approved'
        );
      end if;
    end if;

    v_applied := v_applied + 1;
  end loop;

  -- Enregistre la fiche recette dans public.recipes si présente
  v_recipe_id := null;
  if v_recipe is not null and v_recipe_title is not null then
    v_servings := null;
    begin
      if v_recipe ? 'servings' and v_recipe ->> 'servings' is not null then
        v_servings := greatest(1, (v_recipe ->> 'servings')::integer);
      end if;
    exception when others then v_servings := null;
    end;

    v_prep := null;
    begin
      if v_recipe ? 'prep_minutes' and v_recipe ->> 'prep_minutes' is not null then
        v_prep := greatest(0, (v_recipe ->> 'prep_minutes')::integer);
      end if;
    exception when others then v_prep := null;
    end;

    v_cook := null;
    begin
      if v_recipe ? 'cook_minutes' and v_recipe ->> 'cook_minutes' is not null then
        v_cook := greatest(0, (v_recipe ->> 'cook_minutes')::integer);
      end if;
    exception when others then v_cook := null;
    end;

    v_tags := '{}'::text[];
    if jsonb_typeof(v_recipe -> 'tags') = 'array' then
      select coalesce(array_agg(trim(t.value)), '{}'::text[])
      into v_tags
      from jsonb_array_elements_text(v_recipe -> 'tags') as t(value)
      where trim(t.value) <> '';
    end if;

    v_steps := case
      when jsonb_typeof(v_recipe -> 'steps') = 'array' then v_recipe -> 'steps'
      else '[]'::jsonb
    end;

    insert into public.recipes (
      household_id,
      created_by_user_id,
      source_request_id,
      linked_list_id,
      title,
      description,
      emoji,
      photo_url,
      servings,
      prep_minutes,
      cook_minutes,
      difficulty,
      tags,
      ingredients,
      steps,
      tips
    ) values (
      v_req.household_id,
      v_req.requester_user_id,
      v_req.id,
      v_target_list_id,
      v_recipe_title,
      nullif(trim(coalesce(v_recipe ->> 'description', '')), ''),
      nullif(trim(coalesce(v_recipe ->> 'emoji', '')), ''),
      v_req.photo_url,
      v_servings,
      v_prep,
      v_cook,
      nullif(trim(coalesce(v_recipe ->> 'difficulty', '')), ''),
      v_tags,
      v_ingredients,
      v_steps,
      nullif(trim(coalesce(v_recipe ->> 'tips', '')), '')
    )
    returning id into v_recipe_id;
  end if;

  update public.ai_requests
  set
    list_id = coalesce(v_target_list_id, list_id),
    status = 'completed',
    result_json = p_result,
    admin_note = nullif(trim(coalesce(p_admin_note, '')), ''),
    applied_count = v_applied,
    completed_at = now()
  where id = p_request_id;

  v_type_label := case v_req.request_type
    when 'meal_plan' then 'Recette'
    when 'bulk_text' then 'Ajout texte'
    when 'receipt_scan' then 'Scan ticket'
    else 'Demande IA'
  end;

  v_summary := case
    when v_recipe_id is not null and v_new_list_name is not null then
      'Recette « ' || v_recipe_title || ' » ajoutée + liste « ' || v_new_list_name || ' » (' || v_applied || ' ingrédient' || case when v_applied > 1 then 's' else '' end || ')'
    else
      v_type_label || ' : ' || v_applied || ' article' ||
        case when v_applied > 1 then 's' else '' end ||
        ' (' || v_created_products || ' nouveau' || case when v_created_products > 1 then 'x' else '' end || ' dans le catalogue)'
  end;

  insert into public.household_notifications (
    household_id,
    actor_user_id,
    type,
    title,
    body,
    list_id,
    read_by
  ) values (
    v_req.household_id,
    v_caller_id,
    'ai_request_completed',
    case when v_recipe_id is not null then 'Votre recette est prête !' else 'Votre demande IA est prête !' end,
    v_summary || coalesce(nullif(trim(' — ' || coalesce(p_admin_note, '')), ' —'), ''),
    v_target_list_id,
    array[]::uuid[]
  );

  return v_applied;
end;
$$;

revoke all on function public.apply_ai_request_result(uuid, jsonb, text) from public, anon;
grant execute on function public.apply_ai_request_result(uuid, jsonb, text) to authenticated;
