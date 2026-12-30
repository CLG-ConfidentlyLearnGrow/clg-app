-- Welcome email wording approved by Carla (30 Dec 2026). Module:
-- tutoring_enquiries.
--
-- Carla's changes to the draft: the email opens "Hello [first name],"
-- (other app emails keep "Hi"); each "While you wait" point starts with a
-- capital letter; and the days and times point adds "(please note you are
-- not guaranteed these days and times)".
--
-- The pick-up now also gives back the greeting. Its list of columns
-- changed, so it has a new name (welcome_emails_collect) and the older
-- welcome_emails_claim is removed; that way re-running the older file never
-- clashes with this one. The email sender uses the greeting when one is
-- given. Safe to run more than once. Run after
-- 20261230970100_enquiries_follow_profiles_and_learner_notes.sql.

drop function if exists public.welcome_emails_claim(integer); -- removes the older pick-up (the email sender now uses the one below)

-- The email sender collects due welcome emails and marks them sent. The
-- "we will contact you" line is left out when CLG has already contacted
-- them through their enquiry.
create or replace function public.welcome_emails_collect(p_limit integer default 50) -- up to this many emails
returns table (id uuid, email text, first_name text, greeting text, subject text, body text, link text, button text, footer text) -- one email per new profile
language plpgsql security definer -- reads and marks the emails; runs with the owner's rights
set search_path = '' -- only fully named tables, for safety
as $$
begin
  return query -- gives back:
  with due as ( -- the emails to send:
    select w.account_id from public.welcome_emails w -- each one
    where w.emailed_at is null and w.due_at <= now() and w.due_at > now() - interval '3 days' -- waiting, due, and not too old
    order by w.due_at -- oldest first
    limit least(greatest(p_limit, 1), 100) -- at most the number asked for (1 to 100)
    for update skip locked -- so two senders never take the same one
  ), marked as ( -- marks them sent:
    update public.welcome_emails w set email_id = gen_random_uuid(), emailed_at = now() -- a new email id and the time
    from due where w.account_id = due.account_id -- (only the ones taken)
    returning w.email_id, w.account_id -- what the email needs
  ) -- end of the steps
  select m.email_id, -- the email's id,
    ap.email, -- who it goes to,
    private.first_name(a.full_name), -- their first name,
    'Hello ' || private.first_name(a.full_name) || ',', -- the greeting Carla chose,
    'Welcome to CLG Tutoring'::text, -- the subject,
    'Thank you for creating your profile. We are glad you are here.' -- the message: thanks,
      || case when exists (select 1 from public.tutoring_enquiries e where e.account_id = m.account_id and e.contacted_at is not null) then '' -- (already contacted through their enquiry: no promise of contact)
              else E'\n\nA member of the CLG team will contact you, usually within two business days, to talk about what would help most.' end -- when CLG will be in touch,
      || E'\n\nWhile you wait, you can:\n- Add each learner, with their year level, school and subjects\n- Add their educational goal, such as more confidence in maths\n- Tell us which days and times usually suit you (please note you are not guaranteed these days and times)' -- what they can do now,
      || E'\n\nIf you have already done this, there is nothing else you need to do for now.' -- that nothing else is needed,
      || E'\n\nIf you have a question, you can message us through the help chat in the app.' -- where to ask,
      || E'\n\nWarm regards,\nThe CLG Tutoring team', -- and the sign-off,
    '/dashboard'::text, -- the page the button opens,
    'Open my profile'::text, -- the button's words,
    'CLG Tutoring. ABN 61 247 841 912. You received this email because you created a profile at app.clgtutoring.com.'::text -- and the small print, starting with CLG's name as Carla wrote it
  from marked m -- each email taken
  join public.account_private ap on ap.account_id = m.account_id -- their email
  join public.accounts a on a.id = m.account_id; -- their name
end;
$$;
revoke all on function public.welcome_emails_collect(integer) from public, anon, authenticated; -- the server only
grant execute on function public.welcome_emails_collect(integer) to service_role; -- the email sender
