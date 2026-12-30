I'll start by surveying the project structure and key docs, then audit the security-critical and core code paths systematically.

Now let me scan for risky patterns (raw SQL, network, file I/O, logging, secrets) and inspect the native Android code and CI.

Let me read the security-critical sync, pairing, and MCP code in detail.

Now the sync engine/store/service and pairing flow/UI.

Now the sync store/models and MCP server/security layer.

Now backup, media/receipt storage, FX network, and MCP tool service/write gating.

Now the backup/restore pipeline in detail (validation, paths, secrets, transactions).

Now core app plumbing, database setup/sync schema mapping, notifications, and native Android/CI.

Let me inspect sync clock, repository, app startup/settings, notifications, and native Android/CI.

Let me check app lifecycle coordination, background sync, time guards, and remaining services.

Let me check the sync/online setting gating, pairing UI, Android native code, and CI pipelines.

Let me review the rest of ICS import/export, CSV interchange, and finance repository.

I have a strong picture of the security surface. Let me review the domain package, run the analyzer/tests, and check a few remaining best-practice areas.

The analyzer reports one warning in `money.dart`. Let me verify CI exit behavior, run the test suites, and cross-check MCP write gating.

Let me verify media path deletion behavior, secret hygiene in git, packaging scripts, and a couple of sync validation questions.

Let me verify a few concrete behaviors (HLC bounds, CSV row failure, delete-all scope) before writing the report.

One last check on the "no telemetry" claim: inspect the dependency manifests and merged Android manifest for proprietary transport/analytics components.

# Sundial — Full Code Audit

**Scope:** Static review of the application, domain package, Android/Linux packaging, CI workflows, and security-sensitive paths (pairing, LAN sync, MCP, backup/restore, media/receipt storage, notifications, imports, finance). I read the key services and data flows end-to-end and ran the automated gates. No files were modified.

## Validation run

| Check | Result |
|---|---|
| `flutter test --reporter expanded` | **Pass — 923 tests passed** (exit 0) |
| `(cd packages/sundial_core && dart test)` | **Pass — 192 tests passed** (exit 0) |
| `flutter analyze --fatal-infos` | **Fail — exit 1**, 1 warning: `packages/sundial_core/lib/src/finance/money.dart:108` unused local variable `decimalSeparator` |

Because CI runs `flutter analyze --fatal-infos` in both `.github/workflows/build.yml` and `release.yml`, **the current `main` fails its quality gate**. That is a one-line fix, but it should be fixed before anything else. I did not run the Linux/Android builds, integration tests, or a real-device network capture (the device checklist still covers those).

---

## Findings

Severity scale: **High** = realistic compromise / major integrity or privacy failure; **Medium** = meaningful hardening or reliability gap; **Low** = hygiene, docs, maintainability.

### High

#### H-1. Pairing is vulnerable to an active LAN man-in-the-middle; attacker can obtain paired access to both devices

**Files:**
- `lib/features/sync/lan_client.dart:42-72` (`fetchInfo`, `allowAny: true`)
- `lib/features/sync/lan_client.dart:108-188` (`requestPairing` sends `code`)
- `lib/features/sync/lan_client.dart:246-357` (`completePairing`)
- `lib/features/sync/lan_server.dart:480-517` (`_handlePairRequestStatus` returns `approvalToken`)
- `lib/features/sync/lan_server.dart:519-640` (`_handlePair`)
- `lib/features/sync/widgets/pairing_approval_dialog.dart`
- `lib/features/sync/pages/devices_page.dart` (`_PairingWaitCard`)

