-- SmartPanier : Demandes IA (human-in-the-loop zero API cost) + icônes emoji par article

-- 1) Colonnes icon_emoji sur les produits et les lignes de liste
alter table public.products
  add column if not exists icon_emoji text;

alter table public.shopping_list_items
  add column if not exists icon_emoji text;

-- 2) Table des demandes IA
create table if not exists public.ai_requests (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  list_id uuid references public.shopping_lists(id) on delete set null,
  requester_user_id uuid not null references public.users(id) on delete cascade,
  requester_name text not null default '',
  request_type text not null check (request_type in ('meal_plan', 'bulk_text', 'receipt_scan')),
  input_text text not null default '',
  photo_url text,
  ai_prompt text not null default '',
  status text not null default 'pending' check (status in ('pending', 'completed', 'rejected')),
  result_json jsonb,
  admin_note text,
  applied_count integer not null default 0,
  created_at timestamptz not null default now(),
  completed_at timestamptz
);

create index if not exists idx_ai_requests_household_id
  on public.ai_requests(household_id);
create index if not exists idx_ai_requests_requester_user_id
  on public.ai_requests(requester_user_id);
create index if not exists idx_ai_requests_list_id
  on public.ai_requests(list_id);
create index if not exists idx_ai_requests_status_created
  on public.ai_requests(status, created_at desc);

-- 3) RLS stricte (utilisateur/foyer + admin jadesteban@gmail.com)
alter table public.ai_requests enable row level security;

drop policy if exists ai_requests_select on public.ai_requests;
create policy ai_requests_select on public.ai_requests
  for select to authenticated
  using (
    requester_user_id = (select auth.uid())
    or public.is_household_member(household_id)
    or lower(coalesce((select auth.jwt()) ->> 'email', '')) = 'jadesteban@gmail.com'
  );

drop policy if exists ai_requests_insert on public.ai_requests;
create policy ai_requests_insert on public.ai_requests
  for insert to authenticated
  with check (
    requester_user_id = (select auth.uid())
    and public.is_household_member(household_id)
  );

drop policy if exists ai_requests_update_admin on public.ai_requests;
create policy ai_requests_update_admin on public.ai_requests
  for update to authenticated
  using (
    lower(coalesce((select auth.jwt()) ->> 'email', '')) = 'jadesteban@gmail.com'
  )
  with check (
    lower(coalesce((select auth.jwt()) ->> 'email', '')) = 'jadesteban@gmail.com'
  );

drop policy if exists ai_requests_delete on public.ai_requests;
create policy ai_requests_delete on public.ai_requests
  for delete to authenticated
  using (
    (requester_user_id = (select auth.uid()) and status = 'pending')
    or lower(coalesce((select auth.jwt()) ->> 'email', '')) = 'jadesteban@gmail.com'
  );

-- 4) Publication Realtime
do $$
begin
  alter publication supabase_realtime add table public.ai_requests;
exception
  when duplicate_object then null;
  when undefined_object then null;
end $$;

-- 5) Trigger de notification automatique pour l'admin lors d'une nouvelle demande IA
create or replace function public.notify_admin_on_ai_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_admin_id uuid;
  v_admin_household_id uuid;
  v_type_label text;
begin
  select u.id into v_admin_id
  from auth.users u
  where lower(u.email) = 'jadesteban@gmail.com'
  limit 1;

  if v_admin_id is null then
    return new;
  end if;

  select hm.household_id into v_admin_household_id
  from public.household_members hm
  where hm.user_id = v_admin_id
  order by hm.joined_at desc
  limit 1;

  if v_admin_household_id is null then
    return new;
  end if;

  v_type_label := case new.request_type
    when 'meal_plan' then 'Idée repas / menu'
    when 'bulk_text' then 'Ajout texte / dictée'
    when 'receipt_scan' then 'Scan ticket / photo'
    else 'Demande IA'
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
    v_admin_household_id,
    new.requester_user_id,
    'ai_request_created',
    'Nouvelle demande IA : ' || v_type_label,
    coalesce(nullif(trim(new.requester_name), ''), 'Un membre') ||
      case
        when length(trim(coalesce(new.input_text, ''))) > 0
          then ' — ' || left(trim(new.input_text), 80)
        else ''
      end,
    new.list_id,
    array[]::uuid[]
  );

  return new;
end;
$$;

drop trigger if exists trg_notify_admin_on_ai_request on public.ai_requests;
create trigger trg_notify_admin_on_ai_request
  after insert on public.ai_requests
  for each row
  execute function public.notify_admin_on_ai_request();

