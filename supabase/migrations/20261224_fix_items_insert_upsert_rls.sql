-- Autorise l'upsert collaborative (approveItem, voteOnItem, toggleChecked, editItem)
-- sur un article créé par un autre membre du même foyer : Postgres vérifie la policy
-- INSERT WITH CHECK avant de basculer vers ON CONFLICT DO UPDATE.
drop policy if exists "items_insert" on public.shopping_list_items;
create policy "items_insert"
  on public.shopping_list_items
  for insert
  to authenticated
  with check (public.can_access_list(list_id));