**What happens:**
1. On first contact the guest fetches `/info` with `badCertificateCallback` accepting *any* certificate (`lan_client.dart:564-575`). The fingerprint is taken from the TLS connection and the response body, but the response is supplied by the same unauthenticated peer — this is TOFU, not authentication.
2. The guest generates the 6-digit pairing `code` and sends it in plaintext JSON in `POST /pair/request` (`lan_client.dart:123-143`). The host derives the pairing key from that code plus the two public fingerprints and username (`pairing_crypto.dart:91-104`).
3. A network attacker who actively intercepts the guest (Wi-Fi MITM/ARP spoofing) can relay `/pair/request` to the host while reading `code`, `requestId`, `deviceId`, and the guest fingerprint. The user sees the same code on both screens and approves; the displayed `pairingRequestCodeHint` check passes because the code was not altered.
4. The `/pair/request/<requestId>` status endpoint is unauthenticated apart from the random `requestId`; the attacker saw that id in step 2 and can poll it from the LAN until the host approves, receiving the `approvalToken`, host identity, port, and dataset metadata (`lan_server.dart:480-517`). The host PIN is never needed by the attacker — the legitimate user supplied it locally.
5. The attacker can then call `POST /pair` with the observed guest identity, the leaked approval token, the host’s public fingerprint (from `/info`), and a shared key it chooses. The HMAC verification passes because the attacker knows the code and public fingerprints. The host stores a paired-device record with the **guest’s device id/fingerprint but the attacker’s shared key** and the attacker’s IP as host. The attacker can now sign requests with that id/key and pull `/sync/snapshot`, `/sync/changes`, `/sync/media` and `/query` from the host. The server does not bind authenticated requests to the stored host address or to a client certificate.
6. On the guest side, the attacker can similarly act as the host’s TLS endpoint with its own certificate (accepted by `allowAny`), derive the guest’s pairing key from the code it saw, decrypt the guest’s shared key from `/pair`, return a valid ack, and obtain another valid paired-key record for the guest’s endpoint.

**Why the existing checks do not prevent it:**
- Comparing the 6-digit code is ineffective against a transparent relay because the attacker forwards the same code.
- The guest wait card (`_PairingWaitCard`) shows only the code and host name, **not** the host fingerprint; the host dialog shows the guest’s self-reported fingerprint. There is no usable out-of-band fingerprint comparison in the flow.
- The code is only ~20 bits of entropy and is transmitted before any authenticated key exchange.
- `approvalToken` is handed to anyone holding `requestId`; `/pair` has no proof that the caller is the same TLS client that made the request.
- Approved requests also do not expire: `_expireIncoming` only expires `pending` requests (`lan_server.dart:936-943`), so an approved token remains retrievable until consumed, overwritten, or the app restarts.

**Recommended fix:**
- Replace the code-derived PBKDF2 exchange with a PAKE (e.g. SPAKE2/OPAQUE) or an SAS/fingerprint confirmation scheme derived from **both** TLS certificate fingerprints and fresh nonces, shown on both devices. Do not send a reusable secret in the request.
- Show the host’s expected certificate fingerprint (or the derived SAS) on the guest wait card and require the user to confirm it; show the host’s own fingerprint in the approval dialog.
- Require proof of possession of the guest certificate’s private key for `/pair` (client certificate / signed challenge) or bind the approval to the original TLS connection/request; do not let an unauthenticated status poll release a bearer approval token.
- Expire and clear approved requests after the TTL; rate-limit/monitor pairing attempts.
- Add an integration test simulating an active MITM relay that asserts pairing fails.

#### H-2. Inbound sync bypasses the setting allowlist; a paired peer can write or delete arbitrary settings

**Files:**
- `lib/features/sync/sync_store.dart:427-469` (`_applyRow`)
- `lib/features/sync/sync_store.dart:537-631` (`_applyUpsert`)
- `lib/features/sync/sync_store.dart:653-675` (`_validatePayload`)
- `lib/services/app_database_sync.dart:431-441` (`setting` spec has `includeRow: row['key'] == 'weekStart'`)
- `lib/features/backup/backup_service.dart:1548-1562` (imported settings filtering)
- `lib/app/app_shell.dart:136-162`; `lib/features/settings/pages/settings_detail_page.dart:675-720`

**Details:**
`SyncEntitySpec.includeRow` is only applied on the **outbound** path (`readSyncRows` in `app_database_sync.dart:840-849`, and snapshot generation). Inbound `_validatePayload`/`_applyRow` never calls `spec.includes(row)`. Therefore a paired peer can send a `setting` row with any key — for example `onlineEnabled`, `mcpEnabled`, `mcpWritesEnabled`, `syncServerPort`, `appIconStyle`, `developerOptionsEnabled`, or future device-local keys — and `_applyUpsert` will write it (creating the row if absent, updating `value` if present). Delete tombstones for `setting` are also accepted and `_applyDelete` hard-deletes the row.

`SyncService` does not immediately apply service changes when `setting` changes arrive (`_onSyncApplied` reloads settings only), but the next app resume/restart calls `serviceCoordinator.apply(...)`, which starts sync/MCP according to the injected values. `syncServerPort` can be changed to disrupt binding. This violates the documented rule that only `weekStart` is synced.

