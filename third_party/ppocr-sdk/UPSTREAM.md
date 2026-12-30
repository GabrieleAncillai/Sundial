# PaddleOCR Android SDK (vendored)

The Kotlin OCR engine under `android/app/src/main/kotlin/com/paddle/ocr/` is
vendored from the PaddleOCR Android deployment SDK:

- Repository: <https://github.com/PaddlePaddle/PaddleOCR>
- Path: `deploy/ppocr-android/ppocr-sdk/`
- Commit: `1af0448a200eae430b9addb40e7118d67f9840ab`
- License: Apache License 2.0 (original copyright headers are retained in
  every file)

Local changes are limited to fitting it into Sundial:

- `PaddleOCR.kt` (the upstream coroutine wrapper) is not vendored; Sundial's
  `app.sundial.Sundial.ReceiptOcrChannel` calls `OCREngine` directly from a
  single-thread executor and owns the app's MethodChannel.
- Runtime dependencies are supplied by `android/app/build.gradle.kts`:
  `com.microsoft.onnxruntime:onnxruntime-android:1.21.1` and
  `org.opencv:opencv:4.13.0`, both from Maven Central.
- Model assets live under `android/app/src/main/assets/ppocr/` (see
  [MODELS.md](MODELS.md)); the engine reads them by asset path rather than
  through Flutter's plugin asset namespace.

To upgrade the SDK, review a specific upstream commit, re-copy
`deploy/ppocr-android/ppocr-sdk/src/main/java/com/paddle/ocr/` (without
`PaddleOCR.kt`), confirm every file retains its header, and re-run the receipt
capture tests plus an on-device OCR smoke.
