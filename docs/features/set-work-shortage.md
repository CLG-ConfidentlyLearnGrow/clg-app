# Set work for tutors, and a warning under 2 hours

Carla, 27 Dec 2026. Migration: `supabase/migrations/20261227300300_set_work_shortage.sql`.

## What Carla asked for

When a student does not come, or a family cancels with under 2 hours' notice, the tutor is paid for the session and works through training modules, prep and other tutoring admin set for them. Carla: "Need the app to notify if there is a tutor who has less than 2 hours of work available outside of tutoring (training modules and other set tutoring admin work), to make sure this can be set accordingly so not paying anyone to just sit around and not work."

## What it does

- **Set work** (new module, table `tutor_set_work`): a full admin sets tutoring admin work for one tutor (what it is, the minutes it takes, details, an optional due date). The tutor sees it on their **Training** page and marks it done with a short note. An admin can cancel it.
- **Ready minutes** (`private.set_work_ready_minutes`): published training modules still to do for the tutor (compulsory ones, and any assigned to them) plus open set work. Optional modules nobody assigned do not count, as they are not set work.
- **Warning** (`public.set_work_shortage`): every active tutor with under 120 minutes ready. Shown on the admin **Overview** (Owner and Operations) and under **Training setup > Set work** (with a count on the tab).

## Research

- EEF guidance on effective professional development: time spent on structured, purposeful activities (building knowledge, practising techniques) beats unstructured time. Pointing paid non-teaching time at set training and resource work follows that.
- AERO notes that teacher planning and resource preparation is where much of the quality of explicit teaching is decided; set prep work keeps that time useful.

## Legal notes

- Fair Work: a casual employee must be paid for time they are directed to work. Set work done in a paid no-show or late-cancel session is covered by that session's pay. Set work done at another time is claimed on **My pay** as admin work.
- Privacy (APP 11): the table holds only work descriptions and the tutor's note. Access rules: the tutor sees their own (with two-step sign-in), Owner and Operations see all, families see nothing. Nobody writes the table directly; only the checked functions do.
- Module boundaries: set work only reads the training tables, never writes them.

## Not done here

- No notice is sent when work is set; tutors see it on their Training page. Could be added later.

## Paid once

Compulsory and assigned training modules are paid by themselves when finished. If one is finished during a paid no-show or late-cancelled session, the time from the session's start to finishing (up to the module's set time) is taken off its training hours, as the session already pays it (`20261227300310_training_pay_not_twice.sql`). The hours entry's note says how many minutes were already paid.