The backup importer has a similar policy gap: `deviceLocalSettingKeys` excludes app-lock/sync-id/icon/port keys, but `onlineEnabled`, `mcpEnabled`, `mcpWritesEnabled`, `developerOptionsEnabled`, etc. are imported and then `serviceCoordinator.apply` runs in the `finally` of `_importBackup`, so restoring a crafted backup can start the LAN server or MCP endpoint automatically.

**Recommended fix:**
- Enforce `spec.includes(payload.row)` in `_validatePayload`/`_applyRow` for both upserts and deletes; reject or skip non-whitelisted setting keys. Prefer an explicit allowlist of syncable setting keys (`{'weekStart'}`) rather than relying on the row predicate alone.
- Treat behavioral/device-local settings as device-local in both backup export and import, and never call `serviceCoordinator.apply` for settings whose values came solely from an imported/synced payload without user action.
- Add tests for inbound `setting` rows with forbidden keys and delete tombstones.

#### H-3. Unvalidated sync HLC values allow clock poisoning and can break sync

**Files:**
- `lib/features/sync/sync_clock.dart:14-25, 66-92`
- `lib/features/sync/sync_store.dart:561-619`
- `lib/services/app_database_sync.dart:914`

**Details:**
`SyncHlc._pattern` accepts 16-digit millisecond values up to `9,999,999,999,999,999` and 8-digit counters up to `99,999,999`. I verified with the installed Dart SDK:

- `DateTime.fromMillisecondsSinceEpoch(8640000000000001)` throws `RangeError` (the maximum is `8,640,000,000,000,000`, so values in the upper accepted range are invalid).
- `8640000000000000` is accepted and converts to year 275760.

`_applyUpsert` calls `DateTime.fromMillisecondsSinceEpoch(entry.value.millis, isUtc: true)` for the field-version `updatedAt` (`sync_store.dart:618`), so a peer sending a >8.64e15 millis version causes a `RangeError` and aborts the transaction (a sync DoS). A peer sending a value within DateTime range but far in the future is accepted by `SyncHlcClock.observe`, persisted to `sync_device_state_records`, and then dominates LWW forever; all subsequent local writes inherit the poisoned clock, so normal edits lose against the peer and clock ordering becomes meaningless.

Additionally, if a peer sends counter `99999999`, `observe` computes `remote.counter + 1 = 100000000`. `encode()` emits a 9-digit counter, which no longer matches `_pattern` (`\d{8}`), so later local versions fail `SyncHlc.parse` in tombstones/merges.

**Recommended fix:**
- Validate millis against a sane range (e.g., reject beyond `now + skew`, and enforce Dart’s DateTime bounds) and bound the counter.
- Handle counter overflow by rolling millis (or reject); make the encoded/regex width and comparison semantics consistent.
- Validate incoming versions before mutating the local clock; add tests for huge/future values and counter overflow.

---

### Medium

#### M-1. “Delete all data” leaves receipt photos and home-widget data; SQLite free pages are not scrubbed

**Files:**
- `lib/features/settings/pages/settings_detail_page.dart:1138-1209` (`_deleteAllData`)
- `lib/features/finance/capture/receipt_store.dart:58-61` (`support/receipts`)
- `lib/services/app_database.dart:4039-4115` (`clearAllData`)
- `lib/features/home_widget/home_widget_service.dart:55-67`

**Details:**
`_deleteAllData` cancels reminders and removes auto-backups and the `media` directory (`deleteAllStickerImages`), but never calls `ReceiptStore.deleteAll()`. Receipt photos live in a sibling directory, `support/receipts/`, and are not represented in the database, so they survive both `clearAllData` and the settings wipe. `ReceiptStore.deleteAll()` is only called by the **finance-only** delete-all action (`settings_detail_page.dart:1309-1348`). This contradicts the user-facing delete-all promise and leaves sensitive invoice images on disk.

`clearAllData` also does not clear the `home_widget` SharedPreferences payload, so the last plan text can remain visible in the widget until refreshed. The SQLite file is updated in place without `PRAGMA secure_delete`/`VACUUM`, so deleted rows may remain recoverable in free pages.

**Fix:** call `ReceiptStore.deleteAll()` and clear/update the home widget in `_deleteAllData`; enable `PRAGMA secure_delete = ON` or recreate/VACUUM the database as part of the wipe; add a test that enumerates app support storage after delete-all.

