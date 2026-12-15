# Device run — 2026-12-14 (Finance P3 capture certification, part 1)

First pass of the capture certification on the physical phone after P1–P4 were
implemented. Covers the on-device OCR flow, the telemetry wire check and the
save path. The 20-real-receipt accuracy gate is still pending the user's
photographed receipts (part 2).

## Device and build

| | |
|---|---|
| Device | HUAWEI MAR-LX3A (`AGT4C19927008848`) |
| OS | Android 10, SDK 29, EMUI |
| Build | debug APK, application id `app.sundial.Sundial`, `4.0.0+14` |
| Toolchain | Flutter 3.50.1 / Dart 3.14.0 |
| Install | `adb install -r build/app/outputs/flutter-apk/app-debug.apk` (after uninstalling the store-signed v4, which cannot be updated in place: debug and production signatures differ, so the installed release data was wiped) |

## Results

| Case | Result | Evidence |
|---|---|---|
| OCR service on device | Pass | Integration probe: ML Kit loaded the bundled `mlkit-google-ocr-models/.../Latn_ctc` models and returned all 9 lines of a generated receipt; `parseReceipt` produced merchant `SUPERMERCADO LA CANASTA`, total `18430000`, currency `COP`, date `2026-12-14`. |
| Capture screen → choose image → review prefills | Pass | Synthetic receipt picked through DocumentsUI; review showed Total `184,300.00`, Merchant `SUPERMERCADO LA CANASTA`, Date `December 14, 2026`, account auto-selected `Banco Prueba · COP`. |
| Save spending from review | Pass | Hub total became `-COP 184,300.00`; receipt stored under `files/receipts/<sha>.jpg` and the shared media cache `files/media/cache/<sha>.jpg` with the same content id. |
| Telemetry wire check during OCR | Pass | Logging HTTP proxy (CONNECT hostnames only; no decryption) with the phone's global proxy pointed at it through `adb reverse`. Control check: Brave's HTTPS requests appeared in the log, proving device traffic is captured. During two OCR runs the log recorded no `firebaselogging.googleapis.com` or other Google endpoint; the only TLS target seen around the run was the Huawei system service `sdkserver-dre.op.dbankcloud.com:443`, which does not belong to the app's dependency set. |
| Linux fallback | Pass | Capture page falls back to photo + typed fields off Android (`ReceiptOcrService.isSupported` guard), covered by `test/finance_capture_test.dart` on the host. |

## Findings fixed during the run

- **Label and amount on separate lines.** ML Kit returned `TOTAL` on its own
  line; the parser fell back to the largest number (the NIT `900.123.456-7`).
  Fixed by looking at bare-amount lines below a label-only keyword line
  (`_amountTokensBelow` in `receipt_parser.dart`).
- **Two-column OCR ordering.** The same receipt came back column-wise
  (`Arroz/Leche/Pan/TOTAL/COP` then `12.000/8.500/4.200/184.300,00`), so the
  look-ahead now collects the contiguous bare-amount block below the label and
  takes its largest figure. Both cases are pinned in
  `packages/sundial_core/test/receipt_parser_test.dart`.
- **Stored receipts re-encoded.** Capture now stores a capped colour JPEG
  (`prepareReceiptForStorage`, ≤ 2048 px, quality 85) instead of the raw camera
  file, so 12 MP photos stay inside the 4 MB media-store cap and still travel
  in backup/sync.

## Open items

- **§7 accuracy gate (part 2)**: 20 real photographed receipts (es-CO and
  en-US), total and date prefilled correctly in ≥ 80 %, every miss recoverable
  in the review screen. Needs the user's receipts.
- The store-signed v4 install on the test phone was replaced by the debug
  build; reinstall a signed build when the pass is done.

## v2 finance pass (same day, evening)

Device `AGT4C19927008848` (HUAWEI MAR-LX3A, Android 10), debug APK built from the
v2 tree and installed with `adb install -r` over the existing v22 database, so
the v22→v23 migration ran on real device data.

| Check | Result | Evidence |
|---|---|---|
| Real-device migration to v23 | Pass | Existing 3 accounts (Banco Prueba, Suaaa, Card) and the cached `USD→COP` rate survived; Finance hub opened on the migrated data. Legacy positive card opening balance is flipped to negative debt by the v23 migration (covered by `migration_test`). |
| Hub "+" menu | Pass | Header now has one "+" button; tapping it opened the chooser with **New account**, **New invoice**, **New recurring payment**. |
| Crypto wallet creation | Pass | New account → Crypto wallet switched the selector to `BTC · Bitcoin, Asset`; created `Ledger BTC` with 0.0125 BTC, network `Bitcoin`, address `bc1qtestdeviceaddress123456`. Hub card showed `BTC 0.01250000`; account page showed balance, `≈ COP 2,071,372 · rate 165709730 · Dec 15`, network and public address with a Copy action. |
| Exchange rates page | Pass | Settings → Online shows Exchange rates toggle, Display currency and a single **Manage exchange rates** row. The page shows provider `Frankfurter`, `1 cached`, last-updated date, the stored `USD → COP · 3501.5 · Dec 15 · provider` row, Clear cached rates and Manual rates. Tapping **Refresh rates now** captured the button showing an 18 px spinner, label **Refreshing rates...** and disabled state; afterwards the list remained and no error appeared. |
| COP → USD conversion (bug #4) | Pass | Switched Display currency from COP to USD: hub headline became `Total · USD USD 12,643.93` and the BTC card converted to `≈ USD 591.5`; no blank `≈ ---` lines. |
| Credit card terms and statement | Pass | Edited the legacy `Card` (USD) to statement day 15 and payment period 21. Account page rendered **Statement · Closes Dec 15**, **Statement balance USD 10,000.00**, **Payment due USD 10,000.00 · Overdue since Dec 6**, **Unbilled USD 0.00**; bottom bar shows Add transaction + **Pay card**. |
| Unit/widget gates | Pass | `dart analyze lib test` → No issues found!; `flutter test` → 921 tests passed (before the final migration/flip and wallet-page additions; targeted tests after: migration 21, wallet 2); `sundial_core` 192 passed. |

Not re-checked on device after the last migration flip patch (unit-tested only):
the APK installed during this pass predates the one-shot card-opening sign flip.

