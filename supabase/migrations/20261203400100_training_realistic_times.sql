-- Training (module: training): realistic set times for every module
-- (Carla, 3 Dec 2026: "need to readjust the timing for each module").
--
-- Every module was given 15 minutes when the course was split into short
-- modules (20261118200700). The lessons are shorter than that, and the five
-- modules with a practice task take longer. The set time is what CLG pays
-- for a compulsory or assigned module, however long someone takes, so it
-- should match the real work: never far under it (that would leave unpaid
-- work, Fair Work Act 2009 and the Miscellaneous Award), and not far over.
--
-- How the time is worked out (the same rule for every module):
--   * Reading: 140 words a minute. Adults read everyday non-fiction at
--     about 238 words a minute (Brysbaert 2019), but reading to learn and
--     remember is much slower, about 138 to 200 words a minute (Carver
--     1992). 140 allows for careful reading and for staff who speak
--     English as an additional language.
--   * Quiz: 1 minute for each question (read it, choose, read the reply).
--   * Practice task: 15 minutes to write it, plus reading the task.
--   * A video, PDF or link on a lesson: 5 minutes each, as a starting
--     guess (check the real length and change the set time by hand).
--   * 2 minutes to open the module and move between its pages.
--   * The total is rounded UP to the next 5 minutes (never down), and is
--     at least 5 minutes.
--
-- What changes:
--   1. A new step, public.training_suggested_minutes, works out the time
--      from a module's lessons, questions and task. Training setup shows
--      it beside "Set time", so the time can be kept right when lessons
--      change.
--   2. Every module still on the old 15 minutes gets its worked-out time.
--      A module whose time an admin already changed by hand is left alone.
--      People who already finished a module keep the time recorded then.
--
-- Only training's own tables are read or written.
-- Safe to run more than once.

-- ---------------------------------------------------------------------------
-- 1. Works out a module's realistic time from its content.
-- ---------------------------------------------------------------------------
create or replace function public.training_suggested_minutes(p_module uuid) -- takes the module
returns int -- gives back the minutes
language sql stable -- only reads, and gives the same answer within one request
security invoker -- runs as the person asking, so the access rules decide what it can read
set search_path = '' -- uses full names only, so nothing can be swapped in
as $$ -- the steps:
  select greatest(5, (ceil(( -- at least 5 minutes, rounded up to the next 5, of:
      coalesce((select sum(coalesce(array_length(regexp_split_to_array(nullif(trim(l.title || ' ' || l.body), ''), '\s+'), 1), 0)) -- the words in every lesson (heading and text),
                from public.training_lessons l where l.module_id = p_module), 0) / 140.0 -- read at 140 words a minute,
    + coalesce((select count(*) from public.training_questions q where q.module_id = p_module), 0) * 1.0 -- plus 1 minute for each quiz question,
    + coalesce((select count(*) from public.training_lessons l where l.module_id = p_module and l.file_path is not null), 0) * 5.0 -- plus 5 minutes for each video or PDF,
    + coalesce((select count(*) from public.training_lessons l where l.module_id = p_module and l.link_url is not null), 0) * 5.0 -- plus 5 minutes for each link,
    + case when nullif(trim(m.practice_task), '') is null then 0 -- no practice task: nothing more,
           else 15 + array_length(regexp_split_to_array(trim(m.practice_task), '\s+'), 1) / 140.0 end -- a practice task: 15 minutes to write, plus reading it,
    + 2 -- plus 2 minutes to open the module and move between pages
  ) / 5.0) * 5)::int) -- (rounded up to the next 5 minutes)
  from public.training_modules m -- from the module
  where m.id = p_module; -- this one only (nothing back if it cannot be seen)
$$; -- end of the function
revoke all on function public.training_suggested_minutes(uuid) from public, anon; -- nobody signed out can use it
grant execute on function public.training_suggested_minutes(uuid) to authenticated; -- signed-in people can (they only get an answer for modules they can already see)

-- ---------------------------------------------------------------------------
-- 2. Every module still on the old 15 minutes gets its realistic time.
-- ---------------------------------------------------------------------------
update public.training_modules m -- changes modules:
set minutes = public.training_suggested_minutes(m.id) -- to the worked-out time
where m.minutes = 15 -- only ones still on the old time (hand-set times are kept)
  and public.training_suggested_minutes(m.id) <> 15; -- and only where the time actually changes