#### M-2. Sync payloads are structurally validated but not semantically validated; malformed data can brick reads or reminders

**Files:**
- `lib/features/sync/sync_store.dart:653-675`, `lib/features/sync/sync_field_groups.dart:177-196`
- `lib/services/app_database.dart:5793-5826` (`_entryFromRow` uses `EntryKind.values.byName` / `EntryStatus.values.byName`)
- `lib/services/reminder_planner.dart:70-72` (`instantAt` throws on negative `timeMinute`)
- `lib/services/reminder_coordinator.dart:28-55` (catches all errors silently)
- `lib/services/backup/backup_service.dart:1618-1869` (only entries/journal/finance validated)

**Details:**
`_validatePayload` checks key columns, key equality, version presence, and media ids, but not enum values, ranges, recurrence JSON, or domain invariants. `decodeValue` also coerces types loosely (`DriftSqlType.bool => value == true`, so `1` or `"true"` silently becomes `false`). A paired peer can write an entry with invalid `kind`/`status`/`priority`; the row passes SQLite checks (TEXT/NULL constraints satisfied) and later `_entryFromRow` throws in `byName`, breaking the plan UI for that range. A reminder with negative `timeMinute` makes `planReminders` throw; `ReminderCoordinator.reschedule` catches parenthetically and returns, silently stopping all reminder scheduling. Invalid shift rows can make `ShiftPattern`'s constructor throw in the shift stream.

The backup importer has the same gap for tables other than entries/journal/finance: shift patterns/slots/exceptions, reminders, habits, tags, home items, shopping items, completions, and settings are inserted directly without rebuilding domain invariants.

**Fix:** validate every inbound row by reconstructing/hardening the domain model (or a shared schema validator) before writing; reject/skip invalid rows consistently; validate enum strings, ranges, timezones, recurrence JSON, and foreign-key relationships. Reuse the same validator for backup import and sync apply. Add malformed-row tests for each entity.

#### M-3. Backup/restore is not fully atomic and has unbounded memory/media handling

**Files:**
- `lib/features/backup/backup_service.dart:735-844, 857-1579`
- `lib/features/backup/backup_files.dart:30-43`
- `lib/features/backup/auto_backup_service.dart:74-96`

**Details:**
- Validation is done for entries/journal/finance, then media is base64-decoded and written to disk **before** the DB transaction (`838-844`). A DB failure leaves orphaned files; a malicious backup can write an unbounded number/size of files.
- After the transaction commits, `seedHomeReferenceDefaults()`, `repairHomeItemReferences()`, `resetSyncState(newDataset: true)`, `seedSyncFieldVersionsForAll()` and `_pruneMedia()` run outside the transaction (`1568-1579`). If any fails or the process is killed, the plan is restored but sync state/cursors/versions may be stale — contradicting the “transactional restore” claim.
- `exportJson` loads every journal photo and receipt into memory as base64, and `pickBackupText` reads the whole file without a size limit. Auto-backup runs this on startup/resume; a user with large journal images can hit memory pressure or produce very large plaintext backups. Import likewise holds all media bytes in memory.
- A crafted backup can set non-device-local behavioral settings (see H-2).

**Fix:** stream/limit backup media (size and count caps, incremental encoding/decoding), move all restore bookkeeping into the same transaction or a recoverable state machine, validate backup file size before reading, and test kill/rollback scenarios. Consider excluding unprocessed large media from automatic backups or storing it separately.

#### M-4. Discovery data is unauthenticated and persisted before certificate verification

**Files:**
- `lib/features/sync/peer_discovery.dart:129-163`
- `lib/features/sync/sync_service.dart:881-921`

**Details:**
`fp` and `ip4` come from unauthenticated mDNS TXT/SRV records. `_onPeer` matches a `pairedDevice` by public fingerprint (also exposed by unauthenticated `/info`), then immediately calls `updatePairedDevicePresence(..., host: peer.host, port: peer.port ...)` **before** probing the certificate (`913` vs `919`). A LAN attacker can spoof a service with a paired device’s fingerprint and an arbitrary host/port; the victim overwrites the stored address, connects to the attacker’s chosen hostname/IP (outbound connection/IP disclosure), and fails pinned TLS. Pinning prevents data leakage but not address poisoning/DoS. `resolvedHost` can also return a non-IP hostname.

