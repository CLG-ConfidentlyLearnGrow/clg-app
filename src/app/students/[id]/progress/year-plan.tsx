// Summary: the "Yearly study plan" card on a student's progress page
// (Carla, 11 Dec 2026: a living plan written in the app). It shows the plan
// for this year (and next year, once there is one) term by term, with the
// roadmap goals and assessments linked to each term, and earlier dated
// versions. The student's tutor or an admin can change it. Weekly plans are
// the plans for the next session, shown with each session summary.
//
import { saveYearPlan } from "@/app/actions/year-plans"; // The server action that saves the plan.
import { ActionForm } from "@/components/action-form"; // A form that sends to a server action and shows its reply.
import { Card, Empty, Field, TextArea } from "@/components/ui"; // Shared page parts: a card, a "nothing yet" note, a text box and a big text box.
import { localDate, localToday, shortDate } from "@/lib/scheduling"; // Dates from a time, today's date, and dates in short form.
import { createClient } from "@/lib/supabase/server"; // Connects to the database as the signed-in person.

const TERMS = [1, 2, 3, 4] as const; // The four terms of the school year.

// A plan as the database gives it, with its terms and links.
type Plan = { // (the shape)
  id: string; // its id,
  plan_year: number; // the year,
  overview: string; // the overview,
  version: number; // the newest version number,
  updated_at: string; // when it was last saved,
  year_plan_terms: { term: number; focus: string }[]; // each term's focus,
  year_plan_term_targets: { term: number; target_id: string }[]; // and the linked goals and assessments.
}; // End of the shape.
// A roadmap goal or assessment.
type Target = { id: string; kind: "assessment" | "goal"; title: string; due_on: string | null; status: string }; // its id, kind, name, due date and status.
// An earlier version, as it was saved.
type Version = { // (the shape)
  id: string; // its id,
  plan_id: string; // the plan,
  version: number; // its number,
  changed_at: string; // when it was saved,
  change_note: string | null; // what changed (if noted),
  content: { overview: string; terms: { term: number; focus: string; targets: { kind: string; title: string; due_on: string | null }[] }[] }; // and the plan as it was.
}; // End of the shape.

