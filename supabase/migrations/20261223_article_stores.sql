-- SmartPanier — Magasin habituel par article et sur les lignes de liste
alter table public.products
  add column if not exists default_store text;

alter table public.shopping_list_items
  add column if not exists store text;
