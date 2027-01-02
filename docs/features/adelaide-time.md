# Adelaide time in the database and on pages (2 Jan 2027)

Found in testing: the database and the server run on UTC time, so between
midnight and 10:30 am Adelaide (9:30 am in winter) "today" was still
yesterday. Matching showed "-1 days" waiting, dates such as "Sent" and
"Added" showed the day before, and check expiry, under-18 checks, booking
end dates, renewals and deletion warning dates could be a day out.

What changed:

- The database's clock setting is Australia/Adelaide
  (`20270102600100_adelaide_time_and_billing_plan_reads.sql`). Stored times
  are exact moments and do not change; only "today" and dates worked out from
  a time follow Adelaide, and summer time is handled automatically. Database
  tests must not assume UTC; `push_notifications.test.sql` now checks times a
  few days in the past so they are always in the past.
- Pages show the Adelaide day for database times (`src/lib/adelaide-day.ts`,
  used by `shortDate` and `plainDate`).

Why: CLG is based in South Australia. Legal: dates that decide rights and
duties (check expiry under child safety law, privacy request due dates under
the Privacy Act, record keeping and deletion dates) must be the local date
people see, not a day early.

Later: when CLG works in other time zones, dates for a family or tutor in
another state should follow their own time zone.
