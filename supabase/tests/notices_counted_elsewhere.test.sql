-- Summary: checks that a staff notice about a job with its own menu number
-- (for example a new tutoring enquiry) is not counted again on Sessions
-- (Carla, 30 Dec 2026), while other unread notices still are. Uses the
-- owner admin (...a0) from the access rule tests. Numbers are checked as
-- changes, because other tests leave their own notices behind.

create temporary table counts_before (n bigint not null); -- A place to remember the owner's Sessions notices number before these tests.
insert into counts_before values (0); -- One row, filled in just below once signed in.
grant all on counts_before to authenticated; -- Lets the signed-in test user write the number.

select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner, with two-step sign-in.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
update counts_before set n = (select coalesce(sum(t.n), 0) from public.to_do_counts() t where t.area = 'sessions' and t.section = 'notices'); -- Saves the owner's notices number now.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims(null); -- Signs out, so no one is signed in.

-- A new tutoring enquiry tells the owner and Operations admins, as the app does.
select private.notify_admins('New tutoring enquiry', 'Test: a new enquiry arrived.'); -- Sends the same notice the enquiry form sends.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' -- Checks the owner's new notice
  and title = 'New tutoring enquiry' and counted_elsewhere), 1, 'a new tutoring enquiry notice is marked as counted elsewhere'); -- is marked.

-- A probation review notice ends with a name, and is marked too.
insert into public.session_notices (account_id, kind, title, body, deliver_at) -- Adds a probation review notice for the owner:
values ('00000000-0000-0000-0000-0000000000a0', 'staff_alert', 'Probation review due: Test Person', 'Test notice', now() - interval '1 minute'); -- (delivered a minute ago).
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' -- Checks it
  and title = 'Probation review due: Test Person' and counted_elsewhere), 1, 'a probation review notice is marked as counted elsewhere'); -- is marked.

-- A family's notice with the same title is not a staff alert, so it is not marked.
insert into public.session_notices (account_id, kind, title, body, deliver_at) -- Adds a session notice (not a staff alert) with that title:
values ('00000000-0000-0000-0000-0000000000a0', 'session_cancelled', 'New tutoring enquiry', 'Test notice', now() - interval '1 minute'); -- (delivered a minute ago).
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' -- Checks it
  and kind = 'session_cancelled' and title = 'New tutoring enquiry' and counted_elsewhere), 0, 'only staff alerts are marked'); -- is not marked.

-- A staff notice about something with no other number is not marked.
select private.notify_admins('Session cancelled', 'Test: a session was cancelled.'); -- Sends a notice that has no other menu number.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' -- Checks it
  and title = 'Session cancelled' and counted_elsewhere), 0, 'other staff notices are not marked'); -- is not marked.

-- The owner's Sessions notices number goes up by 2 only (the cancelled
-- session and the session notice), not by 4.
select tests.claims('00000000-0000-0000-0000-0000000000a0', 'aal2'); -- Signs in as the owner, with two-step sign-in.
set role authenticated; -- Acts as a signed-in user, so the access rules apply.
select tests.eq((select coalesce(sum(t.n), 0) from public.to_do_counts() t where t.area = 'sessions' and t.section = 'notices') -- Checks the notices number now
  - (select n from counts_before), 2, 'notices counted elsewhere do not add to the Sessions number'); -- is only 2 more than before.
select tests.eq((select count(*) from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' -- Checks the owner can still see
  and title in ('New tutoring enquiry', 'Probation review due: Test Person') and kind = 'staff_alert'), 2, 'marked notices still show in Notices'); -- both marked notices in their list.
reset role; -- Goes back to the all-powerful test user (access rules off).
select tests.claims(null); -- Signs out, so no one is signed in.

-- Clean up, so later tests start from the same place.
delete from public.session_notices where account_id = '00000000-0000-0000-0000-0000000000a0' and body like 'Test%'; -- Removes the owner's test notices from this file.
delete from public.session_notices where title in ('New tutoring enquiry', 'Session cancelled') and body like 'Test: %'; -- Removes the same test notices sent to other admins.
drop table counts_before; -- Removes the remembered number.