**Fix:** treat discovery as a hint: validate the host is a private IPv4 literal (or reject hostnames), probe and verify the pinned certificate before updating persisted address fields, and ignore discovered records that fail verification. Do not let spoofed discovery overwrite known-good addresses.

#### M-5. `onlineEnabled` is an over-broad master switch; `syncEnabled` is dead configuration

**Files:**
- `lib/state/providers.dart:573-615` (`ServiceCoordinator.apply`)
- `lib/features/settings/pages/settings_page.dart:233-312`
- `lib/state/settings_controller.dart:168-171`
- `lib/models/app_settings.dart:93, 145, 266-283`
- `android/app/src/main/AndroidManifest.xml:8` (comment says app never contacts the internet)

**Details:**
`ServiceCoordinator.apply` starts LAN sync whenever `settings.onlineEnabled` is true, with no check of `syncEnabled`; `syncEnabled`/`setSyncEnabled` are never read by the service coordinator or UI. The visible setting is an all-or-nothing “Enable online functionalities” switch; enabling FX rates or MCP therefore also starts the LAN HTTPS server and mDNS advertisement even if the user does not intend to sync. The manifest comment “The app never contacts the internet” is now inaccurate because optional Frankfurter FX calls exist. This is a privacy/consent and configuration correctness issue.

**Fix:** either wire separate user-facing sync/mcp/fx switches (with a clear master gate) or rename/document the master switch and remove `syncEnabled`; update the manifest comment. Ensure each network feature is independently opt-in.

#### M-6. Multiple unbounded resource paths (LAN, FX, imports, images, sync snapshot, recurrence)

**Files/examples:**
- `lib/features/sync/lan_server.dart:967-976` — body cap exists, but no read timeout/connection limit; unauthenticated `/pair/request` accepts slow bodies.
- `lib/features/sync/lan_client.dart` — all response bodies are read to completion (`utf8.decoder.bind(response).join()`) without size caps; a malicious paired peer can return huge JSON for info/status/query/snapshot/changes/media.
- `lib/services/fx_rate_service.dart:104` — response body has a timeout but no size cap.
- `lib/features/backup/backup_files.dart`, `lib/features/import/import_files.dart` — whole-file reads without size limits; `ics_parser.dart:715-726` can grow a single unfolded line unbounded.
- `lib/features/finance/capture/receipt_image_processor.dart:12-65`, `lib/features/media/sticker_processor.dart:52-60` — full image decode before resize on the UI isolate; crafted/decompression-bomb images can cause memory/CPU spikes (and capture/receipt work runs on the platform/UI thread).
- `lib/features/sync/sync_store.dart:41-85` — every snapshot page re-reads all live rows and all versions/tombstones for every table (`readSyncRows`, `_loadVersions`, `_loadTombstones`), so paging is O(dataset × pages).
- `packages/sundial_core/lib/src/recurrence.dart:364-375`, `lib/src/entry_expander.dart:39-55` — advanced recurrence `_ordinal` scans day-by-day from the anchor without a bound, and `expandEntries` loops over an entry’s full date span; crafted/imported far-future `endDate` or huge `count`/advanced rules can hang the UI.

**Fix:** add read timeouts and per-connection limits on LAN; cap response sizes in `LanClient` and FX; cap import/file/media sizes and counts; pre-check image dimensions or decode off the UI isolate with memory bounds; stream/prune snapshot generation and cache version/tombstone reads per page; bound recurrence scans (cap horizon/count, fast-path or abort beyond a safe span).

#### M-7. Import/parser robustness and partial-import behavior

**Files:**
- `lib/features/import/companion_import.dart:102` — `raw['timeZone'] as String?` throws `TypeError` on a non-string value instead of skipping the row.
- `lib/features/export/csv_interchange.dart:163-264, 451-460` — no per-row `try/catch`: an out-of-range `start` (e.g. `99:99`) reaches the `Entry` constructor, throws `ArgumentError`, and aborts the whole import after earlier rows were already saved (not transactional). Timezone strings are not validated; `double.tryParse` accepts `NaN`/`Infinity` for inventory quantities.
- `lib/features/import/ics_parser.dart:99-106, 650-662` — `_parseEvent` catches only `_UnsupportedEvent` and `FormatException`; a huge `DURATION` can throw a `RangeError`/overflow outside that catch. Import loops save entries one by one without a transaction.
- `lib/features/finance/pages/capture_spending_page.dart:123-225` — `prepareReceiptForStorage` only catches `FormatException`; another image error can escape `_process`, leaving `_busy` true and the UI stuck in a loading state. OCR writes a temporary receipt image under system temp (correctly cleaned in `finally`) and decoding/processing runs on the main isolate.
- `lib/features/media/journal_images.dart:45-67` — copies any picked file without image type/size validation; `isJournalImagePath` matches any path containing `media/journal` segments rather than the app’s own directory, and restored images placed under `media/backup-*` are not recognized for deletion (orphaned files).

