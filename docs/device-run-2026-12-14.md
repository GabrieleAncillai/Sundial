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
