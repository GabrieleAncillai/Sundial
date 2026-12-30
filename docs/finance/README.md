# Finance module — draft spec

> **Status: approved 2026-12-13; P1 in progress.** The wireframes are signed off;
> decisions D1 (8th tab), D2 (PaddleOCR PP-OCRv6 with ONNX Runtime), D3 (post late once)
> and the P1 → P2 → P3 order are confirmed. Every screen below maps to an `F-xx` frame.

Sundial has no finance tracker today; `AGENTS.md` §3 lists one as a non-goal. This
module supersedes that line for the accounts/ledger/recurring scope and keeps the
app's constraints: offline core, no accounts, no cloud, optional network.

## 1. What the module is for

Four jobs, in the user's words:

1. Configure bank accounts with ease.
2. Configure recurring payments in and out (salary, bills) with **fixed or variable
   amounts**, posted **automatically or manually**, including a payment *window*
   (e.g. condominium: due day 1, pay by day 11, amount changes every month).
3. Register spending by photographing an invoice.
4. See each account in its own currency **and** in a preferred display currency, at
   today's rate and at the rate of the day the money moved.

## 2. Decisions to confirm before implementation

| # | Decision | Recommendation |
|---|---|---|
| D1 | Where Finance lives in the shell | New top-level destination (8th), icon-only nav on phones (already the case below 60 dp per slot) |
| D2 | Invoice OCR | **Chosen:** PaddleOCR PP-OCRv6 small on ONNX Runtime + OpenCV, bundled in the APK and fully offline (no ML Kit or Play Services). See §3 and §7 |
| D3 | Auto-post catch-up | If the app opens after an auto template's date passed, post once with the scheduled date and flag it `postedLate`. Never backfill more than one occurrence |
| D4 | Credit cards | An account of kind `card` with a negative balance; the cut/due dates are a recurring obligation, not a separate statement model |
| D5 | Display currency | One global display currency, default USD, changeable in settings; per-account override is out of v1 |
| D6 | Visibility | Finance is a normal tab (not behind the online switch). Only FX rates are gated by *Online functionalities*, and that sub-switch is **off by default** |
| D7 | Existing data | Offer a one-time "convert to finance" action for `Pago de condominio`, `Pago de Internet Datalink` and the `Bank` credit-card project. Never automatic |

**Confirmed 2026-12-13:** D1 (8th tab), D3 (post late once), build order P1 → P2 → P3.
**Resolved 2026-12-30:** D2 — ML Kit was removed and replaced with PaddleOCR
PP-OCRv6 on ONNX Runtime; the other rows are recommendations to confirm at the
wireframe verdict.

## 3. Findings that shape the design

**Frankfurter v1 is deprecated and does not know COP.** `GET /v1/latest?base=USD&symbols=COP`
returns `{"message":"not found"}`; v1 only carries the 30 ECB currencies. The v1
response now sends `deprecation: … / link: <https://api.frankfurter.dev/v2/rates>; rel="successor-version"`.

**Frankfurter v2 covers 219 currencies, keyless, with history back to 1948.** Verified
today against the live API:

| Check | Result |
|---|---|
| `GET /v2/rate/USD/COP` | `[{"date":"2026-12-13","base":"USD","quote":"COP","rate":3507.56}]` |
| `GET /v2/rate/COP/USD` | `0.0002851` (inverse works) |
| `GET /v2/rate/USD/COP?date=2025-01-02` | `4414.16` |
| `GET /v2/rates?base=USD&quotes=COP&from=2025-01-01&to=2025-01-10` | daily rows |
| `GET /v2/currency/COP` | Colombian Peso, provider `BANREP`, coverage starts `1998-07-07` |
| `GET /v2/rate/XYZ/USD` | `422 {"status":422,"message":"invalid currency: XYZ"}` |
| `GET /v2/rate/USD/USD` | `1.0` |

The provider blends 132 central banks; caching is explicitly allowed, and the docs say
audit records should store the rate, its date and the provider output. Timeouts and
`5xx` are the only failure modes that need UI; `422` means "unsupported pair", which
needs a manual override rather than a retry.

**PaddleOCR PP-OCRv6 is the chosen engine, run entirely on device.** The app
bundles the PP-OCRv6 small detection and recognition ONNX models (≈30 MB) and
runs them through ONNX Runtime 1.21.1 with OpenCV 4.13.0 for detection
post-processing and polygonal crops. PaddleOCR, ONNX Runtime and OpenCV are
Apache-2.0/MIT free software; the Kotlin engine is vendored from PaddleOCR's
Android SDK. No ML Kit, Play Services or analytics SDK is linked, so there is
no telemetry endpoint to strip. Model provenance and hashes live in
`third_party/ppocr-sdk/`.