**Fix:** validate each row/record defensively and skip-with-reason inside a transaction (or batch), validate timezones/minutes/quantities, catch all exceptions at parser boundaries, and make image processing/limits explicit.

#### M-8. PIN and pairing lifecycle hardening

**Files:**
- `lib/features/sync/identity_service.dart:41-117`
- `lib/features/sync/widgets/pairing_approval_dialog.dart`
- `lib/features/sync/lan_server.dart:936-943`
- `lib/features/sync/pages/devices_page.dart` (change PIN, replace-plan PIN dialog)

**Details:**
- UI input formatters limit the PIN to digits, but `IdentityService` accepts any string of length ≥ 4; there is no maximum length, no digits-only check at the service boundary, and no attempt throttling/lockout for approval, replace-plan, or change-PIN verification. A 4-digit minimum is weak for a local secret that also authorizes destructive plan replacement.
- Trimming is inconsistent: `create` validates `pin.trim().length` but hashes the untrimmed `pin`; `changePin` hashes `pin.trim()`; `verifyPin` hashes the input as given, while the approval dialog trims before calling. A PIN with surrounding spaces can become unverifiable/changed behavior.
- Approved pairing requests never expire (`_expireIncoming` returns early unless status is `pending`), and `approvalToken` stays retrievable at the status endpoint until consumed/overwritten/restart.
- Identity creation performs synchronous RSA-2048 key generation and X.509 signing plus PBKDF2 on the UI isolate, which can block the first frame/action.

**Fix:** enforce PIN policy in the service (digits-only, consistent trim, min 6 or configurable, max length), rate-limit/throttle PIN attempts, expire and clear approved requests after TTL, and move RSA/PBKDF2 work to an isolate or explicit async compute. Keep the existing constant-time comparisons and PBKDF2 iteration counts.

---

### Low / hygiene

- **Analyzer/CI blocker:** `packages/sundial_core/lib/src/finance/money.dart:108` has an unused `decimalSeparator` assignment; remove it and re-run `flutter analyze --fatal-infos`.
- **GitHub Actions supply chain:** workflows use mutable tags (`actions/checkout@v4`, `subosito/flutter-action@v2`, `softprops/action-gh-release@v2`, `flatpark/publish-action@v1`, etc.) rather than commit SHAs; `release.yml` has workflow-level `contents: write`. Pin actions to SHAs and scope permissions to the release job. `build.yml` does not use `flutter pub get --enforce-lockfile` (release does). Consider an OSV/dependency scan and secret scanning.
- **Localization:** notification action labels/channel names are hardcoded English (`notification_service.dart:27-29, 64-65, 99-100`), and many user-facing exceptions from `identity_service.dart`, `lan_client.dart`, `lan_server.dart`, and import/backup errors are raw English strings shown in dialogs. The l10n scanner only checks widget literals.
- **Documentation drift:** `AGENTS.md` still describes v0.9/schema v8 while the project is 4.0/schema v23; `docs/overview.md:46` still lists “A finance tracker” as out of scope although Finance shipped; the Android manifest comment about never contacting the internet conflicts with optional FX.
- **Transitional sync path:** `SyncService._refreshLegacySnapshot` still pulls and persists `/query` snapshots on sync errors/mismatches; it keeps open an extra read surface and duplicate stored plan data. Finish removing it and `remote_snapshot_records` once the MCP adapter no longer shares the payload helpers.
- **Minor code issues:** `SyncService.unpair` leaves entries in `_roster`; `TimeSessionGuard._warned` grows for the process lifetime and uses `String.hashCode` for notification ids (`time_session_guard.dart:96`); `SyncStore._applyDelete`/`decodeValue` type coercions are loose; `LanClient` does not disable HTTP redirects (`followRedirects`); `AppIconService._xdgDataHome` accepts a relative `HOME`; large monolithic files (`app_database.dart`, `backup_service.dart`, MCP tool modules) increase change risk despite good comments.

---

## What is done well

