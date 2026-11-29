-- Phase 2 voice loop.
-- Journey steps can be postponed or marked not applicable by the patient (always confirmed first).
alter table public.journey_steps drop constraint journey_steps_status_check;
alter table public.journey_steps add constraint journey_steps_status_check check (status in (
  'planned', 'upcoming', 'completed', 'cancelled', 'needs_confirmation', 'postponed', 'not_applicable'));

-- Voice corrections to the profile ("meri umar 62 nahi, 65 hai") go through pending_actions too.
alter table public.pending_actions drop constraint pending_actions_action_type_check;
alter table public.pending_actions add constraint pending_actions_action_type_check check (action_type in (
  'create_journey_step', 'create_reminder', 'update_step_status', 'update_profile'));

-- Which conversation proposed the action, so a spoken "haan" confirms the right one.
alter table public.pending_actions add column conversation_id text;
create index on public.pending_actions (user_id, conversation_id, created_at desc) where status = 'proposed';
