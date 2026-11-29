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
- A finance tracker.
- A full replacement for a calendar provider.
- A chatbot inside the app.

## Status

v0.9 shipped, then `feat/product-polish` rebuilt the product surface and
`feat/compliance-v2` repaired the data-integrity defects found in that surface.
The row-by-row status is in [compliance-matrix.md](compliance-matrix.md). The
MCP endpoint was hardened on 2026-11-29 to MCP 2025-06-18 with strict sessions,
Origin/Host checks, rate limits, atomic writes and 59 tools, including read-only
CSV/ICS export. The 2026-11-09 Huawei device pass closed install, notifications
on API 29, timezone, LAN, MCP and backup/CSV; the app-lock feature was removed
from the product, so that part of the old note no longer applies. The widget,
OEM battery, accessibility/contrast audit and signed release remain in
[completion-plan.md](completion-plan.md). Reboot rescheduling is blocked by
EMUI. See [device-run-2026-11-09.md](device-run-2026-11-09.md). Today, Week
and Calendar tabs (with a 24-hour day timeline), tags, flexible shifts with
per-slot checklists, reminders with custom times and actions, settings, backup
and rotation, home inventory, shopping lists, interval maintenance, a soft
sleep window, ICS import/export, GymMane schedule import, CSV interchange,
companion import, optional LAN pairing with persistent read-only snapshots, a
local MCP endpoint with strict 2025-06-18 sessions and a 59-tool surface, and global
search exist. An Android home-screen widget shows today's plan, and the app uses
the adapted GymMane/Streak visual language. Multi-day entries, tagged shifts,
work hours and quiet hours are in. The `feat/product-polish` branch adds the
responsive shell, space jobs/homes/people, projects, habits, timing modes,
Stats and sectioned settings, and removes the app lock. English and Spanish are
covered. The constraint audit is in [compliance-audit.md](compliance-audit.md).

- [Full docs](full-docs.md): architecture, data model, feature areas and roadmap.
- [Completion plan](completion-plan.md): the active v0.6 → v1.0 milestones and
  acceptance criteria.
- [Progress](progress.md): the dated log of shipped work and live test counts.
- [Device checklist](device-checklist.md): the v1.0 on-device gate, run prompts
  and latest reports.
- [Compliance audit](compliance-audit.md): constraint status and open findings.
- [Reference map](reference-map.md): where to look in GymMane and Streak.
- [Screenshots](screenshots/): the current Aero, menu and Home captures rendered
  from the app.
- [Contributing](../CONTRIBUTING.md): setup, layout, house style and tests.
- [Agent brief](../AGENTS.md): self-contained kickoff prompt for a coding agent.

Sundial is GPL-3.0-only, the same license as its primary references. See
[LICENSE](../LICENSE), [ADDITIONAL_TERMS.md](../ADDITIONAL_TERMS.md) and
[CREDITS.md](../CREDITS.md).