**Tesseract was the zero-Google alternative, and is rejected on quality.**
`tesseract_ocr` (Tesseract4Android, Apache-2.0) has no analytics SDK at all,
but it reads photographed thermal receipts noticeably worse. On 19 public SROIE
receipts, processed through the same pipeline, PP-OCRv6 small reached 93.9 %
token recall versus 74–76 % for Tesseract 5.5.4 with `tessdata_best`.
Tesseract stays documented only as a fallback if model size ever outweighs
accuracy. Method and results: [ocr-benchmark.md](ocr-benchmark.md).

**There is no OCR path on Linux.** PaddleOCR is not shipped on desktop; capture degrades
to "photo + type the amount". OCR output is never trusted enough to save without review.

**No reference implementation exists.** GymMane and Streak have no money domain, so
this is a documented deviation under `AGENTS.md` §2. The shell, cards, sheets, selectors,
ARB setup, Drift migrations, backup and sync still follow their patterns.

## 4. Domain model

Money is stored as **integer minor units** plus an ISO-4217 code. No `double` touches an
amount. Conversion uses scaled integer math and rounds half away from zero once, at the
end.

### 4.1 `finance_accounts`

`id`, `name`, `kind` (`bank` · `cash` · `savings` · `card` · `other`), `currency`,
`opening_balance_minor`, `opening_date` (`LocalDate`), `institution`, `icon`, `color`,
`position`, `notes`, `archived_at`, `created_at`, `updated_at`, `deleted_at`.

- Balance is **derived**: `opening_balance_minor + Σ in − Σ out`, never a stored column,
  so no code path can drift it.
- A `card` account normally carries a negative balance. No credit limit in v1.

### 4.2 `finance_categories`

`id`, `name`, `direction` (`in` · `out`), `icon`, `color`, `position`, `archived_at`,
timestamps. Seeded with a small default set (Salary, Housing, Utilities, Food, Transport,
Health, Subscriptions, Other). Categories are for the ledger and future reports, not
budgets.

### 4.3 `finance_recurring`

`id`, `name`, `direction` (`in` · `out`), `account_id`, `amount_mode` (`fixed` ·
`variable`), `fixed_amount_minor`, `category_id`, `payee`, `recurrence` (JSON: the
existing `RecurrenceRule`), `window_mode` (`none` · `dayOfMonth` · `daysAfter`),
`pay_by_day` / `window_days`, `posting` (`auto` · `manual`), `reminder_offsets`,
`start_date`, `active`, `notes`, timestamps, soft delete.

Rules:

- `posting = auto` requires `amount_mode = fixed`. A variable amount cannot be posted
  without a human number.
- `window_mode = dayOfMonth`: occurrence is due on its scheduled day; the window closes
  on `pay_by_day` of the same month. `pay_by_day` clamps to the month length. This is the
  literal "day 1 → 11" case and avoids off-by-one arithmetic; the editor previews
  `Opens 1 Dec · due 11 Dec`.
- `window_mode = daysAfter`: closes `window_days - 1` days after the occurrence
  (1 = same day). `none` is a single-day obligation.
- Recurrence reuses `RecurrenceRule`: monthly day clamp (31 → 30/28), nth weekday,
  negative month days, weekly, yearly, `until` / `count`.
- Editing a template never rewrites past occurrences.

### 4.4 `finance_occurrences`

`id`, `recurring_id`, `occurrence_date`, `due_date`, `window_end`, `status` (`upcoming` ·
`paid` · `skipped` · `auto_posted`), `amount_minor`, `paid_at`, `transaction_id`, `note`,
timestamps.

- Unique `(recurring_id, occurrence_date)`. Materialized lazily for a 120-day horizon on
  open, resume and settings change — no background service is required, matching how
  reminders already work.
- Paying writes the transaction **and** flips the occurrence in one repository
  transaction; undoing the payment removes the transaction and reopens the occurrence.

### 4.5 `finance_transactions`

