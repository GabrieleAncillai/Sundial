# Sundial: full docs

Status: v1.0 release candidate (`1.0.0+10`), Flutter 3.50.1. Last updated
2026-12-03. The milestone record is in [completion-plan.md](completion-plan.md);
the current constraint evidence is in [compliance-matrix.md](compliance-matrix.md).

This is the long version. The short version is in [overview.md](overview.md).
The file-by-file map of the reference projects is in
[reference-map.md](reference-map.md). Nothing in this document is more important
than the app being useful.

## 1. What Sundial is

A personal planner for the week and month as they actually happen. One app,
three spaces: Personal, Work and Home.

It has to hold work shifts, house inventory and maintenance, personal admin,
relationship and family dates, health commitments, project deadlines and sleep,
without turning into a project management tool. It works offline. It syncs only
on the user's own LAN, automatically when both devices are reachable, and only
if that is turned on. It can expose a local MCP endpoint for a desktop agent,
also optional.

The design target is not "a better todo list". It is a calendar that can show
two domains at once: *the late shift is on Thursday, and the anniversary dinner
is the same evening*.

## 2. One app, three spaces

An earlier version of this plan had separate Home and Work apps, and then one
app with Home and Work spaces. The current decision is one app with three
spaces:

- **Personal:** taxes, phone and utility bills, renewals, personal todos,
  friends' and family birthdays, yearly parties and personal dates.
- **Work:** everything work related. Tags separate each job or project.
- **Home:** house inventory, shopping and grocery lists, periodic maintenance,
  household obligations and home projects.

The reason is the collision. The useful moment is not "show me work tasks" or
"show me home tasks". It is the overlap between them. Separate apps cannot show
that, and separate apps would recreate the same fragmentation the planner is
meant to fix, only with nicer icons.

The maintenance reason is just as important. One app means one repository, one
release pipeline and one set of shared rules. Spaces are database rows, not an
enum, so a fourth space is a data change rather than a migration.

Tags are the answer for jobs inside Work and for people/groups inside Personal.
Do not add a second space for each job.

## 3. The week it has to survive

The app is built around load, not around an ideal week. It has to handle:

- **Shift work.** Fixed weekly shifts or a rotation, including overnight shifts.
  A shift is a block, not a task. Times can differ by day and by week, and a
  date can be swapped or given as an exception.
- **Flexible work.** Deadlines, meetings and focus blocks that move. Consistency
  matters more than a fixed schedule.
- **Home.** Bills, groceries, cleaning, inventory and maintenance that is due
  "N months after the last service" rather than on a calendar date.
- **Personal.** Taxes, renewals, appointments, personal todos, birthdays,
  anniversaries and yearly events. Planning often has to start weeks before the
  date.
- **Health.** Gym times, appointments and a sleep window that survives late
  shifts.
- **Projects.** Time reserved for work that only moves when it is given time.
- **Admin.** Renewals, taxes, insurance and other deadlines that do not announce
  themselves.

Anything described as "when I remember" is what the app is for.

## 4. Problems and features, area by area

### 4.1 Work: shifts, jobs and checklists

**Problem.** Work life is split across calendars, chat, issue trackers and
memory. Flexible work blurs into home time. Shift work repeats a checklist every
shift, with no way to see whether it was actually done. A user with several jobs
needs to separate them without creating a new app.

**What the app should do.**

- A Work space with one entry per commitment.
- Tags for jobs or projects, so the week can be filtered by context.
- Shifts as background blocks. A shift is not a task and is not checked off.
  It takes the colour of its job context, falling back to the Work colour when
  the pattern has no context.
- A shift pattern that can express any schedule the user can put in a calendar:
  fixed weekly, rotating N-day cycles, arbitrary cycle lengths, per-day start
  and end times, multiple slots per day, overnight shifts, and date exceptions.
- A checklist template per shift. Completion is per shift occurrence, not per
  template item, so today's checks do not mark tomorrow's as done.
- Calendar read, ICS first. Provider OAuth later, only if ICS is not enough.
  No chat or issue-tracker integration in v1.

**Current state.** Manual entries, today and week views, per-occurrence
completion for recurring things. The shift-pattern engine and editor are built
and tested, including cycles, multiple slots per day, overnight slots and date
exceptions. The calendar's day sheet sets each work pattern to usual, working
or free for one date; it writes a single date exception, so a weekend decided
week by week and a monthly free Saturday stay single rows rather than one-off
entries. A pattern can carry a checklist, and each shift date stores its own
completions. Read-only ICS import is shipped with a documented RRULE subset.
Overlapping shifts stay full-width blocks: the later shift paints its
translucent fill over the earlier one, so the shared minutes read as a blended
tint instead of a split column, and labels that would collide stack one line
apart. An entry with a start time and no end renders as a fixed-height block
with a dashed bottom edge, so it reads as continuing rather than having a short
duration. The editor still blocks overlaps inside one pattern; overlaps between
two patterns stay allowed because they can be intentional, but they no longer
hide each other.

**Shift example.** A 14-day cycle or per-date exceptions must express:

- Week 1: Mon-Fri 15:00-22:00, Saturday 10:00-23:00, Sunday free.
- Week 2: Mon-Fri 15:00-22:00, Saturday free, Sunday 10:00-22:00.

Do not force the user into a fixed weekly template. Do not encode shifts as
hundreds of one-off entries. The editor must preview the next N days and
validate overlaps.

**Open.** None for v1. Checklist items live in `shift_checklist_item_records`,
and completions are keyed by item and shift date in
`shift_checklist_completion_records`.

### 4.2 Home: inventory, shopping and maintenance

**Problem.** Some obligations are monthly, some are weekly, and some are due
relative to the last time they were done. A fixed date drifts the moment the
work happens early or late. Household items, groceries and spare parts are
usually tracked in a separate list or not at all.

**What the app should do.**

- Household inventory built from a catalog of common goods, with a real product
  and one or more stock variants. Each variant can use its own unit, pack size,
  quantity, minimum stock, expiry date and locations. Three 5-gallon water
  bottles and four 5-litre bottles are two variants of one product, not four
  unrelated rows.
- Persisted categories, locations and units that the user can add, rename,
  recolor and delete. Categories and locations carry an icon and color; units
  carry a short symbol and a count/weight/volume/length kind.
- Shopping and grocery lists that are tied to inventory: low, empty and expired
  stock becomes a suggestion, linked lines restock the exact variant, and
  one-off items still work without inventory.
- Periodic maintenance and repairs, with a service log, manual rescheduling, and
  an optional timed calendar block for the next service or the service that was
  just done.
- Three shapes of obligation:
  1. Fixed calendar recurrence: rent, utility bills, subscriptions.
  2. Interval after completion: service the boiler every 6 months after the
     last service.
  3. One-off with a date: an inspection, a repair, a delivery.

The v13 model handles the Home surface. `home_item_records` stores one row per
stock variant, grouped by `groupId`; `home_category_records`,
`home_location_records` and `home_unit_records` are user-editable reference
data, and `home_item_location_records` allows an item to live in more than one
place. Checking a linked shopping line restocks that exact variant and records
the purchase. `lastCompletedAt` plus `repeatAfterCompletionDays` on an entry
covers interval maintenance; `maintenance_log_records` keeps the service
history, and rescheduling moves the next due date without pretending the work
was done.

**Seeded catalog.** `lib/data/household_catalog.dart` carries the built-in
household catalog, with English and Spanish names, descriptions, an icon, a
color, a default category, unit, pack size, minimum and optional shelf life.
Catalog ids are stable (`catalog-*`), so a renamed item keeps its art and
localized name until the user deliberately changes it. The database seeds only
categories, locations and units; the catalog itself is code, not rows.

**Shipped screens and rules.** `features/home_inventory/pages/` holds the
grouped inventory, the searchable catalog, the category/location/unit manager,
the grouped shopping list and the gadget page. The inventory editor keeps
product-level fields on the product and size fields on the variant, so adding
another size reuses the group and only asks for the pack size; clearing a
category or unit persists the clear instead of remapping the old text. A
quantity reads `3 Bottle · 5 gal`, never `3 × 5 gal`: the pack describes the
size, it is not a multiplier. Checking a linked shopping line records the
purchase and restocking it; unchecking reverses the recorded purchase even if
the line was edited or relinked, and removing a variant unlinks its lines so an
archived size cannot receive stock. Gadget service dates are read in the
entry's zone (UTC for all-day rows), so an all-day service never drifts a day
in far-east or far-west device zones. The pages are covered by
`test/home_inventory_v2_test.dart` and the screenshots `v1.6-home-*.png`.

**Not this.** A full inventory-management or accounting system. A lightweight
list that answers "what do we have, what is missing, what needs service" is the
target.

### 4.3 Personal: admin, dates and people

**Problem.** Taxes, bills, renewals and important dates do not announce
themselves. People remember the date and forget the planning around it. A
birthday, anniversary or visit usually needs a booking, a gift or a free
evening, and all of that has to start earlier than the day itself.

**What the app should do.**

- Recurring obligations and annual deadlines with lead-time reminders.
- A note field for the portal link or account reference.
- Yearly recurring dates with more than one reminder: 30 days before, 7 days
  before, 1 day before. The point is time to act.
- A way to mark a small group of dates as "partner", "family" or "friends". A
  tag is enough; this is not a CRM.
- An optional daily reminder to reach out, not a task to check off.
- Personal todos and project blocks.

**Current state.** Multiple reminders per entry, yearly dates, tags and a
global tag filter are shipped. The Personal space carries admin and people
dates. Habits support weekly targets and monthly quotas, including several
check-ins on the same day.

**Not this.** A shared account or a couples planning app. If another person
needs visibility, a read-only calendar export is a better answer than shared
editing.

### 4.4 Health and sleep

**Problem.** Gym time is the first thing dropped when a shift runs late, and
sleep is the first thing cut.

**What the app should do.**

- Gym times from a companion app, read-only. Not workout logs, just schedule
  blocks.
- A sleep window per day: latest bedtime from tomorrow's first commitment,
  earliest wake time from today's last commitment plus commute and wind-down.
  Shown as a soft block, not a task.
- A warning when a plan eats into the window, not a lecture.

**Current state.** The Today screen shows a soft sleep window computed from
today's last timed end and tomorrow's first timed start, with configurable
commute, wind-down and wake buffers. It warns when the plan leaves no gap. It is
a background hint, never a task or a notification. Manual gym entries work;
companion-app integration is still later and read-only.

### 4.5 Personal projects and startups

**Problem.** Consistency. The boards already exist; another board is not the
answer. What is missing is reserved time and deadlines that show up before they
are urgent.

**What the app should do.**

- Deadlines and a weekly review block.
- A project tag, so the amount of the week spent on self-directed work is
  visible.
- No issue-tracker integration in v1. If it happens, read-only deadlines, not
  two-way sync.

### 4.6 Journal: small facts worth remembering

**Problem.** Plans capture what must happen, not what already happened. The
small facts that make good conversation, explain where something was left or
reveal a habit live in memory until they are gone.

