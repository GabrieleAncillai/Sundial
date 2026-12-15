# Overview

Sundial is a local-first planner for commitments that recur across personal life,
work and home. One app, three spaces: **Personal**, **Work** and **Home**.

Most people keep their obligations in too many places: work calendars, chat,
task boards, notes apps, messages and their own head. Sundial puts the day, week
and month back into one calendar, so collisions are visible before they become
problems.

## What Sundial does

- **One calendar** for the day, week and month. Work shifts are background
  blocks; home and personal obligations sit in front of them.
- **Three spaces:** Personal for taxes, bills, renewals and important dates;
  Work for jobs, projects and shifts; Home for inventory, shopping, groceries
  and maintenance.
- **Flexible shifts** that can express fixed weekly schedules, rotating cycles,
  per-day times, overnight shifts and date exceptions.
- **Recurring commitments** handled properly: daily, weekly, every N days,
  monthly, yearly, and interval after completion for maintenance.
- **Timezone-aware timed items.** Change the device timezone and timed entries
  and shifts move with it. All-day dates stay dates.
- **Reminders with lead time**, early enough to act rather than at the moment
  something is already late.
- **Per-occurrence completion**, so checking off this week's chore does not
  check next week's.
- **A dated journal** for free-form memories with photos, quick capture, “on
  this day”, search and topic/pattern insights.
- **Read-only companion-app integrations** for data another app already owns.
- **Optional LAN sync** between the user's own devices, automatic when both are
  on the same network. No cloud, no account, no telemetry.
- **Optional local MCP endpoint** for a desktop agent, off by default.

## Platforms

Android is the daily driver because reminders have to reach the user away from
the desk. Linux desktop is the second target because that is where planning and
the local agent run. Both come from the same Flutter codebase; Windows and macOS
should follow with little extra work.

## Not in scope

- A cloud service or hosted account.
- A shared or social planner.
- A full replacement for a calendar provider.
- A chatbot inside the app.

Finance is no longer out of scope: the offline-first tracker (accounts, ledger,
recurring obligations, receipts and optional FX) shipped in the v4 line.

## Status

Sundial 1 (`1.0.0+10`) is in release preparation. The row-by-row evidence is in
[compliance-matrix.md](compliance-matrix.md); the remaining gate is the
[device checklist](device-checklist.md), with the latest interactive pass in
[device-run-2026-11-26.md](device-run-2026-11-26.md). The planner, responsive
shell, spaces/jobs/homes/people, projects, habits, timing modes, Stats,
sectioned settings, Aero/Classic styles, backup and rotation, home inventory,
shopping and maintenance, ICS/CSV/GymMane/companion interchange, optional LAN
replica sync and the local MCP endpoint are implemented. English and Spanish are
covered. Reboot rescheduling is blocked by EMUI; opening the app rebuilds the
queue. The archived v0.9 constraint audit is in
[compliance-audit.md](compliance-audit.md).

- [Full docs](full-docs.md): architecture, data model, feature areas and roadmap.
- [Completion plan](completion-plan.md): the v0.6 → v1.0 milestone record and
  acceptance criteria.
- [Progress](progress.md): the dated log of shipped work and live test counts.
- [Device checklist](device-checklist.md): the v1.0 on-device gate, run prompts
  and latest reports.
- [Compliance matrix](compliance-matrix.md): current constraint status and open
  items.
- [Reference map](reference-map.md): where to look in GymMane and Streak.
- [Screenshots](screenshots/): the current Aero, menu and Home captures rendered
  from the app.
- [Contributing](../CONTRIBUTING.md): setup, layout, house style and tests.
- [Agent brief](../AGENTS.md): self-contained kickoff prompt for a coding agent.

Sundial is GPL-3.0-only, the same license as its primary references. See
[LICENSE](../LICENSE), [ADDITIONAL_TERMS.md](../ADDITIONAL_TERMS.md) and
[CREDITS.md](../CREDITS.md).