- **Offline-first architecture is real:** all core data lives in Drift/SQLite, the repository seam is consistently used, domain rules live in a Flutter-free `sundial_core`, and migrations have extensive v1–v23 fixture tests.
- **Good crypto primitives and request signing:** secure random, PBKDF2-HMAC-SHA256 (210k PIN / 150k pairing), constant-time comparison, AES-GCM, HMAC over method/path/timestamp/nonce/body digest, nonce replay cache, timestamp skew, pinned SHA-256 certificate fingerprints, private/loopback-only binding, and no secret-bearing logs.
- **MCP endpoint hardening is solid:** loopback-only enforcement, exact Host/Origin validation, bearer token with constant-time comparison, rate limiting, concurrency caps, body size cap, session lifecycle with expiration/eviction, idempotency cache, and strict argument/schema validation. I verified the write/read annotations match handler gating: every mutating handler calls `context.write` and is behind the writes setting.
- **Backup secret separation:** `identity_records`, `paired_device_records`, app-lock keys, sync dataset id, server port, and MCP tokens are excluded from backups; Android `allowBackup=false` and `dataExtractionRules` exclude all app data; the ML Kit dependency and its `datatransport` components were removed on 2026-12-30 in favour of PaddleOCR on ONNX Runtime (the merged manifest has no Google components), and no analytics SDK/network call exists outside LAN sync, MCP, and optional Frankfurter FX. FX is off by default and gated behind both `onlineEnabled` and `financeFxEnabled`.
- **Media handling:** content-addressed SHA-256 verification, PNG/JPEG magic checks, byte/size/ID caps, immutable cache semantics, path sanitization on backup media import, and no arbitrary server paths in the media endpoint.
- **Release engineering:** release workflow verifies signing certificate fingerprint/SHA-256 and APK version codes, pins the Android package id, verifies generated sources, checks formatting/analyze/tests, and `linux/package.sh` checksums the downloaded AppImage tooling.
- **Strong test coverage:** 923 app tests and 192 core tests all pass, with good coverage of migrations, DST/timezone behavior, pairing crypto, sync convergence, MCP protocol, backup round-trips, ICS/CSV/imports, and UI flows.
- **Thoughtful comments:** most non-obvious decisions (timezone tolerance, HLC, sync ordering, security boundaries) are explained in code and docs.

---

## Suggested remediation order

1. **Fix the analyzer warning** (`money.dart:108`) so CI is green.
2. **H-1 pairing protocol** — redesign the key exchange/SAS and status/approval flow; add MITM regression tests. This is the most important security fix.
3. **H-2 setting allowlist** — enforce `spec.includes` and explicit syncable-setting keys on inbound sync and backup import.
4. **H-3 HLC validation** — bound timestamps/counters and test hostile versions.
5. **H-4 delete-all completeness** — delete receipts/home widget data and scrub SQLite; add a filesystem assertion test.
6. **M-2/M-3 validation & restore atomicity**, then **M-4 discovery hardening** and **M-5 setting semantics**.
7. Add resource limits (M-6), import robustness (M-7), and PIN/lifecycle hardening (M-8), followed by the low-severity CI/l10n/docs cleanup.

No code was changed during this audit; the two test suites pass, and the only failing automated gate observed was the analyzer warning above.

---

## Remediation status (2026-12-15)

All High and Medium findings and the practical Low hygiene items were addressed
in the working tree. Reference for the peer-to-peer design: KDE Connect's
verification-key scheme (both certificate fingerprints plus a fresh nonce,
compared on both screens, with mutual TLS proof of the device certificate).

