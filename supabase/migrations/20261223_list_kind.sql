-- SmartPanier — Ajout du type de liste (courses / événement & cadeaux)
alter table public.shopping_lists
  add column if not exists kind text not null default 'shopping'
    check (kind in ('shopping', 'event'));
