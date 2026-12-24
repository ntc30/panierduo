-- SmartPanier — Scission d'Épicerie en 4 rayons + Fêtes & Cadeaux + alignement des laits en Frais & Crèmerie
-- Appliquée sur Supabase le 24/12/2026 via migrations split_epicerie_and_align_milk & reclassify_epicerie_and_milk
do $$
declare
  v_epicerie_id uuid := '0631dfa0-7864-4df8-9169-765aac656e15';
  v_frais_id uuid := '79bc0947-12c6-4d9d-a706-ba94fdd8765d';
  v_huiles_id uuid;
  v_petitdej_id uuid;
  v_apero_id uuid;
  v_fetes_id uuid;
begin
  update public.categories set name = 'Épicerie salée', icon = 'rice_bowl' where id = v_epicerie_id;

  select id into v_huiles_id from public.categories where household_id is null and name = 'Huiles & Condiments' limit 1;
  if v_huiles_id is null then
    insert into public.categories (household_id, name, icon, color_hex, sort_order, kind)
    values (null, 'Huiles & Condiments', 'soup_kitchen', '#D97706', 6, 'aisle')
    returning id into v_huiles_id;
  end if;

  select id into v_petitdej_id from public.categories where household_id is null and name = 'Petit-déj & Sucré' limit 1;
  if v_petitdej_id is null then
    insert into public.categories (household_id, name, icon, color_hex, sort_order, kind)
    values (null, 'Petit-déj & Sucré', 'breakfast_dining', '#B45309', 7, 'aisle')
    returning id into v_petitdej_id;
  end if;

  select id into v_apero_id from public.categories where household_id is null and name = 'Apéro & Snacks' limit 1;
  if v_apero_id is null then
    insert into public.categories (household_id, name, icon, color_hex, sort_order, kind)
    values (null, 'Apéro & Snacks', 'fastfood', '#F97316', 8, 'aisle')
    returning id into v_apero_id;
  end if;

  select id into v_fetes_id from public.categories where household_id is null and name = 'Fêtes & Cadeaux' limit 1;
  if v_fetes_id is null then
    insert into public.categories (household_id, name, icon, color_hex, sort_order, kind)
    values (null, 'Fêtes & Cadeaux', 'card_giftcard', '#8B5CF6', 13, 'aisle')
    returning id into v_fetes_id;
  end if;

  update public.products set default_category_id = v_fetes_id
  where lower(name) in (
    'ballons déco', 'bon cadeau', 'bougies d’anniversaire', 'bougies d''anniversaire',
    'bouquet de fleurs', 'carte d’anniversaire', 'carte d''anniversaire',
    'chocolats de noël', 'coffret parfum', 'décorations de noël',
    'jeu de société', 'livre', 'papier cadeau'
  );

  update public.products set default_category_id = v_petitdej_id
  where lower(name) in ('café', 'céréales', 'chocolat noir', 'confiture', 'sucre', 'thé');

  update public.products set default_category_id = v_huiles_id
  where lower(name) in ('farine', 'huile d’olive', 'huile d''olive', 'poivre', 'sel', 'vinaigre balsamique');

  update public.products set default_category_id = v_apero_id
  where lower(name) in ('olives', 'houmous', 'chips', 'biscuits apéro');

  update public.products set default_category_id = v_epicerie_id
  where lower(name) in ('pois chiches', 'thon en boîte');

  update public.products set default_category_id = v_frais_id
  where lower(name) in ('lait d’avoine', 'lait d''avoine', 'lait d’amande', 'lait d''amande', 'lait de soja', 'lait demi-écrémé');
end $$;
