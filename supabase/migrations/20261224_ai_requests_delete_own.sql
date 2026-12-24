-- Permet au demandeur de supprimer ses propres demandes IA (en attente, traitées ou refusées).
-- Les recettes enregistrées conservent leurs données (FK recipes.source_request_id ON DELETE SET NULL).
drop policy if exists "ai_requests_delete" on public.ai_requests;
create policy "ai_requests_delete"
  on public.ai_requests
  for delete
  to authenticated
  using (
    (requester_user_id = (select auth.uid()))
    or (lower(coalesce((select auth.jwt()) ->> 'email', '')) = 'jadesteban@gmail.com')
  );
