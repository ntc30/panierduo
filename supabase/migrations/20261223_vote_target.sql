-- SmartPanier — Membre ciblé pour la demande d'avis 👍/👎 sur un article
alter table public.shopping_list_items
  add column if not exists vote_target_user_id uuid references public.users(id) on delete set null;