| Finding | Status | What changed |
|---|---|---|
| Analyzer | Fixed | Removed the unused local in `money.dart`; `flutter analyze --fatal-infos` is clean. |
| H-1 pairing MITM | Fixed | Protocol 6. Guest sends a fresh nonce instead of a reusable code; both sides derive a 12-hex verification code from both certificate fingerprints and the nonce. `/pair` requires the guest certificate over mutual TLS and the approval token; status/complete responses require the guest certificate. Approved requests expire with the TTL. Both pairing screens show the local and remote certificate fingerprints. Added an active TLS relay regression test that cannot complete pairing. |
| H-2 setting allowlist | Fixed | Inbound sync calls `spec.includes` for upserts and deletes; `AppDatabase.syncableSettingKeys = {'weekStart'}`. Backup payloads strip network/automation switches (`onlineEnabled`, `syncEnabled`, `mcpEnabled`, `mcpWritesEnabled`, `financeFxEnabled`, `mcpPort`, `developerOptions`). Tests cover forbidden keys, deletes and backup stripping. |
| H-3 HLC bounds | Fixed | Fixed-width millis/counter bounds in `SyncHlc.tryParse`, counter rollover into millis, future-clock rejection (5-minute skew) in `SyncStore`, and hostile-version tests. |
| M-1 delete-all | Fixed | `clearAllData` clears user-created spaces and enables `PRAGMA secure_delete`; desktop delete-all removes receipt photos, backups, sticker media and home-widget payload. Added a widget test asserting database, receipts, backups and widget payload are cleared. |
| M-2 row validation | Fixed | `validateSyncRow` validates every synced entity through domain invariants and rejects malformed merged rows; shift slots/checklist days are checked against the parent pattern cycle. Backup import validates rows before replacing the plan. Tests cover invalid rows and forbidden deletes. |
| M-3 backup atomicity/limits | Fixed | 64 MiB backup / 16 MiB import caps, media count/size/total caps, path containment for restored journal photos under `media/journal`, media cleanup on failure, and all sync bookkeeping inside the restore transaction. Tests cover malformed payloads, media caps and rollback. |
| M-4 discovery | Fixed | Discovery accepts only private IPv4 literals; a matched fingerprint is probed with pinned TLS before its host/port replace the stored address. Tests cover public/hostname rejection and failed pinned probes. |
| M-5 setting semantics | Fixed | `syncEnabled` is wired as a per-feature switch under `onlineEnabled`; `ServiceCoordinator` gates LAN sync on both; enabling the master switch does not silently start sync on fresh installs; manifest/docs comments updated. |
| M-6 resource limits | Fixed | LAN server read/idle timeouts and concurrency cap; client response caps and disabled redirects; FX response cap; CSV/ICS size/row/line/event caps; recurrence and entry-span bounds; image pre-flight checks, bounded preview decode and receipt decode off the UI isolate; snapshot paging caches the ordered rows. |
| M-7 import robustness | Fixed | Companion timezone type-guard; CSV per-row validation (minutes, timezone, finite quantities) and transaction; ICS catch-all per event, duration bound and line-length cap; CSV/ICS/companion imports run in one transaction. |
| M-8 PIN lifecycle | Fixed | Service-level digits-only 6–12 PIN policy with consistent trimming, five-attempt/one-minute lockout, legacy 4-digit verification, PBKDF2/RSA work on isolates, input length limits and localized hint; approved pairing requests expire. |
| Low items | Mostly fixed | GitHub Actions pinned to commit SHAs with scoped permissions and `--enforce-lockfile`; notification channel/action labels localized (en/es); manifest/overview docs corrected; journal-image deletion uses real directory containment; unpair clears roster; deterministic notification IDs and bounded `_warned`; AppIconService rejects relative HOME. |

### Verification (after remediation)

- `flutter test --reporter compact` — **949 tests passed** (baseline 923, with new regression tests).
- `(cd packages/sundial_core && dart test)` — **192 tests passed**.
- `flutter analyze --fatal-infos` — **No issues found**.
- `dart analyze --fatal-infos` in `sundial_core` — **No issues found**.
- Formatting matches the CI command (`dart format --line-length 110 --output=none --set-exit-if-changed`).

### Follow-up cleanup (2026-12-15)

- Removed the legacy `/sundial/v1/query` endpoint, `SyncPayloads`, `RemoteSnapshot`
  and `remote_snapshot_records`; schema v24 migrates existing installs by dropping
  the empty cache table. Sync uses only the signed replica endpoints.
- Automatic backups fall back to a plan-only export when the media caps are hit,
  so a large photo library no longer silently stops daily backups; manual export
  still reports the cap.
- Common pairing, identity, backup and import errors are mapped to localized
  English/Spanish messages instead of showing raw exception text.

### Remaining low-priority follow-ups

- Repository-level secret scanning and dependency review still need enabling in
  GitHub settings. No extra OSV workflow was added to the build gate because its
  Dart/Pub lockfile support and third-party action maintenance are unverified;
  CI actions are already pinned to commit SHAs and dependencies use
  `--enforce-lockfile`.
- The pairing-code amendment intentionally changed the LAN protocol version to 6;
  devices on protocol 5 must update both sides before pairing.