// The yearly study plan card. Everyone who can see the student sees it; the
// student's tutor or an admin can change it while the student has study plans.
export async function YearPlanCard({
  studentId, // the student,
  canEdit, // whether the viewer can change it (their tutor or an admin),
}: { // (their types:)
  studentId: string; // an id,
  canEdit: boolean; // true or false.
}) { // (end of the settings)
  const supabase = await createClient(); // Connects to the database.
  const thisYear = Number(localToday().slice(0, 4)); // This year (local time).
  const [plansRes, targetsRes, versionsRes, addOnRes] = await Promise.all([ // Reads four things at once:
    supabase // the plans:
      .from("year_plans") // from the yearly plans table,
      .select("id, plan_year, overview, version, updated_at, year_plan_terms(term, focus), year_plan_term_targets(term, target_id)") // with terms and links,
      .eq("student_id", studentId) // for this student,
      .gte("plan_year", thisYear - 1) // from last year on,
      .order("plan_year"), // oldest year first;
    supabase // the roadmap goals and assessments:
      .from("roadmap_targets") // from the roadmap,
      .select("id, kind, title, due_on, status") // with their details,
      .eq("student_id", studentId) // for this student,
      .order("due_on", { ascending: true, nullsFirst: false }) // soonest first,
      .limit(200), // at most 200;
    supabase // the earlier versions:
      .from("year_plan_versions") // from the versions table,
      .select("id, plan_id, version, changed_at, change_note, content") // with what each said,
      .eq("student_id", studentId) // for this student,
      .order("version", { ascending: false }) // newest first,
      .limit(40), // at most 40;
    supabase.rpc("add_on_for_student", { p_code: "study_plans", p_student: studentId }), // and whether the student has study plans.
  ]); // End of the reads.
  const plans = (plansRes.data ?? []) as Plan[]; // The plans.
  const targets = (targetsRes.data ?? []) as Target[]; // The goals and assessments.
  const versions = (versionsRes.data ?? []) as Version[]; // The versions.
  const addOn = ((addOnRes.data ?? []) as { has_it: boolean }[])[0]; // The study plans add-on status.
  const editable = canEdit && (addOn ? addOn.has_it : true); // Can change it: their tutor or an admin, while the student has study plans (the database checks again).
  const byId = new Map(targets.map((t) => [t.id, t])); // Looks up a goal or assessment by id.
  // Years to show: those with a plan, plus this year (and next year from October) for those who can write one.
  const years = [...new Set([...plans.map((p) => p.plan_year), ...(editable ? [thisYear, ...(Number(localToday().slice(5, 7)) >= 10 ? [thisYear + 1] : [])] : [])])].sort(); // (in order)
  if (years.length === 0) return null; // A family with no plan yet: no card.
  const current = plans.find((p) => p.plan_year === thisYear); // This year's plan (if any).

  return ( // Shows:
    <Card // a card:
      collapsible // that can be opened and closed,
      defaultOpen={false} // closed to start, to keep the page short,
      title="Yearly study plan" // its title,
      description={current ? `${thisYear} plan, last changed ${shortDate(localDate(current.updated_at))}. The plan for each session is with its session summary.` : "No plan for this year yet."} // when it last changed, and where weekly plans are.
    >{/* (end of the card settings) */}
      <div className="space-y-6">{/* each year, spaced out: */}
        {years.map((year) => { // For each year:
          const plan = plans.find((p) => p.plan_year === year); // its plan (if any),
          const planVersions = plan ? versions.filter((v) => v.plan_id === plan.id && v.version < plan.version) : []; // its earlier versions,
          const linked = (term: number) => (plan?.year_plan_term_targets ?? []).filter((l) => l.term === term).map((l) => byId.get(l.target_id)).filter((t): t is Target => Boolean(t)); // the goals and assessments linked to a term,
          const focus = (term: number) => plan?.year_plan_terms.find((t) => t.term === term)?.focus ?? ""; // and a term's focus.
          return ( // Shows:
            <section key={year} className="space-y-3">{/* the year's block: */}
              <h3 className="text-sm font-semibold text-zinc-900">{year}{year === thisYear ? " (this year)" : ""}{plan ? ` · version ${plan.version}` : ""}</h3>{/* the year and version, */}
              {!plan && <Empty>No plan for {year} yet.</Empty>}{/* no plan yet: says so, */}
              {plan && ( // the plan:
                <div className="space-y-3 text-sm">{/* its parts: */}
                  {plan.overview && <p className="whitespace-pre-line text-zinc-800">{plan.overview}</p>}{/* the overview, */}
                  <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">{/* the terms, two across on wider screens: */}
                    {TERMS.filter((term) => focus(term) || linked(term).length > 0).map((term) => ( // each term with something in it:
                      <div key={term} className="rounded-xl border border-zinc-200 p-3">{/* a box: */}
                        <p className="font-medium text-zinc-900">Term {term}</p>{/* the term, */}
                        {focus(term) && <p className="mt-1 whitespace-pre-line text-zinc-700">{focus(term)}</p>}{/* its focus, */}
                        {linked(term).length > 0 && ( // and its goals and assessments:
                          <ul className="mt-2 list-disc space-y-0.5 pl-5 text-zinc-700">{/* a list: */}
                            {linked(term).map((t) => <li key={t.id}>{t.kind === "assessment" ? "Assessment" : "Goal"}: {t.title}{t.due_on ? `, ${shortDate(t.due_on)}` : ""}</li>)}{/* one line each. */}
                          </ul> // End of the list.
                        )}{/* (end of the links) */}
                      </div> // End of the box.
                    ))}{/* (end of the terms) */}
                  </div>{/* End of the terms. */}
                  {planVersions.length > 0 && ( // earlier versions:
                    <details>{/* a fold-out list: */}
                      <summary className="cursor-pointer text-zinc-600">Earlier versions ({planVersions.length})</summary>{/* its heading, */}
                      <ul className="mt-2 space-y-3">{/* the versions: */}
                        {planVersions.map((v) => ( // each one:
                          <li key={v.id} className="rounded-xl bg-zinc-50 p-3">{/* a pale box: */}
                            <p className="font-medium">Version {v.version}, {shortDate(localDate(v.changed_at))}</p>{/* its number and date, */}
                            {v.change_note && <p className="text-zinc-600">What changed: {v.change_note}</p>}{/* the note on what changed, */}
                            {v.content.overview && <p className="mt-1 whitespace-pre-line">{v.content.overview}</p>}{/* the overview then, */}
                            {v.content.terms.map((t) => ( // and each term then:
                              <p key={t.term} className="mt-1">{/* a line: */}
                                <span className="font-medium">Term {t.term}:</span> {t.focus}{/* the term and its focus, */}
                                {t.targets.length > 0 && ` (${t.targets.map((g) => g.title).join("; ")})`}{/* and its goals and assessments. */}
                              </p> // End of the line.
                            ))}{/* (end of the terms) */}
                          </li> // End of the box.
                        ))}{/* (end of the versions) */}
                      </ul>{/* End of the versions. */}
                    </details> // End of the fold-out list.
                  )}{/* (end of the earlier versions) */}
                </div> // End of the parts.
              )}{/* (end of the plan) */}
              {editable && ( // For the tutor or an admin: the form to write or change it.
                <details>{/* a fold-out: */}
                  <summary className="cursor-pointer text-sm font-medium text-brand">{plan ? `Change the ${year} plan` : `Write the ${year} plan`}</summary>{/* its heading, */}
                  <div className="mt-3">{/* the form: */}
                    <ActionForm action={saveYearPlan} submitLabel="Save the plan">{/* sending to saveYearPlan, with a "Save the plan" button: */}
                      <input type="hidden" name="student_id" value={studentId} />{/* the student (hidden), */}
                      <input type="hidden" name="plan_year" value={year} />{/* the year (hidden), */}
                      <TextArea label="Overview of the year" name="overview" maxLength={1500} defaultValue={plan?.overview ?? ""} hint="The aims for the year, the subjects, and any big dates." />{/* the overview, */}
                      {TERMS.map((term) => ( // for each term:
                        <fieldset key={term} className="space-y-2 rounded-xl border border-zinc-200 p-3">{/* a box: */}
                          <legend className="px-1 text-sm font-medium text-zinc-800">Term {term}</legend>{/* the term, */}
                          <TextArea label="Focus: topics and skills" name={`term${term}_focus`} maxLength={1500} defaultValue={focus(term)} />{/* its focus, */}
                          {targets.length > 0 && ( // and, if the roadmap has any, its goals and assessments:
                            <div className="space-y-1 text-sm">{/* a list of tick boxes: */}
                              <p className="text-zinc-600">Goals and assessments from the roadmap for this term:</p>{/* its heading, */}
                              {targets.filter((t) => t.status === "open" || linked(term).some((l) => l.id === t.id)).map((t) => ( // each open one (or one already linked):
                                <label key={t.id} className="flex items-start gap-2">{/* a tick box with its words: */}
                                  <input type="checkbox" name={`term${term}_targets`} value={t.id} defaultChecked={linked(term).some((l) => l.id === t.id)} className="mt-1" />{/* the tick box (ticked if linked), */}
                                  <span>{t.kind === "assessment" ? "Assessment" : "Goal"}: {t.title}{t.due_on ? `, ${shortDate(t.due_on)}` : ""}</span>{/* and what it is. */}
                                </label> // End of the tick box.
                              ))}{/* (end of the list) */}
                            </div> // End of the tick boxes.
                          )}{/* (end of the goals and assessments) */}
                        </fieldset> // End of the term's box.
                      ))}{/* (end of the terms) */}
                      {plan && <Field label="What changed and why (optional)" name="change_note" maxLength={300} hint="The family sees this note with the update." />}{/* a note on what changed (for a change). */}
                    </ActionForm>{/* End of the form. */}
                  </div>{/* End of the form block. */}
                </details> // End of the fold-out.
              )}{/* (end of the form) */}
            </section> // End of the year's block.
          ); // End of what is shown for one year.
        })}{/* (end of the years) */}
      </div>{/* End of the years. */}
    </Card> // End of the card.
  ); // End of what is shown.
} // End of YearPlanCard.
