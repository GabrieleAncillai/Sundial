# Receipt OCR benchmark notes (2026-12-30)

These are the measurements behind the comparison in `docs/finance/README.md §3`.
They compare free OCR engines on a public proxy dataset; they are **not** the
20-real-receipt acceptance gate, and ML Kit was not run on this set.

## Data and preprocessing

- Dataset: [ICDAR-2019-SROIE](https://github.com/zzzDavid/ICDAR-2019-SROIE)
  (`data/img`, `data/key`, `data/box`). 20 images were downloaded and 19 had a
  box CSV; those 19 were scored.
- Each image was preprocessed exactly like `prepareReceiptImage`: bake EXIF,
  cap the long edge at 2000 px, grayscale, autocontrast, contrast ×1.2, JPEG 85.
- OCR ran on the processed JPEGs. Metrics:
  - **Token recall** — multiset recall of alphanumeric tokens against the box
    CSV transcriptions (case-folded); insensitive to reading order.
  - **Expected total/date in text** — the ground-truth `total`/`date` from
    `data/key` appears in the OCR text as a number/date candidate.
  - **Parser total/date** — `parseReceipt(text, defaultCurrency: 'MYR')` output
    compared with the key. The parser is tuned for es-CO/en-US receipts, so
    these numbers mostly expose one-digit OCR slips, not the parser's own tests.

## Engines

- PP-OCRv6 small and tiny through RapidOCR 3.10.1 + ONNX Runtime 1.32; the ONNX
  models are byte-identical to `android/app/src/main/assets/ppocr/` (hashes in
  `third_party/ppocr-sdk/MODELS.md`).
- Tesseract 5.5.4 with `tessdata_best` English, `--psm 4` and `--psm 6`, best
  result per engine.

## Results

| Engine | Token recall | Char similarity | Total in text | Date in text | Parser total | Parser date |
|---|---:|---:|---:|---:|---:|---:|
| PP-OCRv6 small (960 px det) | 93.9 % | 0.76 | 19/19 | 18/19 | 8/20 | 19/20 |
| PP-OCRv6 small (1600 px det) | 94.5 % | 0.76 | 19/19 | 19/19 | 10/20 | 20/20 |
| PP-OCRv6 tiny (6.1 MB models) | 86.5 % | 0.65 | 19/19 | 18/19 | 10/20 | 19/20 |
| Tesseract 5.5.4 best (PSM 4/6) | 74–76 % | 0.40–0.48 | 16–17/19 | 14–16/19 | 6–9/20 | 14–16/20 |

The shipped Android config uses the small model with 960 px detection
(`detThresh 0.2`, `detBoxThresh 0.45`, `detUnclipRatio 1.4`,
`recScoreThresh 0.5`, one recognition crop at a time, 1600 px max crop width).
The parser total misses come from one-digit OCR slips such as `60.30 → 60.31`
changing the chosen keyword-line amount; the real gate must be run on the
user's es-CO/en-US photos.

## Reproduce

1. Clone the SROIE repository above and download the image/key/box files.
2. Apply the preprocessing listed above with Pillow.
3. `pip install rapidocr onnxruntime pillow numpy opencv-python-headless`, then
   run `RapidOCR()` for small or pass
   `params={'Det.ocr_version': OCRVersion.PPOCRV6, 'Det.model_type': ModelType.TINY, ...}`
   for tiny.
4. Run Tesseract inside any container with `tesseract-ocr` and `tessdata_best`:
   `tesseract processed.jpg stdout -l eng --psm 4 --tessdata-dir <best_dir>`.
5. Feed each engine's text to `parseReceipt` via
   `dart --packages=packages/sundial_core/.dart_tool/package_config.json`.