`id`, `account_id`, `date` (`LocalDate`), `direction` (`in` · `out`), `amount_minor`,
`currency`, `category_id`, `payee`, `notes`, `recurring_id`, `occurrence_date`,
`transfer_group_id`, `attachment_media_id`, `fx_rate` (decimal text), `fx_rate_date`,
`fx_source` (`frankfurter` · `manual`), `fx_converted_minor`, `fx_display_currency`,
`created_at`, `updated_at`, `deleted_at`.

- Unique `(recurring_id, occurrence_date)` for posted rows — the idempotency key for
  auto-posting.
- A transfer is two rows sharing `transfer_group_id`, one per account. Cross-currency
  transfers carry both native amounts and the rate used.
- `fx_*` is an **immutable snapshot** taken when the row is saved with FX enabled: the
  historical equivalent can never change because a provider revised its series.

## 5. Money rules

| Rule | Behaviour |
|---|---|
| Parse | Locale-aware: `1.284.000,50` (es-CO) and `1,284,000.50` (en-US) both accepted; the field shows the parsed number under the input |
| Store | `int` minor units + ISO code; exponent table (JPY 0, USD/COP 2, KWD 3) |
| Convert | `round(amount_minor × rate)` in integer math, half away from zero |
| Format | `intl` `NumberFormat.currency`, explicit symbol, no compacting inside a ledger row |
| Transfers | Same-currency: one amount. Cross-currency: both native amounts + rate; the difference is recorded as FX gain/loss, never hidden |
| Negative | A card's balance is negative; "owed" copy replaces "balance" for `card` |
| Privacy | A "hide balances" setting blurs every amount until tapped; survives the session, not persisted as visible |

## 6. Exchange rates

### 6.1 Provider

`https://api.frankfurter.dev/v2` — keyless, 219 currencies, daily history, commercial use
allowed, caching encouraged.

- Pair: `GET /v2/rate/{base}/{quote}`; historical: `?date=YYYY-MM-DD`.
- `base == quote` resolves to 1 without a request.
- Response is an **array**; an empty array means "no data that day" → walk back up to 7
  days before giving up.
- `422`/`404` mark the pair unsupported and fall back to a manual rate.
- Timeout 8 s, one retry, no request while offline, no request without the switch.

### 6.2 Cache

Table `fx_rates`: `base`, `quote`, `rate_date_key`, `rate_text`, `source` (`frankfurter` ·
`manual`), `provider`, `fetched_at`. Primary key `(base, quote, rate_date_key)`.

- Rates are fetched **on demand for the pairs actually in use** (each account currency ↔
  the display currency), never a bulk download of the 219-currency catalogue.
- A dated row is kept forever. Today's row is refreshed at most once every 6 h, and only
  while the app is open — there is no background polling and no scheduled sync.
- When the provider has nothing for a date (weekend, holiday, early morning), walk back up
  to 7 days and store the date actually used, so the UI can always name the real date.
- A `manual` row beats a provider row for the same pair and date. Refreshing never
  overwrites a manual rate.
- **Offline:** the last cached rate for the pair is used, always labelled with its date.
  Freshness bands: `< 36 h` normal; `36 h – 7 d` dimmed with "as of"; older than that a
  warning chip carrying the date. No rate at all renders `—` plus "Add a rate" — never a
  guessed number, and never a blocked screen.
- Each pair therefore needs **one successful fetch at some point**, or a manual rate. After
  that, every screen works offline indefinitely.
- The cache is **device-local**: excluded from backup and sync, because it is reproducible
  and a months-old restored rate would masquerade as current. Transaction snapshots (§6.4)
  do travel with the data.
- No backfill: a transaction saved offline keeps `fx_rate = null` even after the rate
  becomes available. A snapshot written late was not the rate the user saw, so the detail
  screen labels it as a lookup instead. See §6.4.

### 6.3 What leaves the device

Only `GET /v2/rate/USD/COP?date=2025-01-02`-shaped requests: currency codes and a date.
No amounts, no account names, no identifiers. This is stated in the settings row.

### 6.4 Display

- Hub and account header: native balance (large) + display-currency line with the rate and
  its date. The freshness bands from §6.2 decide whether that line is plain, dimmed or a
  warning.
- Ledger rows: converted amount under the native one. A row with a snapshot uses its own
  rate and date; a row without one (saved offline) is converted from the cached rate for
  that date and labelled "looked up", not "saved with the entry".
