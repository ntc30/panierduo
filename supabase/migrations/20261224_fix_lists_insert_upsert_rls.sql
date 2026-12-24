-- Évite le même blocage RLS lors d'un upsert() collaboratif sur une liste partagée
-- créée par un autre membre du foyer.
drop policy if exists "lists_insert" on public.shopping_lists;
create policy "lists_insert"
  on public.shopping_lists
  for insert
  to authenticated
  with check (
    (visibility = 'personal'::public.shopping_list_visibility and owner_id = (select auth.uid()))
    or (visibility = 'household'::public.shopping_list_visibility and public.is_household_member(household_id))
  );