-- 6) RPC Admin : appliquer le résultat JSON IA pour l'utilisateur (cross-foyer sécurisé)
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
  v_global_add_to_list boolean;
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
  v_type_label text;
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

  -- Accepte soit { "items": [...] }, soit directement [...]
  if jsonb_typeof(p_result) = 'array' then
    v_items := p_result;
    v_global_add_to_list := (v_req.request_type <> 'receipt_scan');
  elsif jsonb_typeof(p_result) = 'object' and jsonb_typeof(p_result -> 'items') = 'array' then
    v_items := p_result -> 'items';
    v_global_add_to_list := coalesce(
      (p_result ->> 'add_to_list')::boolean,
      (v_req.request_type <> 'receipt_scan')
    );
  else
    raise exception 'Format JSON invalide : tableau "items" manquant.';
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

    -- Upsert dans le catalogue products du foyer
    select p.id into v_product_id
    from public.products p
    where p.household_id = v_req.household_id
      and lower(trim(p.name)) = lower(v_name)
    limit 1;

    if v_product_id is not null then
      update public.products
      set
        default_category_id = coalesce(v_cat_id, default_category_id),
        default_unit = coalesce(nullif(v_unit, ''), default_unit),
        brand = coalesce(v_brand, brand),
        default_price = coalesce(v_price, default_price),
        default_store = coalesce(v_store, default_store),
        icon_emoji = coalesce(v_icon, icon_emoji)
      where id = v_product_id;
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
    end if;

    -- Ajout optionnel dans la liste cible
    v_item_add_to_list := coalesce(
      case
        when v_item ? 'add_to_list' and jsonb_typeof(v_item -> 'add_to_list') = 'boolean'
          then (v_item ->> 'add_to_list')::boolean
        else null
      end,
      v_global_add_to_list
    );

    if v_item_add_to_list and v_req.list_id is not null then
      select i.id into v_existing_item_id
      from public.shopping_list_items i
      where i.list_id = v_req.list_id
        and i.is_checked = false
        and lower(trim(i.name)) = lower(v_name)
        and lower(trim(i.unit)) = lower(v_unit)
      limit 1;

      if v_existing_item_id is not null then
        update public.shopping_list_items
        set
          quantity = case when v_req.request_type = 'receipt_scan' then quantity else quantity + v_qty end,
          product_id = coalesce(product_id, v_product_id),
          brand = coalesce(v_brand, brand),
          unit_price = coalesce(v_price, unit_price),
          store = coalesce(v_store, store),
          icon_emoji = coalesce(v_icon, icon_emoji),
          note = coalesce(v_note, note)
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
          v_req.list_id,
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

  update public.ai_requests
  set
    status = 'completed',
    result_json = p_result,
    admin_note = nullif(trim(coalesce(p_admin_note, '')), ''),
    applied_count = v_applied,
    completed_at = now()
  where id = p_request_id;

  v_type_label := case v_req.request_type
    when 'meal_plan' then 'Idée repas'
    when 'bulk_text' then 'Ajout texte'
    when 'receipt_scan' then 'Scan ticket'
    else 'Demande IA'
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
    'Votre demande IA est prête !',
    v_type_label || ' : ' || v_applied || ' article' ||
      case when v_applied > 1 then 's' else '' end ||
      ' traité' || case when v_applied > 1 then 's' else '' end ||
      coalesce(nullif(trim(' — ' || coalesce(p_admin_note, '')), ' —'), ''),
    v_req.list_id,
    array[]::uuid[]
  );

  return v_applied;
end;
$$;

-- 7) RPC Admin : refuser une demande IA avec note optionnelle
create or replace function public.reject_ai_request(
  p_request_id uuid,
  p_admin_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_caller_email text;
  v_caller_id uuid;
  v_req public.ai_requests%rowtype;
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

  update public.ai_requests
  set
    status = 'rejected',
    admin_note = nullif(trim(coalesce(p_admin_note, '')), ''),
    completed_at = now()
  where id = p_request_id;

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
    'ai_request_rejected',
    'Demande IA refusée',
    coalesce(nullif(trim(coalesce(p_admin_note, '')), ''), 'Merci de reformuler votre demande.'),
    v_req.list_id,
    array[]::uuid[]
  );
end;
$$;

revoke all on function public.apply_ai_request_result(uuid, jsonb, text) from public, anon;
grant execute on function public.apply_ai_request_result(uuid, jsonb, text) to authenticated;

revoke all on function public.reject_ai_request(uuid, text) from public, anon;
grant execute on function public.reject_ai_request(uuid, text) to authenticated;