**What the app should do.**

- Capture one line in a couple of seconds, with the date defaulting to today.
- Keep optional details: a longer note, a place, a space, tags, an amount and a
  currency.
- Recall by search, “on this day” from earlier years, or a random memory.
- Show patterns: how often a tag occurs, what was recorded per topic and
  currency, and which weekdays and months are busiest.
- Stay offline, use the existing tags, participate in replica sync and expose a
  small read/write MCP surface.
- Do not become a mood tracker, a social feed or a second calendar.

**Current state.** Shipped as the Journal tab with a quick capture, editor,
month timeline, filters, on-this-day, random recall, Insights and global search
results. See [Journal (2026-12-08)](#journal-2026-12-08).

## 5. Time, offline, identity, sync and MCP

### 5.1 Timezone-aware by default

This supersedes the earlier wall-clock model and is implemented in v0.1.5.

- Timed entries and shift patterns store the wall-clock template (`dateKey`,
  `startMinute`, `endMinute` or slot minutes) in an IANA `time_zone`, plus the
  resolved UTC anchor instants (`start_at`, `end_at`) for range work and sync.
- Display timed items in the device's current timezone. If the device timezone
  changes, the displayed local time and possibly the displayed date shift. That
  is intended.
- Recurrence expands in the stored IANA timezone, then converts each occurrence
  to an absolute instant. `packages/sundial_core` owns that rule; the database only
  supplies rows and completions.
- Shift patterns store a workplace timezone and local slot times, then expand
  to instants the same way. Exceptions are applied before expansion.
- All-day and date-only items remain `LocalDate` values. A birthday or a tax
  deadline is a date, not a midnight instant, and must not shift by a day.
- The planned `date` and the optional `dueDate` are separate. A dated task is
  not automatically urgent: a shopping task can sit on a day with no deadline,
  and an unscheduled task can still be due on Friday. A recurring series keeps
  its due date as an offset from each occurrence. Day deadlines compare in the
  viewer's local calendar, and due-today or overdue work raises the effective
  priority. Today marks it with a flag badge, a danger rail and a due count; a
  past due date reads `Overdue`.
- The viewer timezone is passed into every expansion and display function. A
  list of occurrences carries both `date` (stored zone) and `displayDate`
  (viewer zone), so travel never loses per-occurrence completion.
- Notifications schedule against absolute instants and reschedule on app
  start, resume and timezone change.
- Do not call `DateTime.now()` deep inside domain logic. The app reads
  `nowProvider` and `deviceTimeZoneProvider`; pure functions take both.

The v0.1.5 migration reads the device IANA zone at open time, interprets legacy
wall-clock rows and one-slot shift patterns in that zone, and backfills the
instants. Migration tests use a fixed zone so they stay deterministic.

Known limitation: the device timezone is re-read on resume, but a dedicated
Android `TIMEZONE_CHANGED` receiver is not implemented. A zone change while the
app is not running is picked up the next time it starts or resumes.

### 5.2 Offline by default

The core app has no internet dependency. Everything is in SQLite on the device.
Export and backup to a file is a first-class feature, not an afterthought. If
sync is never turned on, the app is complete.

### 5.3 Identity is pairing, not an account

Username plus PIN, no server, no email, no password reset. The PIN is hashed
locally with PBKDF2-HMAC-SHA256 (210,000 iterations, 16-byte random salt) and is
never sent anywhere. It exists to unlock pairing on the device, not to identify
the user to a service.

Each device also generates a self-signed RSA-2048 TLS certificate on first use.
Peers pin its SHA-256 fingerprint. The private key, PIN hash and pairing secrets
live in `identity_records` and `paired_device_records`, which are deliberately
excluded from JSON backups.

Pairing flow (protocol 5, built on the protocol-4 request shape):

1. The initiating device fetches the peer's pinned certificate and sends a
   pairing request with a one-time six-digit code and its own device identity
   and plan id. One request is active at a time, it expires after five minutes,
   and the endpoint is rate-limited.
2. The peer shows an in-app approval card with the device name, username,
   certificate fingerprint and the same code. Approval requires the local PIN;
   the PIN is never sent.
3. Both sides derive the short-lived pairing key from the code and **both**
   fingerprints with PBKDF2 (150,000 iterations). The initiating device sends
   the random 32-byte shared key inside AES-256-GCM under that key, bound by an
   HMAC and a one-time approval token. The peer stores the key and returns an
   HMAC acknowledgement under it.
4. Every later request is signed with HMAC-SHA256 over method, path, timestamp,
   nonce and body hash. The server accepts a five-minute clock window and keeps
   a per-device nonce cache to reject replays.

Pairing requests can only arrive while Sundial is running. The Devices page
restores manual host/port entry for networks where mDNS is blocked. A
background pairing service is a later, off-by-default extension. Protocol 4 added
content-addressed media sync. Protocol 5 adds the journal entities; a device
advertising protocol 4 or lower is refused with the existing "needs a Sundial
update" message because it cannot apply a page containing `journalEntry` or
`journalEntryTag`.

Unpairing removes the row locally; the other device keeps its own copy. There
is no account to delete and no password-reset channel. The PIN is a local
gate, not a defense against someone holding the unlocked device.

### 5.4 LAN sync: pull-only replicas (schema v20, protocol 5)

Each app owns its copy of the planner. The replica-sync decision supersedes
the earlier query-only rule: paired devices hold full replicas and merge with
a field-level LWW map plus tombstones. Phases 2 and 3 shipped on 2026-11-21: schema v14, the merge
mapping, local change capture, the replica store/apply engine, signed
snapshot/changes endpoints, scheduled pulls, source replacement and the Devices
sync UI. Media sync (Design B) shipped on top of it with schema v15 and
protocol 4: context and project images travel by content-addressed id over a
signed, paired-only endpoint, never as paths. The old read-only snapshot
endpoint and table are kept for one release because the MCP adapter still shares
the payload helpers; no UI reads them. Schema v16 adds monthly habit quotas:
`habit_records.target_period` (`week` or `month`) and
`habit_completion_records.check_in_count`. The habit `schedule` merge group
carries the period and the completion `count` group carries the day's total.
Older peers ignore the new period and keep the weekly reading; v15 backups
import with `week` and one check-in per day. Schema v17 is index-only: it adds
secondary indexes for the calendar and the other hot reads without changing a
row shape, merge group or backup payload, so backups stayed at schema 16 at
that point. Schema v18 adds the dated journal (`journalEntry`) and its tag links
(`journalEntryTag`) as two new sync entities and raises the wire protocol to 5.
Schema v19 adds the optional entry due date; schema v20 adds the tracked-session
`edited_at` marker in its own `edit` merge group and raises backups to schema 20.
A mixed-version mesh cannot apply journal rows; update every paired device before
using journal sync.

Target model:

- Every paired device holds the planner rows. Two to four devices form a full
  pairwise mesh; there is no relay and no hub.
- Each logical merge field carries a hybrid logical clock. Deletes are
  tombstones; a newer edit restores a row.
- Initial sync is an explicit source replacement, not an automatic merge. The
  target is backed up, staged and replaced transactionally.
- Only `weekStart` crosses devices as a setting. Identity, pairing keys,
  certificates, MCP tokens, app-lock secrets, sync cursors, remote snapshots
  and image paths stay device-local. `image_media_id` is the only image field
  that travels.
- The LAN server stays pull-only: it serves a snapshot and its own change feed
  and never writes into the caller's database.

Shipped in Phase 2 and Phase 3:

- Schema v14 adds a device state row (sync node id, dataset id, epoch and the
  persisted HLC), a local change feed, per-field versions, tombstones and peer
  cursors. Shift slots and exceptions carry stable `sync_id` UUIDs.
- Logical merge groups keep related columns together: `entry.timing`,
  `entry.recurrence`, `entry.classification`, `homeItem.stock`,
  `shiftSlot.slot` and the rest. Concurrent edits to different groups both
  survive; two edits to the same group resolve by HLC and node id.
- `SyncStore.snapshotPage` emits live rows and tombstones in dependency order
  with a keyset cursor and a replay point captured at snapshot start.
  `changesPage` emits only this device's local changes after a sequence.
- `SyncStore` applies a page in one transaction: accepted field versions are
  written, rejected groups are left alone, a newer tombstone hides a row and a
  newer edit resurrects it. Re-applying a page is a no-op. A live child row
  whose soft-deleted parent arrives as a tombstone is skipped as an orphan (for
  example a reminder for a deleted entry), so a page or replacement never
  aborts on a foreign key. The check also unwraps Drift's background-isolate
  error, which is how the real Android and desktop databases report SQLite
  failures.
- `SyncEngine` pulls a snapshot when the peer cursor is missing or the dataset
  differs, follows deltas otherwise, and restarts from a snapshot when a peer
  epoch changes.
- `SyncService` pulls on start, resume, discovery, the five-minute timer and
  manual refresh. Pulls are serialized per peer; one failure never blocks the
  other peers or the local plan.
- Source replacement is staged and transactional. The target verifies its PIN,
  writes an automatic backup when it has user data, stages every snapshot page
  and then clears and applies in one transaction. It adopts the source dataset
  and `weekStart`, generates a new node id and epoch, moves its HLC past the
  source and records the source cursor. Identity, pairing records, MCP token
  and device-local settings survive.
- The Devices page shows per-peer sync status, a “different plan” source
  choice, a PIN-gated replace action, and a roster of devices learned from
  peers but not yet paired directly.
- Each paired card carries a live connection pill: Online, Offline, or Not
  detected. The pill is backed by a lightweight presence probe rather than the
  five-minute replica pull. A probe is one pinned `GET /sundial/v1/info`; it
  reads no plan data. The probe runs every 20 seconds unless a pull just proved
  the peer reachable, and a peer drops to Offline after a failed probe or 60
  seconds without contact. A successful probe after an offline period pulls the
  peer immediately, so changes queued during a network switch arrive within
  seconds instead of on the five-minute timer. A matching pull also clears the
  stale “different plan” source choice.
- Discovery reports resolved, updated and lost services. A lost service leaves
  the nearby list without making the paired sync state vanish. When discovery
  reports a different host or port for a paired peer, the 20-second pull
  throttle is bypassed so the new address is dialled at once.
- If a recently reachable peer is offline and mDNS has not produced a fresh
  address, the browser is re-queried at most once a minute. The watchdog stops
  after ten minutes without contact so a powered-off device does not cause
  endless discovery churn.
- The Devices page also shows this device's own transport state: the bound LAN
  address and port, “Waiting for a LAN address” while only loopback is bound,
  “Reconnecting after a network change”, or Offline when sync is switched off.
  A connection-details sheet lists the peer address, last mDNS sighting, last
  successful contact, last probe, last sync, last sync error and discovery
  availability. This is a diagnostic surface only; it never writes plan data.
- After a remote apply, the app shell rebuilds the reminder queue, reloads
  `weekStart` and refreshes the Android home widget. It does not play a sound
  or notify for ordinary remote edits.
- A device-local developer mode (Settings → Developer → Enable developer
  options) unlocks a read-only sync debug log. The page reads the same
  bookkeeping the engine uses: the local change feed newest first with the HLC
  of every changed merge group, the accepted field versions, tombstones and
  peer cursors. It watches the tables live, caps each list and copies the whole
  snapshot as JSON. It never appends to the feed or mutates replica rows.
  Neither GymMane nor Streak has replica sync, so this diagnostic is a Sundial
  deviation with no upstream equivalent.
- Protocol 3 added `POST /sundial/v1/sync/snapshot` and
  `POST /sundial/v1/sync/changes`. Both require the paired shared key and sign
  the request body, timestamp, nonce and path.
- Protocol 4 adds `POST /sundial/v1/sync/media`, a signed, paired-only,
  pull-only request of up to 32 SHA-256 ids. It serves only files registered in
  the local `media_cache_records`, verifies the hash, caps each image at 4 MiB
  and a response at 8 MiB, and never accepts a path. Unknown ids come back in
  `missing`; oversized or malformed requests are rejected rather than truncated.

Still shipped transport and discovery:

- mDNS/DNS-SD advertisement and browsing through Bonsoir (`_sundial._tcp`), with a
  manual host and port fallback when the platform daemon is unavailable. The
  TXT record carries the bound IPv4; clients prefer it because Avahi can
  otherwise resolve a dual-stack host to an IPv6 link-local address that the
  IPv4 listener cannot answer.
- HTTPS with the device's pinned self-signed certificate. The server binds to
  the LAN and uses an ephemeral port; only paired devices with a valid HMAC
  signature can query.
- Interim read-only resources: `summary` (today's plan and next shifts),
  `entries`, `shifts`, `spaces`, `tags`, `contexts`, `projects`, `habits`,
  `home` and `shopping`. Date ranges are capped at 366 days.
- A single opt-in master switch. When it is on, the app starts the server and
  discovery on launch, pulls on resume and when mDNS reports a peer, and polls
  every five minutes. Manual refresh is always available.
- The LAN endpoint follows the device's private IPv4. Resume, every refresh and
  a 15-second interface check compare the bound address with the interfaces the
  device currently owns; a Wi-Fi, hotspot or VPN switch stops the old socket,
  rebinds (reusing the port when possible), restarts mDNS advertisement, clears
  the pull throttle and probes every peer at once. A loopback bind is never
  advertised as the TXT `ip4`.
- Peer status is kept in memory and per-peer cursors are persisted. If a device
  is offline, the local plan keeps working and that device shows its own error.
- The transitional `/sundial/v1/query` resource set still answers for one
  release and the `remote_snapshot_records` table is no longer written by the
  UI path; the Devices page uses replica sync status instead.
- No cloud relay and no background traffic when the devices are not on the same
  network.

#### Context and project images (Design B)

A media id is the lowercase SHA-256 hex of the PNG bytes. `context_records` and
`project_records` gained an `image_media_id`; the existing `image_path` stays a
device-local display path and is stripped from every snapshot, change, media
request and media response. The `image` merge group is atomic, so a concurrent
replacement resolves to the newest id.

- Schema v15 adds `media_cache_records` (`media_id`, `path`, `mime`, `byte_size`,
  `created_at`). It is a device-local index: it never syncs, never appears in a
  JSON backup and is rebuilt on import and migration.
- Files live at `.../media/cache/<sha256>.png`. The cache is immutable and may be
  shared by several rows; replacing or removing an image never deletes a cache
  file because a delayed peer may still ask for that hash. Editors only delete
  their own display copies.
- `saveContext` and `saveProject` read the display file inside the row
  transaction, validate the PNG signature, hash it, ensure the cache copy and
  write `image_media_id`. A missing or invalid file leaves the id null but never
  fails the row save.
- After a normal pull, `SyncEngine` fetches only the ids the local plan is
  missing, verifies every hash, installs the cache file and links affected rows
  to a local path. A row with a pending image has a null path, so the UI shows
  the icon fallback instead of a broken or stale picture. Fetch failures are
  recorded per peer and retried on the next pull; they never block row sync or
  editing.
- Source replacement is stricter: all staged image ids are fetched and verified
  before the target is cleared. If any image cannot be verified, the replacement
  aborts and the old plan stays intact, after the usual pre-replacement backup.
- The v14 to v15 migration hashes every existing context/project display file
  into the cache and sets `image_media_id`. Missing, corrupt or oversized files
  leave that row's id null without failing the upgrade.
- Backups include `imageMediaId`, include display bytes or (when the display
  copy is gone) the cache bytes, and rebuild the local media index on import.
  Schema 3-16 are accepted; a v14 backup computes ids from the restored bytes
  and a schema 3-15 backup defaults habits to weekly targets and one check-in
  per day.
- v1 keeps unreferenced cache files. There is no automatic garbage collection;
  delete-all clears the index and the managed media folder.

Neither GymMane nor Streak replicates images, so this is a documented deviation
from the reference implementations. It reuses their small-app patterns for the
editor and follows the existing signed LAN transport rather than adding a new
network stack.

### 5.5 MCP is optional and local

The MCP endpoint is a thin adapter over `PlannerRepository`, never over SQL. It
is off by default, binds to `127.0.0.1` only, and requires a random bearer token
stored with the local identity. The endpoint speaks MCP 2025-06-18 over
Streamable HTTP and returns one JSON response per request.

Transport and safety:

- Every non-initialize request needs a live `Mcp-Session-Id` and a matching
  `MCP-Protocol-Version` header. `initialize` must be the first interaction and
  `notifications/initialized` completes the lifecycle.
- Sessions last one hour, are capped at 64, and expire from memory. `DELETE /mcp`
  terminates one. `GET /mcp` returns 405 because this endpoint has no server push
  stream.
- `Origin` and `Host` must name the exact loopback endpoint. Non-loopback binds
  are rejected; the token is compared in constant time.
- Requests are capped at 1 MiB, eight run concurrently, and the token bucket
  allows 120 requests with a two-per-second refill. Reads time out after 30
  seconds. Tool calls validate their advertised input schema and reject unknown
  arguments.
- Writes are serialized behind the lifecycle gate, recheck the token and server
  generation, and stop/rotation waits for in-flight writes. An optional
  `idempotencyKey` replays one successful write and rejects key reuse with
  different input.
- Results include `structuredContent` plus text JSON. Destructive tools carry MCP
  annotations, and the in-memory audit log records tool, time, duration and
  success without arguments or personal data.
- Toggling writes invalidates sessions so a client cannot keep a stale read-only
  tool list. Unexpected errors are sanitized; local image paths are never
  returned.

The endpoint exposes 70 tools: 31 read tools and 39 gated write tools. Modules
live in `lib/features/mcp/mcp_*_tools.dart`:

- **Planner and time:** `personal.today` (legacy Personal alias), `plan.today`,
  `plan.open`, `plan.range`, `plan.search`, `plan.get`, `plan.create`,
  `plan.update`, `plan.complete`, `plan.uncomplete`, `plan.delete`,
  `plan.reminders.set`, `time.sessions`, `time.start`, `time.stop`,
  `time.finish`, `time.session.add`, `time.session.update` and
  `time.session.delete`. `time.start`, `time.stop` and `time.finish` accept an
  explicit ISO-8601 `at`; a session older than 24 hours must be closed with
  one.
- **Home:** shopping list add/update/check/delete/move/clear and read/paging;
  inventory read, adjust, save, archive, purchases and reference data;
  `maintenance.log`, `maintenance.reschedule` and `maintenance.history`.
- **Organization:** spaces, contexts, projects, tags and habits with list, save
  and delete where applicable; habit history and check-ins.
- **Shifts:** next/current shifts, range reads, pattern list/get/save/delete,
  date exceptions and per-slot checklist completion.
- **Insights and export:** the soft sleep window, grouped time/shift summary,
  and read-only CSV or ICS text through `data.export`.
- **Journal:** `journal.list`, `journal.get`, `journal.on_this_day`,
  `journal.random`, `journal.stats`, `journal.create`, `journal.update` and
  `journal.delete`. Reads are on by default; writes stay behind the same switch
  as the rest of the planner.

`plan.update` separates series and occurrence scope. `date` edits a series
anchor; `occurrenceDate` identifies the original occurrence; occurrence edits
write a `RecurrenceOverride` or skip date and never move the series anchor. A
completed or reopened recurring occurrence must be a real occurrence.

`plan.create`/`plan.update` accept title, notes, kind, priority,
context/project, icon, tags, multi-day dates, timing shape, recurrence,
maintenance interval and reminders.
Creation uses the saved planning timezone and default reminder offsets. All
tools return the persisted state, and every write refreshes the notification
queue and the Android home widget through the shared services.

Writes remain opt-in. Exports are read-only text; backup import, delete-all,
pairing and device settings remain user-initiated in the app instead of being
exposed as agent tools. No internet, external server or account is involved. A
LAN-bound MCP listener is not part of this surface.

### 5.6 Companion apps

When another app already owns a domain, the integration is read-only and
local. Sundial ships a small JSON export import for that case: the user picks a
file, chooses a space, and the rows become read-only entries with
`source = 'companion'`. The format is documented in
[companion import](#companion-export-format) below and tested with fixtures.
There is no network listener, no permission request and no background service.

Sundial works without the companion app; manual entry and ICS import remain
available. A ContentProvider client is not shipped because no specific
companion app and authority were named; the export path is the v0.4 answer.

#### Companion export format

The companion export format is deliberately small:

```json
{
  "app": "companion",
  "events": [
    {
      "id": "gym-1",
      "title": "Gym",
      "date": "2026-11-09",
      "startMinute": 1080,
      "endMinute": 1140,
      "timeZone": "Europe/Madrid",
      "notes": "Leg day"
    },
    {"id": "off", "title": "Day off", "date": "2026-11-11", "allDay": true}
  ]
}
```

`id` is optional; without it the importer derives a stable fallback key. Invalid
rows are counted as skipped. Re-importing the same file deduplicates by id and
does not update changed rows.

## 6. Data model (target)

The migration path is v1 → … → v18 → v19 → v20. The shipped schema has the shape
below, including tags, reference-data-backed home variants, shopping items,
per-slot shift checklists, shift tags, per-pattern sleep buffers, maintenance
logs, the local pairing identity, content-addressed media, monthly habit quotas,
the dated journal and the optional entry due date.

Calendar reads are windowed. `watchEntriesBetween`/`loadEntriesBetween` prune
to the padded visible range, keep modified occurrences that were moved before
their series anchor, and `entry_live_date` plus the other v17 indexes cover the
hot reads. Range-, date- and row-keyed Riverpod families are auto-disposed, so
navigating months does not accumulate subscriptions or expanded lists.

- **spaces**: id, name, color, position, timestamps, soft delete. Seeded with
  Personal, Work and Home. Spaces are rows, not an enum.
- **entries**: id, space, title, notes, kind (`task`, `event`, `obligation`,
  `deadline`), all-day `LocalDate` or timezone-aware start/end instants,
  timezone, optional `due_date_key` (the deadline independent of the planned
  date), status, recurrence JSON, source/external id, read-only flag,
  `last_completed_at`, `repeat_after_completion_days`, timestamps, soft delete.
  The wall-clock `dateKey`, `startMinute` and `endMinute` are the recurrence
  template; `start_at` and `end_at` are the resolved UTC anchor instants.
  An entry uses either a recurrence rule or a completion interval, never both.
- **completions**: entry id plus occurrence date in the entry's stored
  timezone. This is what makes a recurring chore checkable per occurrence.
  Checking this week's bins does not check next week's, and travel does not
  lose the check. A recurring multi-day span (for example a monthly bill open
  from the 1st to the 5th) is one occurrence for completion: every displayed
  day carries the same cycle anchor, so checking any day closes the window.
  Reminders can still fire on each day of the span until it is closed.
- **reminders**: entry id, offset in minutes or an absolute local time (`timeMinute`), enabled. Multiple rows per entry.
- **shift_patterns**: id, space, name, timezone, cycle length in days, anchor
  date, enabled, timestamps, soft delete.
- **shift_slots**: id, pattern id, cycle day index, start and end local
  minutes, optional label. Zero, one or multiple slots per cycle day are
  allowed; an end past 1440 crosses midnight.
- **shift_exceptions**: id, pattern id, date, type (`free`, `override`,
  `extra`), start and end, note. A free day wins over other exceptions for the
  same date; override replaces the cycle slots; extra adds to them.
- **tags**: id, space id (nullable), name, color, position, timestamps, soft
  delete.
- **contexts and projects**: grouping rows with name, description, color, icon
  and a device-local `image_path`. `image_media_id` is the lowercase SHA-256 of
  the PNG bytes and is the only image field that syncs; both tables use one
  atomic `image` merge group.
- **media_cache_records**: device-local index of `media_id`, cache path, mime,
  byte size and creation time. It is not synced, is absent from backups and is
  rebuilt on import and v14→v15 migration.
- **habits**: id, space, context, name, description, color, icon, target count,
  target period (`week` or `month`), weekday schedule, position, archived,
  timestamps, soft delete. The historical `target_per_week` column stores the
  count for either period; `target_period` says how it is measured.
- **habit_completions**: habit id, date, check-in count, created at. One row per
  habit and day. `check_in_count` lets a monthly quota record several payments
  on the same day; weekly habits stay at zero or one.
- **entry_tags**: entry id, tag id.
- **journal_entries**: id, `date_key`, one free-form `text` column, timestamps,
  soft delete. A memory is a day-level fact, so it never stores an instant or a
  timezone. Schema v21 folded the former title/body/place/amount columns into
  `text`; the migration keeps every note, place and amount as its own paragraph.
- **journal_images**: memory id, device-local `path`, display position. Photos
  are ordinary files under `media/journal/`, carried by backups and kept out of
  the live sync feed because the media endpoint only moves small PNG stickers.
- **journal_entry_tags**: journal entry id plus tag id. Journal tags reuse the
  planner tag rows, so `/statistics` can count “shaved”, “groceries” or any
  other topic without a second taxonomy.
- **home_categories**: id, name, icon, color, position, timestamps, soft
  delete. Seeded with food, spices, household consumables, cleaning, personal
  care, medicine, makeup, kitchenware, textiles, tools, miscellaneous and
  pet/garden categories; every row is editable.
- **home_locations**: id, name, icon, color, position, timestamps, soft delete.
  Seeded with kitchen, pantry, rooms, bathrooms, bedroom, hall, stairs, garage,
  yard, patio, laundry, storage, basement, attic, shed, car, balcony and office.
- **home_units**: id, name, short symbol, kind (`count`, `weight`, `volume`,
  `length`, `other`), position, timestamps, soft delete. Custom units are
  first-class.
- **home_items**: one row per stock variant: id, home context, product group id,
  name, description, icon, color, catalog id, category id/name, location id/name,
  quantity, unit id/name, pack size, minimum quantity, expiry date, notes, last
  purchased at, timestamps, soft delete. `reorderLevel` remains as a legacy
  mirror of the minimum for older backups and CSV files.
- **home_item_locations**: variant id plus location id. One variant can sit in
  several places.
- **shopping_items**: id, name, quantity, unit, pack size, checked, note,
  optional home_item link, catalog/category/icon/color metadata, position,
  timestamps, soft delete. Checking a linked item restocks that exact variant
  and stamps `lastPurchasedAt`; unchecking reverses the quantity recorded in
  the purchase row, not the line's current (possibly edited) quantity.
- **shift_checklist_items**: id, pattern id, label, position. They belong to a
  pattern, not to an entry.
- **shift_checklist_completions**: checklist item id, the shift date in the
  pattern's timezone and a stable slot key. Two slots on one date keep
  independent ticks; legacy v5 rows are migrated to the first slot of the date.
- **shift_pattern_tags**: pattern id plus tag id, the same join shape as entry
  tags. The global tag filter applies to shifts as well as entries.
- **maintenance**: reuse entries with `lastCompletedAt` and
  `repeatAfterCompletionDays`. Completing one records a completion row and
  advances the date from the day it was actually completed.
- **maintenance_logs**: id, entry id, performed date, next due date, note,
  duration minutes, created at. Completing a gadget writes a log; rescheduling
  moves the next due date without writing one.
- **settings**: key and value.
- **identity_records**: one local row with the device id and name, username,
  PBKDF2 salt and hash, self-signed certificate PEM, private key PEM and MCP
  token. Never included in a backup.
- **paired_device_records**: remote device id, name, username, pinned
  certificate fingerprint, shared key, last host and port, last seen. Never
  included in a backup.

Recurrence rules support daily with an interval, weekly by ISO weekday with an
interval, monthly on a day (clamped to the month length), and yearly (February 29
falls on February 28 in normal years). `until` is inclusive. `count` counts the
anchor as the first occurrence. Expand in the stored timezone, then convert to
instants. The pure functions live in `packages/sundial_core`; the database calls
them instead of reimplementing them.

This is not a full RFC 5545 implementation. It is the subset the app can explain
and test. Ordinal rules ("last Friday of the month") can be added later without
migrating existing data.

## 7. Screens (target)

- **Today.** Today's shifts, entries and completions, grouped by space.
- **Week.** Seven-day timeline with shift blocks and entries.
- **Calendar.** Month and week modes, month navigation, jump to today, week
  start from settings, entry/shift indicators, tap a day for detail, add from
  the day. Reference: Streak's `activity_calendar.dart`,
  `express_month.dart` and `day_timeline_page.dart`.
- **Entry editor.** Title, space, type, date/time or all-day, timezone,
  recurrence, reminder offsets or times, tags, notes, delete.
- **Shift pattern editor.** Cycle, anchor, timezone, per-day slots, exceptions,
  preview and overlap validation. Adding a slot to an empty day copies the
  nearest earlier day's slots (label, start and end); additional slots on a day
  that already has one keep the default 09:00–17:00 times.
- **Tags manager.**
- **Home inventory and shopping list.**
- **Settings.** Theme, locale, week start, work hours, default reminder lead
  times, data folder, backup, sync and MCP switches, About.
- **Backup and import.**
- **Journal.** A dated timeline with an inline quick capture, month navigation,
  space/tag filters, “on this day”, a random-memory prompt and an Insights view
  with topic counts, spending totals, weekday and month patterns.
- **Search.** Global search over entry titles and notes, journal memories, tag
  names and household items, with grouped results.
- **Android home-screen widget.** Today's plan and the next shift at a glance.

The app now has Today, Work, Home, Personal, Plan, Journal and Stats tabs, the
entry editor, the tags manager, the shift-pattern editor with checklists,
settings, About, backup/import, ICS and companion import, home inventory, the
shopping list, the Devices and pairing pages, the local MCP page and global
search. An Android home-screen widget shows today's plan.

## 8. Platform, stack, architecture and references

Flutter 3.50 and Dart 3.14, one codebase for Android and Linux desktop. Drift
over SQLite for storage, Riverpod for state, Material 3 for the UI. Android
builds use Gradle 9.5.0, AGP 9.3.1 and Kotlin 2.4.20; the legacy Kotlin and DSL
bridges remain until the remaining plugins support AGP 9 built-in Kotlin.

GymMane and Streak by InlitX are the primary references for this project. They
already solve most of the problems Sundial has, and they are the default answer for
every blocker. Before writing a new widget, screen, service, notification,
backup path, settings page, animation or build step, open the equivalent in
both repos and reuse or adapt it. The mapping is in
[reference-map.md](reference-map.md).

This applies to architecture and conventions too:

- GymMane is the reference for the small-app shell, settings, theme, l10n and
  simple screens.
- Streak is the reference for calendar, notifications, sync, motion and
  feature-first state.
- If both disagree, pick the one closer to the task and document the choice.
- If neither has an equivalent, the domain is new. Design it, test it, and
  record the deviation here.

**Deviation — Finance (v23):** neither GymMane nor Streak tracks money, so the
Finance tab is a Sundial-original domain designed in `docs/finance/README.md`
(approved 2026-12-13) rather than ported from a reference. It adds a ledger with
per-currency accounts, recurring payments, on-device invoice capture (bundled
ML Kit with its transport components stripped), optional Frankfurter v2
exchange rates off by default behind Online functionalities, a month summary,
CSV export and `finance.*` MCP tools. Money math lives in `sundial_core`
(`Money`, `ExchangeRate`, `FinanceWindow`, `FinanceSchedule`, `parseReceipt`),
storage in schema v23 and its own repository seam; nothing was borrowed from
the references except the shared shell, widgets and provider conventions.

**Stack audit (before v0.2): keep Drift and Riverpod.** GymMane's single
`ChangeNotifier` plus local JSON store and Streak's `provider` plus Hive boxes
are a good fit for their domains, but the planner needs date-range queries,
a join between entries and per-occurrence completions, and a transactional
backup import. Drift gives those directly, and the generated schema is what
makes the v1 to v2 migration test possible. Riverpod's provider overrides keep
`now`, the device timezone and the database injectable in tests. Sundial will not
run a second state-management system; feature state stays in Riverpod
providers, and the repository seam stays the only read/write path. The feature
folder split from Streak is still the target layout; files move there when a
screen grows, not as a rewrite.

The target layout follows Streak's feature-first split, with GymMane's naming:

```
lib/
├── app/          MaterialApp, shell and navigation
├── core/         shared widgets, extensions, i18n and routing
├── features/     calendar, entries, shifts, tags, home_inventory, settings,
│                 backup, sync, mcp, finance
├── models/       plain data classes that are not in sundial_core
├── services/     database, repository, platform side effects
├── state/        shared app state
├── theme/        SundialColors, light/dark ThemeData
└── l10n/         ARB files and generated strings
packages/
└── sundial_core/    pure Dart domain model, recurrence and shift rules
```

The current flat `lib/screens` and `lib/widgets` layout is a starting point.
When a screen grows into a feature, move it under `lib/features/<feature>/` with
`data/`, `state/`, `pages/` and `widgets/`, as Streak does.

English is the source locale and Spanish is the first translation. Follow the
ARB setup in GymMane and Streak: `l10n.yaml`, `lib/l10n/app_en.arb`,
`lib/l10n/app_es.arb` and a generated `AppLocalizations`. Do not leave
user-facing literals in widgets once the ARB layer exists.

Sundial is GPL-3.0-only, the same as GymMane and Streak. Keep the license, the
additional attribution terms and the About screen credit. If code is copied or
closely adapted, add the upstream attribution to `CREDITS.md` and the About
screen.

Release distribution uses GitHub Releases and Obtainium for Android, with
AppImage and Flathub as the Linux targets. Public stable versions are integers;
decimal versions are internal/nightly only. Split the APK per ABI. The tagged
workflow validates the version, generated sources, formatting, tests, production
certificate and every APK signature/package/version before publishing. Linux ships
as an AppImage built by `linux/package.sh` with pinned tools, validated AppStream
metadata and no public tarball. A Flatpak manifest targets the Freedesktop 26.08
runtime with limited permissions for same-LAN sync and local notifications; it is
built and smoke-tested locally, while Flathub needs the Flutter engine artifacts
vendored as pinned offline sources. Release signing is a user-provided keystore
step; a debug-signed build is not a production release.

### Desktop window chrome

Android uses the system status bar and is already themed from Flutter. Linux is
different: GTK draws the window frame outside the Flutter canvas, and on Wayland
GTK3 gets server-side decorations only from compositors that expose the KDE
protocol; GNOME does not, and COSMIC differs. The runner therefore owns the
frame:

- GNOME-family desktops (GNOME, Zorin, Ubuntu, Budgie, Unity, Pantheon) get a
  `GtkHeaderBar`. It keeps native drag, double-click maximize, the window menu,
  tiling, accessibility and the user's `gtk-decoration-layout` button order.
- KDE, Cinnamon/Mint, XFCE and MATE are left to the window manager, which draws
  its own frame. If a compositor cannot provide server-side decorations, GTK
  falls back to a header bar and the same styling applies.
- `lib/core/window/window_chrome.dart` sends the resolved `SundialColors` and
  brightness over `app.sundial.Sundial/window` whenever the theme changes. The
  runner installs a `GtkCssProvider` at application priority so the bar uses
  `pageBg`, `border`, `text`, `surfaceHigh` and the danger tokens instead of the
  desktop palette. The same brightness sets
  `gtk-application-prefer-dark-theme`, which also fixes GTK-native dialogs.
- High-contrast themes are left untouched; the palette provider is cleared so
  the desktop accessibility theme keeps control.
- If the channel is unavailable (tests or a build without the runner handler),
  the Flutter side no-ops and GTK keeps its theme. Window chrome is cosmetic and
  never blocks startup.

This is a documented deviation: GymMane and Streak are mobile-first, and Streak's
`DesktopWindow` only toggles fullscreen. The selection and styling live in
`linux/runner/my_application.cc`.

### Linux shutdown and the GL teardown race

Flutter 3.50.1's Linux embedder lets `main()` return as soon as the GTK run loop
ends. The engine's raster thread can still be issuing GL calls at that point;
libc then runs the driver's exit handlers, including Mesa's
`util_queue_kill_threads`, underneath it. On Mesa 26.x this randomly segfaults
when the window closes. Core dumps from the release Flatpak show the main thread
in `__run_exit_handlers` → libgallium and the crashing thread still inside
`libgallium`. The fault is in Mesa's exit handler, not in an Impeller render
pass, so disabling Impeller would not fix it. It is tracked upstream as
flutter/flutter#132404 and flutter/flutter#189379.

`lib/app/exit_guard.dart` applies the mitigation measured in the upstream
report. On a Linux exit request it stops all tickers with `TickerMode`, waits
for `SchedulerBinding.endOfFrame`, then waits until `FrameTiming` reports the
last produced frame as rasterized before returning `AppExitResponse.exit`. The
wait shares a 1.1 s budget. An idle app exits immediately; a close while the
Aero background is animating can take about a second. Other platforms pass
through unchanged. The guard confirms the raster thread finished, not that the
GPU fence completed, so the upstream bug remains a residual risk when the
embedder triggers a frame during window teardown.

## 9. Roadmap and checklists

These are not promises with dates. They are the order of work.

### v0.1 Foundations (done)

- [x] Pure Dart domain model: spaces, entries, recurrence, shift patterns.
- [x] Recurrence engine with tests: daily, weekly, monthly, yearly, until, count.
- [x] Shift pattern engine with tests, including overnight shifts.
- [x] Drift schema: spaces, entries, completions, reminders, shift patterns,
      settings.
- [x] Seed Home and Work.
- [x] Today and Week screens.
- [x] Add, edit, soft-delete entries.
- [x] Per-occurrence completion for recurring entries.
- [x] Linux desktop build.
- [x] Android debug build.

### v0.1.5 Timezone, three spaces and flexible shifts (prerequisite) (done)

- [x] Replaced the wall-clock timed model with timezone-aware instants and an
      IANA timezone on entries and shift patterns.
- [x] Kept `LocalDate` for all-day items.
- [x] Added the Personal space and migrated the seed to Personal/Work/Home.
- [x] Replaced one-slot shift patterns with `shift_slots` and
      `shift_exceptions`.
- [x] Allowed multiple slots per day, overnight slots and cycle lengths beyond
      7.
- [x] Added migration tests and timezone/DST tests.
- [x] Updated the domain, schema, repository, providers and UI.

**Exit criteria met:** changing the viewer timezone shifts timed items and
leaves all-day dates alone; a 14-day shift cycle with per-day times and
exceptions expands correctly; all tests and both builds pass.

**Deviation from the references:** GymMane and Streak both use wall-clock
`DateTime` values for schedules and reminders. Neither has timezone-aware
recurrence, flexible shift cycles, multiple slots per day or shift exceptions.
Sundial implements those rules in `sundial_core` (`src/time.dart`, `src/entry.dart`,
`src/entry_expander.dart`, `src/shift_pattern.dart`) because the planner is the
product's core domain. The references remain the source for the app shell,
theme, settings, notifications and release work.

### v4 time finishing and session guard (2026-12-09)

**Deviation from the references:** neither GymMane nor Streak has a
finish-a-timer decision, a completed-undated surface, a runaway-timer warning or
a midnight pause. Sundial adds them because undated tasks are the dominant shape
here and a forgotten timer corrupted a real week's totals:

- `time.finish` takes `complete` and resolves an omitted value from
  `settings.finishBehavior` (`ask` never guesses: it returns `needsDecision`).
- The finish control opens the shared sheet pattern from the references; the
  choice can be remembered in the same setting.
- Completed undated work lands in a collapsible "Done today" section on Today,
  modelled on the reference habit rows, with its completion time, context and
  tracked minutes.
- `TimeSessionGuard` warns once when a session crosses
  `settings.runawayWarnHours` and optionally pauses every running session at the
  local day boundary.
- The entry detail shows `completedAt`, and a finish-completion can be reopened
  from the snackbar without deleting the tracked session.

These are planner-specific and stay out of the reference code paths; the sheet,
settings rows, notification service and sound controller are reused unchanged.

### v0.2 Daily use (done)

**Calendar and navigation**

- [x] Month and week calendar views, modelled on Streak.
- [x] Previous/next month and week, jump to today, selected-day detail.
- [x] Week start setting.
- [x] Keep the selected date stable while editing.

**Notifications and reminders**

- [x] Local notifications with `flutter_local_notifications` and `timezone`.
- [x] Android notification permission on 13+.
- [x] Exact alarms and Android 12+ permission behavior.
- [x] Reschedule pending reminders after reboot and timezone changes.
- [x] Multiple reminders per entry.
- [x] Reminder editor in the entry sheet.

**Shift-pattern editor**

- [x] Create, edit and delete patterns.
- [x] Cycle length, anchor date, timezone, one or more slots per day, overnight
      slots, date exceptions.
- [x] Preview the next N days.
- [x] Validate cycles and overlapping shifts.

**Tags**

- [x] `tags` and `entry_tags` tables, with migration and tests.
- [x] Create/edit/delete tags, assign them to entries, filter by tag.
- [x] Tags separate jobs inside Work and people/groups inside Personal.

**Settings**

- [x] Theme mode (system/light/dark).
- [x] Language (English/Spanish) and week start.
- [x] Work-hours visibility or work-space hiding.
- [x] Default reminder lead times.
- [x] Data/backup location and export entry point.
- [x] Sync and MCP switches, both off by default.
- [x] About screen with GPL-3.0 and upstream inspiration credit.

**Backup**

- [x] Versioned JSON export of all user data.
- [x] Import with validation, schema-version checks and a transactional write.
- [x] Preserve UUIDs, timestamps, timezones and soft deletes.
- [x] Round-trip test: export, clear, import, compare.

**Localization foundation**

- [x] ARB layer following GymMane and Streak.
- [x] English source, Spanish translation.
- [x] No new user-facing literals in widgets.

**Exit criteria:** the app can be used daily without a terminal; calendar and
reminders work; backup restores; all tests pass; Linux and Android debug builds
pass; the user confirms real-device daily use before v0.3.

**Shipped in v0.2:** Today, Week and Calendar tabs; month/week calendar with
per-space markers and shift bars; selected-day detail; week-start setting;
tags with links, manager, chips and a global filter; shift-pattern editor with
preview and overlap validation; multiple reminders per entry; Android channels,
permissions, exact/inexact fallback, boot receiver and a 90-day queue rebuilt on
start, resume and timezone change; theme, language, hiding Work, default
reminders, backup, sync/MCP switches and the About screen; versioned JSON
backup with a transactional import; English/Spanish ARB coverage. Tests cover
calendar navigation, week start, tag links, reminder arithmetic and DST,
backup round-trip and rejection, schema v1→v3 and v2→v3 migrations, and the
shift editor flow.

**Remaining v0.2 limitation:** real-device notification delivery, reboot,
battery optimization and timezone-change behavior need the user's Android
device checklist. The app rebuilds the queue on resume; a dedicated Android
`TIMEZONE_CHANGED` receiver is not implemented.

### v0.3 Home and maintenance (done)

- [x] `home_items` and `shopping_items` with migration and tests.
- [x] Add, edit and archive items; quantity, unit, location, reorder level.
- [x] Shopping/grocery list with check-off.
- [x] Low-stock and "to buy" views.
- [x] Read-only ICS import.
- [x] Interval-after-completion maintenance tasks.
- [x] Sleep window calculation.
- [x] Shift checklist.
- [x] Calendar provider OAuth: not built, because the documented ICS subset
      covers the v0.3 need. Revisit only if real files prove insufficient.

**Shipped in v0.3:** schema v4 with `home_item_records`,
`shopping_item_records`, `shift_checklist_item_records` and
`shift_checklist_completion_records`, plus `source`, `external_id`,
`read_only`, `last_completed_at` and `repeat_after_completion_days` on entries;
a v3→v4 migration tested against real rows; home inventory, shopping list and
low-stock-to-shopping flow; interval maintenance that advances from the actual
completion date; a configurable sleep window on Today; per-date shift
checklists in the pattern editor and day detail; and a local-only ICS importer
for multiple `VEVENT`s with `UID`, `SUMMARY`, `DESCRIPTION`, `DTSTART`,
`DTEND`, `DURATION`, `TZID`, UTC/floating times, all-day dates and an RRULE
subset (daily, weekly, monthly, yearly with `INTERVAL`, `COUNT`, `UNTIL` and
weekly `BYDAY`). Unsupported events are reported, not guessed.

**ICS limitations:** `EXDATE`, `RECURRENCE-ID`, ordinal `BYDAY` (for example
`1MO`), `BYSETPOS`, `BYHOUR`, `BYMINUTE`, events longer than 24 hours and
non-IANA `TZID`s are not supported; such events are counted as skipped. A
re-import deduplicates by UID, or by date/time/summary when UID is missing, but
does not update an event that changed in the source file.

**Deviation from the references:** neither GymMane nor Streak has home
inventory, ICS import, interval maintenance, a sleep window or shift checklists.
These are planner-specific domains and are implemented in `sundial_core`
(`src/sleep.dart`), the repository and the `home_inventory`, `import` and
`shifts` feature folders. The app shell, settings rows and localization still
follow the reference patterns.

### v0.4 Sync and MCP (done)

- [x] Username and PIN pairing.
- [x] mDNS discovery.
- [x] LAN query endpoint.
- [x] Automatic query when both paired devices are on the same LAN.
- [x] Read-only companion-app integration through a documented local export.
- [x] MCP read-only tools.
- [x] MCP write tools behind a setting.

**Shipped in v0.4:** schema v5 with `identity_records` and
`paired_device_records` (both excluded from backups); PBKDF2 PIN hashing;
self-signed pinned TLS; a six-digit, five-minute, five-attempt pairing session
bound to both certificate fingerprints with AES-GCM key wrapping; signed HTTP
queries with a five-minute clock window and a nonce replay cache; Bonsoir mDNS
advertisement and browsing with a manual address fallback; automatic refresh on
launch, resume, discovery and a five-minute timer; a Devices page with identity
setup, host/guest pairing and read-only snapshots; a local MCP endpoint with a
bearer token, JSON-RPC `initialize`/`tools/list`/`tools/call`, read tools and
gated write tools; and a read-only companion JSON export import.

**Limitations at v0.4:** the MCP endpoint was loopback-only and implemented the
core tools JSON-RPC surface, not SSE/streamable sessions; v0.9 supersedes that
surface. mDNS depends on the
platform daemon (Avahi on Linux, NSD on Android) and still needs the user's real
device check. Pairing sessions live in memory, so an app restart cancels them.
Snapshots are not persisted and are never merged into the local plan. The
export importer does not update a companion row that changed after the first
import. A ContentProvider client is not shipped because no companion app and
authority were specified.

**Deviation from the references:** neither GymMane nor Streak has LAN pairing,
mDNS query, MCP or a companion export import. Their only sync is a shared-folder
backup exchange. Sundial implements the v0.4 transport in `lib/features/sync` and
`lib/features/mcp` using standard TLS pinning, HMAC and PBKDF2 rather than a
new cryptographic protocol. The settings shell and page structure still follow
the reference projects.

### v0.5 Polish and release (done)

- [x] Search across entry titles and notes, tags and home items.
- [x] Home-screen widget on Android, with today's plan and the next shift.
- [x] Better empty, loading and error states on Today, Week, Calendar and
  search.
- [x] Accessibility: calendar and shift semantics, text scaling in the
  calendar, tooltips on icon actions and keyboard shortcuts for search and tab
  switching on desktop.
- [x] Complete English and Spanish ARB coverage, enforced by a test that rejects
  new user-facing literals in widgets.
- [x] Performance: count-limited recurrence now computes its ordinal in constant
  time, with a long-range regression test.
- [x] Release workflow: split-per-ABI APKs, a Linux bundle, checksums, a signed
  GitHub release and documented keystore secrets.

**Shipped in v0.5:** global search in `features/search`; an Android widget with
`home_widget`, a Kotlin `SundialTodayWidgetProvider` and a static layout; error
banners on the calendar and week; localized semantics for calendar days and
shifts; `Ctrl+F` and `Ctrl+1..3` shortcuts; ARB parity plus a literal-scanner
test; an O(1) recurrence ordinal; `.github/workflows/release.yml` and
`docs/release.md` for signing and distribution.

**Remaining v0.5 items:** real-device notification delivery, reboot, battery
optimization and timezone changes still need the user's Android checklist.
Everything shipped in v0.5 is tested and documented, but v1.0 has a wider scope.

### v0.6 Visual foundation and truth pass (done)

- [x] Bundle the reference font family and a real type scale.
- [x] Apply `SundialColors` through `context.mc` and add component themes.
- [x] Port the shared UI kit and the reference-style shell.
- [x] Sweep every shipped screen to use the kit.
- [x] Add shell/component smoke or golden tests.
- [x] Correct the reference map and screenshots.

**Shipped in v0.6:** Nunito and the `SundialType` scale; a hand-authored palette
with space, state, glass, nav and shadow tokens; component themes for app bar,
cards, sheets, dialogs, snack bars, navigation, buttons, inputs, chips, switches,
date and time pickers; the `lib/core/widgets` kit (`SoftCard`, `AppSheet`,
`SectionLabel`, `Pressable`, `TinySwitch`, `GlassSurface`, `AppEmptyState`,
`SundialNotice`, `FadeThrough`, `SundialPage`, `SundialNavBar`, `SundialSegmented`,
`SundialSearchField`); the dotted paper background; the floating shell; the screen
sweep; `test/visual_kit_test.dart`; and `docs/screenshots/`.

**Deviation from the references:** Sundial keeps GymMane's Nunito, warm palette,
round cards and settings rows, and Streak's floating nav, sheet motion and type
hierarchy. It does not copy GymMane's photo/dot background picker or Streak's
three selectable nav designs; those are product options Sundial does not ship. The
result is the adapted reference language, not a new visual identity.

### v0.7 Calendar, recurrence and shift completeness (done)

- [x] Day timeline with shift background blocks.
- [x] Multi-day entries and recurrence exceptions.
- [x] Tagged shifts and per-slot checklist keys.
- [x] Read-only ICS export, per-pattern sleep buffers and real-file ICS hardening.

**Shipped in v0.7:** a 24-hour Day mode in Calendar (shifts behind entries,
all-day chips, now line, per-shift checklists); multi-day all-day and timed
entries including overnight tails; `skipDates`, moved/time-changed occurrences,
ordinal weekdays, negative month days and `BYSETPOS`; an editor for end dates,
skip and only-this-occurrence; tagged shift patterns with a shift-aware global
filter; schema v6 with per-slot checklist keys and real v5 row migration;
per-pattern commute/wind-down sleep overrides; read-only ICS export; and ICS
import support for `EXDATE`, `RECURRENCE-ID`, Windows TZIDs, multi-day timed
events and update-on-reimport.

### v0.8 Data interchange, home tracking and privacy (done)

- [x] GymMane schedule import, automatic local backups and CSV.
- [x] Inventory adjustments, shopping grouping and a maintenance view.
- [x] Optional local PIN app lock.

**Shipped in v0.8:** schema v7 adds manual shopping order
(`shopping_item_records.position`) and a lightweight `home_purchase_records`
table, with a real v6-row migration. `features/import/gymmane_import.dart` reads
GymMane's `weeklyPlan` / `routines` / `trainAt`, writes read-only weekly blocks
to Personal, deduplicates by routine and weekday, and falls back to all-day
blocks when GymMane has no time. `features/backup/auto_backup_service.dart`
writes one JSON copy per day into the app support folder, rotates to the
configured count and leaves manual export as the canonical path. Backup import
now upgrades schemas 3 through 7 by treating missing lists and fields as empty
defaults; schema 1–2 are rejected. App-lock secrets are device-local and never
exported. `features/export/csv_interchange.dart` exports and imports entries,
shopping and inventory with quoting, dedupe and explicit reports. Shopping is
grouped by the linked item's category/location with clear-bought and manual
reorder; inventory has ±1 adjustment, the existing low-stock card and a
purchase-history sheet; maintenance has a due/upcoming page with one-tap
completion. `features/app_lock` adapts Streak's PIN pad to the Sundial kit and
reuses the PBKDF2 PIN primitive, with a 30-second resume grace and a 30-second
lockout after five misses.

- The `v1.0` product-polish branch removes the app lock from the product
  surface and deletes `features/app_lock` and its tests. Legacy databases that
  still hold the old settings rows keep working, and their salt/hash stay
  excluded from every backup. See [product-polish.md](product-polish.md).

**Limitations:** GymMane import accepts the JSON payload (`gymmane.json`) rather
than reading the backup zip directly, ignores GymMane's `planMoves` per-date
overrides, and uses a one-hour block because GymMane stores no duration.
Automatic backups run on app start/resume, so a device that never leaves a
foreground session may wait; manual export still exists. A forgotten app-lock
PIN has no recovery code: clearing app data is the only reset, and the lock is
therefore opt-in. CSV import deduplicates by title/date/start for entries and
by name for shopping/inventory; it does not merge changed rows.

**Deviation from the references:** Streak's lock includes biometrics and a
recovery code; Sundial ships only the local PIN, because the planner must stay
account-free and portable. GymMane has no import consumer for another app's
weekly plan, so the read-only adapter is planner-specific. The backup rotation
follows GymMane's `auto_backup.dart`, but writes a plain JSON document because
Sundial's backup is already canonical and readable.

### v0.9 MCP, LAN sync and notification reliability (done)

- [x] Full MCP tool set and streamable HTTP sessions.
- [x] Persistent read-only LAN snapshots and a richer query payload.
- [x] Work-hours visibility, quiet hours, custom reminder times and actions.

**Shipped in v0.9 (historical):** schema v8 adds `reminder_records.time_minute` and
`remote_snapshot_records`, with a real v7-row migration. The v0.9 MCP adapter
added range, search, get, shifts, inventory, tags, sleep, update, uncomplete,
delete and shopping tools, a session id and request-scoped SSE. That transport
was superseded by the 2026-11-29 hardening in section 5.5: strict lifecycle and
version headers, Origin/Host checks, rate limits, idempotency, 59 tools and JSON
responses. The LAN `snapshot` resource carries the compact summary plus spaces,
tags, the next week of entries and shifts, inventory and shopping; the client
stores the raw payload in `remote_snapshot_records`, restores it on start and
prunes rows for unpaired devices. Work hours hide Work tasks from aggregate
screens outside the window (deadlines stay visible, search still finds them);
quiet hours and work hours are applied to each notification's fire time in the
device zone. Reminders can use an absolute local time as well as an offset.
Android notifications carry snooze (10 minutes) and complete actions; the
payload carries the occurrence date so recurring completions are correct. The
queue is rebuilt on launch, every resume and after the zone is re-read; the
plugin's boot receiver restores scheduled alarms after a reboot.

**Why this is timezone-safe:** a timed occurrence is stored as an absolute UTC
instant plus its IANA template zone. The notification planner schedules the
absolute instant with `timezone`, so a later device-zone change does not move
an already-scheduled alarm. On resume the app re-reads the zone, reschedules
from the current plan, and the quiet/work windows are evaluated in the new
device zone when building the new queue. All-day reminders are counted from
09:00 on the all-day date in the device zone, which is why a date never shifts
but its reminder time can follow travel.


**Limitations:** MCP returns one JSON response per request; there are no
server-initiated messages, and `GET /mcp` is rejected. Sessions are in memory and
expire after an hour, so a restart requires a new `initialize`. The notification
action labels are English at the OS level, and action buttons are Android-only.
Work-hours hiding is an aggregate-screen rule; it does not remove Work from
search or from an opened entry. Quiet-hours suppression happens when the queue
is built; changing the window in Settings rebuilds it immediately, while a
reminder already scheduled before an external change can still fire until the
next launch/resume rebuild.

**Deviation from the references:** neither GymMane nor Streak implements MCP or
LAN query, so the tool and session surface is planner-specific and documented
in the MCP page and this file. Streak's notification actions informed the
snooze/complete shape, but Sundial keeps the action handler in the app so the same
repository rules apply as the UI.

### Journal (2026-12-08, reworked 2026-12-13)

A dated memory log that answers three questions: what did I do that I could
bring up in conversation, where did I leave something, and what patterns does my
own data show? A memory is one free-form text, a `LocalDate`, optional tags and
photos.
The journal editor is one auto-growing multi-line field plus a date, tag chips
and photos: a memory is written, not filed. The timeline has an inline quick
capture (Enter or the arrow saves today's memory immediately), month navigation,
text and tag filters, “on this day” from earlier years and a random-memory
prompt. Insights compute entry, active-day and photo counts, the most logged
tags, and weekday/month histograms. Global search includes memory text and tag
names.

Schema v18 added `journal_entry_records` and `journal_entry_tag_records`;
schema v21 collapsed the memory into `text`, dropped the space/amount fields
and added `journal_image_records`. The `journalEntry` and `journalEntryTag`
entities participate in the field-level replica, so tags follow the same
HLC/tombstone rules as the rest of the plan; v21 renamed no merge group, and
the sync store now ignores a merge group a peer build no longer carries so a
mixed-version mesh degrades instead of failing whole pages. Backup schema 21
carries memories, photos and tag links; a pre-v21 backup still imports by
folding title/body/place/amount into the text. MCP keeps the same eight
`journal.*` tools with `text` in place of title/body/place/amount; writes use
the same repository and the same write switch as the planner tools.

**Deviation from the references:** GymMane and Streak do not have a journal or
memory log. This is a genuinely new domain, so the data model follows Sundial's
existing date-only, tagged-row conventions rather than forcing a planner entry
or a free-form notes table into the calendar model. The UI reuses the shared
`SoftCard`, `SectionLabel`, `SundialPage`/pane and tag avatar kit.

### v1.0 finish line

Sundial is v1.0 when v0.1.5 through v0.9 are complete, every generalized scenario in
[completion-plan.md](completion-plan.md) passes, the visual layer follows the
references or documents a deviation, the real-device checklist passes, and
`flutter analyze`, both test suites, the format check and both platform builds
succeed. v0.9 is shipped; only the v1.0 device verification, accessibility
and release work remains.

**Device pass, 2026-11-26:** the Huawei MAR-LX3A run (Android 10 / API 29)
covered the interactive feature surface, including entries, shifts, jobs,
projects, homes, habits, tags, inventory, shopping, gadgets, search, stats,
calendar, imports/exports, backup/restore, Devices, MCP, settings, notification
delivery/actions and timezone travel. The remaining human-only checks (OEM
battery, lock screen, TalkBack, widget and release-signed build) are in
[device-checklist.md](device-checklist.md), with the evidence in
[device-run-2026-11-26.md](device-run-2026-11-26.md). Reboot rescheduling fails
on EMUI because `BOOT_COMPLETED` does not reach the plugin receiver; opening
Sundial rebuilds the queue without duplicates.

## 10. Contributing

Sundial is open source under GPL-3.0-only. Pull requests are welcome. Read
[CONTRIBUTING.md](../CONTRIBUTING.md) before starting. If you are a coding agent,
start from [AGENTS.md](../AGENTS.md), the self-contained project brief. Before
building anything, check [reference-map.md](reference-map.md) for the equivalent
GymMane or Streak implementation.

Two rules never bend:

1. No accounts, logins or remote user data.
2. No network in the core. LAN sync and MCP are opt-in and local.

Anything that keeps working in flight mode is fair game.

## 11. Decisions

These are settled. Do not reopen them without the user asking.

1. **Calendar:** a month/week calendar is a first-class screen, modelled on
   Streak.
2. **Spaces:** three defaults: Personal, Work and Home. Tags separate jobs and
   people/groups.
3. **Time:** timed entries and shifts are timezone-aware instants. All-day items
   remain date-only.
4. **Shifts:** any configuration expressible in a calendar: fixed, rotating,
   per-day times, multiple slots, overnight and date exceptions.
5. **Sync:** automatic when both paired devices are on the same LAN, with a
   manual refresh fallback. Opt-in master switch.
6. **Languages:** English source and Spanish first, following GymMane/Streak's
   ARB setup.
7. **Distribution:** GitHub Releases/Obtainium for Android and AppImage/Flathub
   for Linux. The Flatpak manifest is prepared and tested locally; Flathub needs
   an offline build with vendored Flutter artifacts. Public releases use integer
   versions; internal/nightly builds use decimal versions. User-provided signing
   keystore.
8. **License:** GPL-3.0-only with Section 7(b) attribution, same as the
   reference projects.
9. **Real-device testing:** the user has an Android device and tests reminders,
   notifications, reboot and timezone behavior.
10. **Application identity:** `app.sundial.Sundial` is the permanent Android
    application id, Linux GTK application id, desktop-entry name and icon
    namespace. It was migrated before the first public release; changing it
    later would create a separate installation lineage.

Remaining implementation choices: default week start, default reminder lead
times, exact home-inventory fields and the first MCP tool set. Decide, document
and keep moving.

## 12. Credits

GymMane and Streak by InlitX are the primary references for this project and the
reason the app follows its structure. They are GPL-3.0-only. If code is copied
or closely adapted, the license stays GPL-3.0-only and the attribution stays
visible. See [CREDITS.md](../CREDITS.md) and
[ADDITIONAL_TERMS.md](../ADDITIONAL_TERMS.md).

Built with Flutter, Drift, Riverpod and Material 3.

## 13. Product polish branch

`feat/product-polish` moves the app from the v0.9 foundation to the requested
product shape. See [product-polish.md](product-polish.md) for the full brief and
status. The important architecture additions are:

- Schema v9: `contexts` (jobs, homes, people/groups), `projects`, `habits`,
  `habit_completions` and `time_entries`. Entries gain context, project,
  priority and completion timestamp; shift patterns gain a context; shift
  checklist items gain a cycle-day scope; home and shopping rows gain a home
  context.
- Timing semantics are explicit: scheduled, clock-in, deadline and anytime.
  A deadline's effective priority is raised by its remaining time.
- The UI is responsive: a bottom navigation on phones and a configurable side
  rail on wide windows. The Plan page opens on a full-surface month calendar;
  collapsing it folds upward into the desktop week grid or the selected-day
  phone timeline, which keeps a seven-day strip for the selected week. A busy
  all-day list becomes a single row of quiet chips that scrolls horizontally:
  the ends fade while more is hidden, a drag or fling settles onto the nearest
  chip edge, and the row leaves the hour lane its height. Open items precede
  completed ones, which carry a check and a strike-through. The rail is a
  Sundial-specific surface: neither reference app has an all-day shelf, and the
  2026-12-07 design review chose the quiet chips and horizontal scroll over the
  earlier drum. The phone
  Week agenda opens on today, re-aligns as the week's rows load and yields to a
  manual scroll. The old fixed-width month sidebar and the phone list/timeline
  switch inside Plan are gone; Today still has its list/timeline switch.
- Settings are split into Appearance, Preferences, Data and backup, Online
  functionalities and About, with a search field and no app-lock surface. On
  desktop the same sections become a master-detail split: the menu and search
  stay in a left card while the selected panel renders beside it. Phones keep
  the list-to-subpage flow.
- Reports use a pure `ReportData` shape and a PDF/CSV writer, so the stats UI
  and the export path do not depend on Drift.
- The app lock is removed: its feature folder and tests are deleted, no settings
  row is shown, and legacy PIN rows are still stripped from backups.

### V2 product deltas

- The phone shell is a stage, not a column: a tab keeps its full height and
  scrolls behind the floating navigation shelf instead of ending on a hard line
  above it. The Aero shelf is frosted glass in its own right: `navSurfaceOpacity`
  keeps it translucent and the bar's `BackdropFilter` blurs the page running
  under it, so content stays visible through the shelf. Both visual styles use
  the glass shelf; performance mode keeps it solid and skips the blur. The
  stage publishes the shelf's clearance through the bottom `MediaQuery`
  padding, so Today, the space pages and Stats add it to their own scroll
  padding and Plan keeps its toolbar above the bar.
- The phone header is chrome floating over a full-height stage, mirroring
  GymMane's `_CollapsedBar` (`EdgeBlur(height: top + 64, sigma: 14)`) and
  Streak's shell. The shell is edge-to-edge at the top: the header owns the
  status-bar inset, so its blur starts at the physical top and page content
  scrolls under it. `EdgeBlur` in `lib/core/widgets/edge_blur.dart` runs the
  reference `assets/shaders/edge_fade.frag` through two shader-masked
  `BackdropFilter` layers (GymMane's original recipe, still used by Streak) and
  fades the resolved page colour (dots, OLED, custom) over the same band, so a
  card leaving the top dissolves instead of being cut on the header's bottom
  edge. Backends without shader filters (Skia on Linux/Android, widget tests)
  stack eight overlapping backdrop blurs whose cumulative radius ramps from
  full at the edge to zero, rather than hard-edged strips. Performance mode
  keeps the colour shade and skips the backdrop filters. The stage publishes
  the header height through the top `MediaQuery` padding, so Today, the space
  pages and Stats add it to their scroll padding and Plan keeps its toolbar
  below the header. The band ignores pointers, so scrolling and
  pull-to-refresh are unchanged. Streak's pages own their titles and scroll
  them away, and GymMane only shows its collapsed bar after a scroll; Sundial
  keeps the compact add/search/filter/settings header pinned and adopts the
  reference edge frost around it.
- Aero is a named, brightness-aware style pack, not only a palette: `SoftCard`,
  the nav bar, segmented controls, fields, switches, progress, calendar blocks
  and glass icon buttons gain the shared glass/gloss recipes. Aero also has its
  own Open Sans face, procedural sky/bokeh environment and original sundial
  mark. Selecting Aero selects the Aero interaction-sound pack but leaves sounds
  off. The contract and extension guide are in
  [aero-2.md](aero-2.md); the implementation is
  `lib/theme/sundial_style.dart`.
- Interaction sounds and alarm previews are optional and off by default. The
  interaction set is semantic: navigation, sheet open, back, selection, toggle
  on/off, task complete/reopen, checklist and shopping tick/untick, save,
  delete, timer start/pause/finish and error each have their own cue. Both the
  Aero and Soft packs ship original procedurally generated WAVs; Android plays
  them through a small `SoundPool` `MethodChannel` with preload. Linux tries
  `aplay` (ALSA) then `paplay` (PulseAudio/PipeWire), so sounds also work in the
  Flatpak sandbox, which ships only `paplay`; system sounds remain the fallback.
  Settings → Sound → Sound library previews every cue. Scheduled reminders use
  one Android notification channel per alarm sound.
- Overflow menus share `SundialMenuButton`/`SundialMenuAction` in
  `lib/core/widgets/sundial_menu.dart`: a context header, tinted icon tiles,
  grouped sections, disabled and checkable rows, and a danger treatment for
  destructive actions. Classic keeps the stock popup route; Aero uses a
  `MenuAnchor` panel with the chrome gradient, top gloss, cyan rim and tinted
  shadow. All ten list and export menus use it in both styles.
- Preferences expose a searchable IANA time-zone picker. The chosen zone is the
  planning zone for new timed entries; display still follows the device zone.
  Each row shows the zone's country flag (the primary country for multi-country
  zones), with a globe for country-less zones such as `UTC` and `Etc/*`.
- The launcher icon is the original sundial mark in two lighting sets: Azure
  Noon (bright azure daylight, glass dial, gold sun) and Midnight Meridian
  (deep navy sky, luminous moon, stars and orbit rings). Android ships both as
  activity aliases (`.AzureNoonIcon`, `.MidnightMeridianIcon`) and Settings →
  Appearance → App icon switches them through the `sundial/app_icon`
  `MethodChannel`; `main()` re-applies the stored choice on launch. The in-app
  shell logo follows the same device-local choice. The choice is never synced
  and `BackupService` strips it from exports. Linux ships both hicolor sets in
  `assets/icons/linux` (`app.sundial.Sundial.png` for Azure Noon and
  `app.sundial.Sundial.midnight.png` for Midnight Meridian) and writes the
  selected set to `$XDG_DATA_HOME/icons/hicolor` (default
  `~/.local/share/icons/hicolor`) under the desktop entry's unchanged
  `Icon=app.sundial.Sundial` name. The desktop shell may need a logout/login to
  repaint it; the settings row states that. The design record and export
  pipeline are in `branding/README.md`;
  `tool/generate_icons.py` is the reproducible generator.
- The entry editor derives the task shape from clearable start/end fields:
  both = scheduled, start only = clock-in, end only = deadline, neither =
  anytime. The repeat control opens a Streak-style sheet with interval,
  weekday chips, monthly day or nth weekday, end conditions and
  repeat-after-completion.
- Clocking out pauses a clock-in task. Sessions are accumulated per entry, so
  the same task can be resumed on a later day; `finishTracked` is the explicit
  end-time path.
- `showAppSheet` is a bottom sheet below 900 logical pixels and a blurred
  floating dialog above it. The shared `SundialSelectField`/`showSundialSelectSheet`
  replace stock dropdowns in the entry, shift, project and category forms.
- Rendered evidence lives in [screenshots/](screenshots/): the current Aero
  captures (`v2-aero-today-dark.png`, `v2-aero-plan-desktop.png`,
  `v2-aero-settings-mobile.png`, `v2-aero-appearance-mobile.png`), the
  Classic/Aero menu captures (`v2-context-menu-mobile.png`,
  `v2-aero-context-menu-mobile.png`), the sync log
  (`v2-sync-debug-mobile.png`), the tag filter (`v2-tag-filter-mobile.png`),
  the entry editor tag chips (`v2-entry-editor-tags-mobile.png`), responsive
  navigation (`nav-responsive-360-430.png`) and the Home feature set
  (`v1.6-home-*.png`).

### Compliance v2 (2026-11-13)

`feat/compliance-v2` keeps the product-polish architecture and repairs the
paths the audit found unsafe. The row-by-row status is in
[compliance-matrix.md](compliance-matrix.md).

- **Entry lifecycle.** Editing reads the existing `startMinute`/`endMinute`
  instead of defaulting them, and saves through `Entry.copyWith`, so scheduled,
  clock-in, deadline and anytime shapes, provenance, completion and maintenance
  fields survive. Add-from-unit passes `initialSpaceId`/`initialUnitId`.
- **Read-only imports.** The editor opens a read-only sheet, task cards hide
  completion/clock controls, and the repository/database reject edits, status
  changes, occurrence completion and deletion. ICS re-import has an explicit
  `saveImportedEntry` path.
- **One completion path.** `PlannerRepository.setCompletion` stops a running
  session, scopes a recurring completion to its occurrence, advances a
  maintenance date from the completion day, or marks a one-off task done.
- **Schema repair.** Schema v10 rebuilds the draft `context_records` and
  `time_entry_records` so the legacy `kind`/`updated_at` columns stop blocking
  inserts. Legacy non-Work shift patterns are moved to Work, and draft gadgets
  become Home maintenance entries (the draft table is then dropped). Schema v11
  adds the habit weekday schedule, and schema v12 adds the gadget icon.
- **Backup and delete-all.** Schema 12 is accepted, schema 3–12 are upgraded,
  sticker media is embedded as base64, written before the database commit and
  pruned when the restored plan no longer references it, restore is tested over
  a populated database, and delete-all clears the plan atomically, then media
  and automatic backups, reporting a partial wipe instead of claiming success.
- **Network boundaries.** The LAN server binds a private IPv4 address (loopback
  if none exists), rejects non-private remote addresses, and its unauthenticated
  info endpoint no longer returns username, device ID or device name. mDNS no
  longer advertises the username or device ID; it advertises the pinned
  certificate fingerprint and the user-chosen device name, and peers are matched
  by fingerprint after an address change. MCP detects token/certificate/port
  changes and rebinds; stop clears sessions.
- **UI and data scoping.** The desktop side rail owns the persistent search
  field and filter badge; settings search indexes individual rows and scrolls to
  the match; Plan uses the 1024 px week-grid breakpoint and the all-day row
  shares the time gutter. Per-day checklists reload when their date/slot changes
  and cycle shrinking clamps stale indexes. Context/project deletion detaches
  tasks and hides owned shifts, habits, projects and household rows. Shopping
  keeps its home and clear-bought is scoped; low-stock lines keep their home.
  Weekly habit streaks count the current qualifying week and consecutive
  previous weeks; habits carry a weekday schedule and a 12-week history.
  Editing a recurring occurrence writes an override instead of the series.
- **Plan week-grid interactions.** Dragging an entry moves a full-size,
  15-minute-snapped preview across days while the source stays as a faint
  placeholder; the moved block is held until the repository update lands.
  Touch and pen hold before dragging, trackpad pans scroll without creating a
  slot, and the bottom edge resizes with live height and time feedback.
- **Backup and recovery details.** Delete-all removes purchase rows before their
  shopping lines (the foreign-key order), imports validate enum names,
  timezones and recurrence JSON before writing, and a restore only removes media
  the replaced plan actually referenced.
- **Stats.** Tracked sessions resolve their entries even when the entry is
  outside the selected occurrence range, so the tracked-time total and the
  per-space/project breakdowns reconcile. A shift-hours card reports scheduled
  shift time separately from tracked time.
- **Date format and OLED.** Full dates, month/year, calendar headers and report
  ranges use the preference; OLED forces a dark palette so light text is not
  painted on black.
- **Corner radii.** `lib/theme/app_radii.dart` is the single scale for the whole
  app: 4 marker, 6 square marks, 10 xs, 14 sm, 18 md, 24 lg, 30 xl, 34 xxl and a
  pill value, plus an icon ratio of 0.24 of the tile for avatars and the About
  mark. The ratios come from the app icon, so rounding reads the same on a
  74 px tile as on a card. Cards, sheets, dialogs, menus, snack bars and the
  navigation bar use `RoundedSuperellipseBorder`, keeping the icon's continuous
  curvature instead of a circular arc. Component shapes are set once in
  `app_theme.dart`; screens consume tokens instead of raw numbers. The shared
  widget tests exercise the same radii, and the current Aero captures show them
  in place.

## Pre-distribution audit (2026-11-26)

A full code and device pass closed the defects reachable from normal use; the
interactive evidence is in `docs/device-run-2026-11-26.md`.

- **Global tag filter.** `openEntriesProvider` now applies the same filter as
  the entry and shift providers, so Today, spaces, Stats and search results do
  not keep showing untagged open tasks after a tag is selected.
- **ICS import.** Android turns allowed extensions into Intent MIME filters;
  `ics` did not map to `text/calendar` on API 29, so the picker greyed the file
  out. The Android branch passes the real MIME type, while the other platforms
  keep the extension filter.
- **Tracked time.** Stats now watches `time_entry_records` instead of reading a
  cached future, so a clock-in/out session appears without restarting the app.
- **UTC entries.** `isKnownTimeZone('UTC')` is true again (the data exposes the
  zone as `Etc/UTC`), so a backup containing an ICS `Z` time no longer fails
  validation. Manual backup and ICS filenames use the local date, matching the
  automatic backup name.
- **Device-local settings on restore.** The importer keeps the target's LAN
  port, sync dataset id and launcher icon. They are excluded from the payload
  but belong to the install, so a restore no longer resets them.
- **Reminders, entries, sync and home fixes.** Overnight shifts, deadline
  reminder bases, multi-day reminder duplicates, occurrence-aware notification
  taps, completion rescheduling, recurring list completion, scoped occurrence
  edits, backup pre-write validation, stale-peer busy flags, LAN port
  persistence, delete-all notification cleanup, purchase-history repair,
  recurrence JSON failures, drag durations, habit delete confirmation, media-id
  preservation and multi-day stats each have regression tests.

The gate is 471 app tests and 115 core tests, with a clean analyzer, a clean
format check over 268 files, and both debug builds passing. One manual backup
export produced a 0-byte file while the app reported success; two later exports
were correct. `file_picker` can report SAF success without a writable stream,
so verify the exported size before relying on a backup.

Still open: the user's real-device Aero visual and blur-performance pass
(`docs/device-checklist.md`), timezone-aware Plan drags for entries stored in
another zone, and the remaining device checklist items.
