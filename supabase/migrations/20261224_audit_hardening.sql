-- SmartPanier : Durcissement sécurité & performance suite à l'audit complet

-- 1) Supprime l'ancienne RPC join_household_by_code (contournait la validation du propriétaire)
drop function if exists public.join_household_by_code(text);

-- 2) Retire les droits REST sur la fonction trigger notify_admin_on_ai_request
revoke all on function public.notify_admin_on_ai_request() from public, anon, authenticated;

-- 3) Index couvrant manquant sur la clé étrangère vote_target_user_id
create index if not exists idx_shopping_items_vote_target
  on public.shopping_list_items(vote_target_user_id);

-- 4) Nettoyage mineur de casse sur "coca zero"
update public.shopping_list_items
set name = 'Coca zero'
where name = 'coca zero';

update public.products
set name = 'Coca zero'
where name = 'coca zero';