- Transaction detail (F-09) shows one of three states: **snapshot** ("rate 4,414.16 on
  2 Jan 2025, saved with the entry", immutable), **lookup** ("rate for that date, looked
  up later"), or **unavailable** ("—", with the reason).
- The switch lives in **Settings → Online functionalities → Exchange rates** (off by
  default) and, when off, every secondary line disappears without leaving a gap.

## 7. Invoice capture

Flow: **camera → on-device OCR → editable review → save**. No upload, no LLM.

- Android: `image_picker` (camera intent) + the in-app PaddleOCR PP-OCRv6 small
  engine. The PP-OCRv6 detection (9.9 MB) and recognition (21.2 MB) ONNX models,
  the vendored Kotlin engine and the ONNX Runtime/OpenCV native libraries all
  ship in the APK; there is no download step and the call works offline. The
  Dart service talks to `MainActivity` over the `sundial/receipt_ocr` channel
  behind a platform guard so Linux still builds.
- Telemetry: none. ML Kit and its `com.google.android.datatransport` dependency
  are gone from the dependency graph; `image_picker_android`'s disabled Play
  Services metadata service is removed from the merged manifest. The OCR stack
  adds no analytics SDK or network call of its own.
- Preprocessing runs with the existing `image` package: grayscale, contrast/threshold,
  deskew from the dominant edge angle, downscale to ≤ 2000 px. Raw phone photos read
  badly; this step is where most of the accuracy comes from.
- Linux and any failure: pick a file, attach it, type the fields. The transaction is
  identical; only the prefilling differs.
- Acceptance gate: 20 real receipts (es-CO and en-US, photographed not scanned) — the
  total is prefilled correctly in ≥ 80 % of them and the date in ≥ 80 %, with every miss
  recoverable in the review screen.
- Parser (`packages/sundial_core`, pure Dart, unit-tested):
  - **Total** — numbers near `total`, `total a pagar`, `importe`, `amount`, `suma`,
    `valor`; fall back to the largest currency-shaped number on the page.
  - **Date** — `dd/mm/yyyy`, `dd-mm-yy`, `yyyy-mm-dd`, `12 dic 2026`, with the receipt's
    own locale hints.
  - **Merchant** — first meaningful header line.
  - **Currency** — `COP`, `USD`, `$`, `€`, `£`; a bare `$` resolves to the account
    currency and is flagged as ambiguous.
  - Every field carries a confidence dot; nothing is saved without a tap.
- Receipts: re-encoded to ≤ 2048 px JPEG (≤ 6 MB before re-encode), stored in the existing
  content-addressed media store. The v1 media store only accepts PNG for stickers; the
  receipt path extends it to JPEG with a mime whitelist, and the sync endpoint keeps its
  size caps.

## 8. Screens

| Code | Screen | Purpose |
|---|---|---|
| F-01 | Finance hub | Balances in native + display currency, month in/out, upcoming obligations |
| F-02 | Account detail | Ledger with running balance, converted column, filters |
| F-03 | Account editor | Name, kind, currency, opening balance, institution, colour/icon |
| F-04 | Recurring list | Outgoing/incoming templates, windows, posting mode, next occurrence |
| F-05 | Recurring editor | Cadence, window, fixed/variable amount, auto/manual, reminders |
| F-06 | Record payment | Amount prefilled from last occurrence, date, account, receipt, FX preview |
| F-07 | Capture | Camera with invoice guides |
| F-08 | Capture review | Extracted fields with confidence, link to a recurring payment |
| F-08b | Capture review (failure) | No total found: photo kept, fields editable, save disabled |
| F-09 | Transaction detail | Snapshot FX line, receipt, linked template, edit/delete |
| F-10 | Settings → Finance | Display currency, FX switch, provider status, manual rates, privacy |
| F-11 | Today integration | Obligations due, mark-paid, auto-posted rows |
| F-12 | Desktop hub | Side rail, dense two-column money view |

Behaviour that the frames must show:

- **F-01** — secondary currency line under each balance with `rate 3,507.56 · 13 Dec`;
  a stale rate dims the line and adds a dot. A card account reads "owed" and negative.
- **F-04** — a manual variable template shows the last amount as a hint, never as the
  amount due. Auto templates are only offered for fixed amounts.
- **F-05** — the window preview renders real dates for the next three occurrences, which
  is where clamping is proven (e.g. February).
- **F-06** — paying outside the window is allowed with a warning, never blocked; the
  occurrence is marked paid and the transaction carries the payment date.
- **F-08** — the failure state is designed, not an afterthought: "couldn't read a total"
  keeps the photo and the fields the parser did find.
- **F-09** — the historical line reads `≈ USD 56.64 · rate 4,414.16 on 2 Jan 2025` and is
  immutable.
- **F-11** — obligations appear in Today with the same card language; auto-posted rows are
  informational, not tasks to complete.

## 9. Planner integration

- **Today**: a `Finance` section after the task groups, one row per obligation inside its
  window plus anything overdue; `Mark paid` opens F-06. Auto-posted rows appear struck
  through with the posting date.
- **Plan/calendar**: not in v1. Obligations already surface in Today; calendar markers
  are a follow-up.
- **Reminders**: reuse `NotificationService`/`ReminderPlanner` with the occurrence window
  (`7 days before end`, `on end`, custom). Notification ids derive from
  `recurringId + occurrenceDate`, so rescheduling is idempotent.

## 10. Settings and gating

| Location | Row |
|---|---|
| Online functionalities | **Exchange rates** master switch, off by default; provider name, last refresh, "Refresh now", "Clear cached rates", "Manual rates" |
| Appearance/Preferences | unchanged |
| Data and backup | Finance CSV export, receipt storage size, "delete all finance data" |
| Finance (new section, offline) | Display currency, hide balances, default account, categories |

## 11. Storage, backup, sync, media

- Drift schema **v21 → v22**: six new tables + indexes; migration test with real rows,
  including a v21 database that already has entries/journal data.
- Backup schema **21 → 22**: accounts, categories, recurring, occurrences, transactions.
  `fx_rates` is excluded (cache). Media ids travel; bytes follow the existing media path.
- Sync: new entity groups `financeAccount`, `financeCategory`, `financeRecurring`,
  `financeOccurrence`, `financeTransaction` with field-level LWW. Occurrence uniqueness is
  the pair `(recurringId, occurrenceDate)`, so two devices converge on the same row.
- Receipts: existing content-addressed media sync; JPEG added to the mime whitelist.
  Receipt bytes are registered in the media cache on capture (`cacheMediaBytes`), the
  media step carries `financeTransaction.attachment_media_id`, backup/restore carries
  PNG and JPEG cache entries, and delete-all finance removes the referenced receipt
  cache entries. As shipped 2026-12-14.
- Delete-all must clear finance tables, media cache entries and rate cache.

## 12. MCP tools

Reads: `finance.accounts`, `finance.account.balance`, `finance.transactions`,
`finance.recurring`, `finance.obligations`, `finance.rates`.
Writes (behind `mcpWritesEnabled`): `finance.account.save`, `finance.transaction.create`,
`finance.transaction.delete`, `finance.recurring.save`, `finance.obligation.pay`,
`finance.obligation.skip`.
All go through `PlannerRepository`, never SQL.

## 13. Quality gates

- **Core (pure Dart)**: recurrence + window expansion across month ends, leap years and
  February clamping; money parse/format per locale; FX conversion, inverse, rounding and
  scaling; receipt parser on fixture texts (es-CO, en-US); transfer balancing.
- **Database**: v21 → v22 migration with rows; unique constraints; auto-post idempotency
  (double run posts once); occurrence pay/undo atomicity.
- **Widget**: hub with FX on/off, account ledger, recurring editor preview, record payment,
  capture review with a fake analyzer, Today card.
- **Sync/backup/MCP**: finance round-trips and gated writes; backup import on an older
  schema; MCP schema tests.
- **Builds**: `flutter analyze`, app + core suites, Linux debug, Android debug. Real-device
  pass for capture and notifications.
- **Docs**: `docs/full-docs.md` deviation entry (finance was a non-goal), `docs/progress.md`,
  `README.md`, this spec updated to as-shipped.

## 14. Phases

| Phase | Scope | Exit |
|---|---|---|
| P1 | Accounts, categories, ledger, transfers, recurring + occurrences, Today card, backup/sync/migrations | Offline module usable daily on both targets, tests green |
| P2 | Frankfurter v2, display currency, historical snapshots, settings gating, manual rates | Balance and transaction conversions verified against the live API |
| P3 | Camera capture, PaddleOCR PP-OCRv6 on device, receipt media, review flow | Android capture works offline within the §7 accuracy gate; Linux fallback documented |
| P4 | CSV export, monthly summary, MCP tool surface | Tools answered by the same repository |

As shipped (2026-12-14): P1, P2 and P4 are implemented and covered by the app
suite; P3 is implemented and passed the on-device capture/save/telemetry smoke
(`docs/device-run-2026-12-14.md`). On 2026-12-30 the ML Kit dependency was
removed and replaced with the in-app PaddleOCR PP-OCRv6 engine; the Dart
channel and build tests cover the new bridge, and the 20-real-receipt accuracy
gate is the one remaining certification item pending the user's photographed
receipts and an on-device OCR smoke on the new engine.

## 15. Migration of current data

The user already tracks `Pago de condominio` (1→11, monthly), `Pago de Internet Datalink`
(5→10, monthly) and a `Bank` credit-card project. On first open, Finance offers (never
forces) a conversion: pick the entry, account and amount mode, and the module creates the
template and archives the entry with a link. Reminders move to the template.

## 16. Not in v1

Budgets and envelopes, bank API/OFX import, shared accounts, crypto holdings, statements
per cut cycle, forecasting, multi-currency account revaluation (FX gain/loss reports),
charts beyond the month summary, calendar markers.

## 17. Open questions

1. Nav placement (D1) and whether 8 destinations is acceptable on a 360 dp phone.
2. OCR dependency approval (D2).
3. Auto-post catch-up semantics (D3).
4. Whether P1 ships before FX and capture, or all three are one release.
5. Seeded account names/currencies to use in the first-run example (the wireframes use
   Banco Atlántida · COP, Wise · USD, Efectivo · COP).

## 18. v2 decisions (2026-12-14)

Follow-up pass after first on-device use. These extend v1 without replacing it.

### Assets and decimals

- The picker carries the full Frankfurter v2 asset list offline: 161 fiat
  currencies, 35 crypto assets and 4 metals (generated in
  `sundial_core/lib/src/finance/currencies.dart` from
  `https://api.frankfurter.dev/v2/currencies`; search plus manual code entry
  remains). Provider rates cover crypto pairs too (e.g. `BTC→USD`, `ETH→COP`).
- **COP has no decimal part** in the ledger (0 minor units), matching how the
  peso is used; receipts printing `184.300,00` parse to `184300` and copied
  values with a `,00` round. ISO-4217 zero/three-decimal rules apply to the
  rest. Crypto assets use ledger decimals capped at 8 (USDC/USDT/XRP/ADA/ALGO
  6, XLM 7) and metals 4. The editor never lets you type decimals a currency
  does not have.
- Money inputs are live currency fields: digits group every three with commas,
  the decimal separator is a dot, the fraction length follows the selected
  asset, and signs are only kept where the field allows them.

### Credit cards

- A card is not a bank account. It has, in its own currency: current amount
  owed (the ledger balance, negative), an optional **credit limit**, a
  **statement closing day** (1–31, clamped to short months) and a **payment
  period in days** after the cut (grace period).
- From those and the ledger the card screen derives: statement balance at the
  last cut, payments since the cut, the remaining statement due and its due
  date, unbilled spending since the cut, and available credit. Paying the card
  is a transfer from another account into the card; the terms are reminders,
  not interest calculations.
- The hub card shows owed plus the next due date when the terms are set.

### Crypto wallets

- New account kind `crypto`: an asset (BTC, ETH, USDC…), a quantity, an
  optional network and an optional public watch-only address. No private keys,
  no seed phrases, no chain syncing — Sundial tracks the holdings locally and
  values them through the same optional exchange rates (Frankfurter quotes
  crypto).
- Buying or selling is a transfer between a fiat account and the wallet; the
  recorded rate keeps both legs consistent.

### Transfers and card payments

- New transfer sheet: pick source and destination, amount, date and note. Same
  currency moves the same number; cross-currency needs a rate (prefilled from
  the rate service or manual) and derives the received amount from it. The
  sheet is reachable from an account page and as **Pay card** on cards.

### Exchange rates settings

- Settings → Online keeps the master switch and the display currency, and has
  one **Manage exchange rates** entry. The page has: provider status with last
  refresh, an animated **Refresh rates now** (refreshes every cached pair and
  every account-currency → display-currency pair), the stored rates list
  (pair, rate, date, source, freshness), **Clear cached rates**, and the manual
  rates entry.
- The Frankfurter v2 client accepts both shapes the service can answer with:
  the single rate object from `/v2/rate/{base}/{quote}` and the array used by
  bundle endpoints. The single-object parse is the live path.

### Finance "+" menu

- The hub has a single "+" action that opens a chooser: new account, new
  invoice (capture) or new recurring payment. The separate camera button is
  gone.

