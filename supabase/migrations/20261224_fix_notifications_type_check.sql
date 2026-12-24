-- SmartPanier : autoriser les types de notifications IA et invitations dans household_notifications_type_check

alter table public.household_notifications
  drop constraint if exists household_notifications_type_check;

alter table public.household_notifications
  add constraint household_notifications_type_check
  check (
    type = any (
      array[
        'item_added'::text,
        'approval_needed'::text,
        'item_approved'::text,
        'item_rejected'::text,
        'list_completed'::text,
        'join_request'::text,
        'join_approved'::text,
        'ai_request_created'::text,
        'ai_request_completed'::text,
        'ai_request_rejected'::text
      ]
    )
  );
