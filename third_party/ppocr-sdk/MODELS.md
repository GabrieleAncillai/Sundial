# PP-OCRv6 models

The receipt OCR assets in `android/app/src/main/assets/ppocr/` are the
PP-OCRv6 **small** detection and recognition models published by PaddlePaddle.
Both model repositories declare the Apache License 2.0.

| Asset | Upstream repository | SHA-256 |
|---|---|---|
| `det/inference.onnx` | `PaddlePaddle/PP-OCRv6_small_det_onnx` | `d73e0058b7a8086bbd57f3d10b8bcd4ff95363f67e06e2762b5e814fe9c9410e` |
| `det/inference.yml` | `PaddlePaddle/PP-OCRv6_small_det_onnx` | `193f435274bf9f0b5f71a929bbfbcf148282df7e633b34e7c373e8f44741b516` |
| `rec/inference.onnx` | `PaddlePaddle/PP-OCRv6_small_rec_onnx` | `5435fd747c9e0efe15a96d0b378d5bd157e9492ed8fd80edf08f30d02fa24634` |
| `rec/inference.yml` | `PaddlePaddle/PP-OCRv6_small_rec_onnx` | `ab078671bb49f06228eadccd34f1bb501e157f7a047095ffb943ba81512c77d1` |

The hashes are pinned so an upstream change cannot silently replace the
shipped model. `rec/inference.yml` carries the character dictionary; the
detector configuration is kept for provenance. To update the models, review
the upstream model card and license, download to a temporary location,
evaluate on the receipt gate, and update these hashes together with the
assets.
