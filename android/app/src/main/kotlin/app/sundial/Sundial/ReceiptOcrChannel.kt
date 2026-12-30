package app.sundial.Sundial

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.paddle.ocr.EngineConfig
import com.paddle.ocr.PaddleOCRConfig
import com.paddle.ocr.engine.OCREngine
import com.paddle.ocr.util.OpenCVUtils
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Reads a receipt image with the on-device PaddleOCR PP-OCRv6 pipeline.
 *
 * The engine is process-wide and initialized lazily on the first read; every
 * native call runs serially on a dedicated background thread because ONNX
 * Runtime sessions, OpenCV Mats and the OCR pipeline are not thread-safe and a
 * receipt can take seconds on a phone. Results always return to the platform
 * thread before answering the MethodChannel.
 */
class ReceiptOcrChannel(context: Context) : MethodChannel.MethodCallHandler {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "read") {
            result.notImplemented()
            return
        }
        val path = call.argument<String>("path")
        if (path.isNullOrBlank()) {
            result.error("invalid_arguments", "Receipt image path is required", null)
            return
        }
        worker.execute {
            try {
                val started = System.currentTimeMillis()
                val bitmap = decodeBitmap(path)
                val run = try {
                    engine().run(bitmap)
                } finally {
                    bitmap.recycle()
                }
                val lines = run.results.map { it.text.trim() }.filter { it.isNotEmpty() }
                val confidence = if (lines.isEmpty()) {
                    0.0
                } else {
                    val scored = run.results.filter { it.text.isNotBlank() }
                    scored.sumOf { it.confidence.toDouble() } / scored.size
                }
                val elapsed = System.currentTimeMillis() - started
                Log.i(
                    TAG,
                    "read: ${lines.size} lines in ${elapsed}ms " +
                        "(cold=${run.coldLoadTimeMs}ms, det=${run.detectionTimeMs}ms, " +
                        "rec=${run.recognitionTimeMs}ms)",
                )
                val payload = mapOf(
                    "text" to lines.joinToString("\n"),
                    "confidence" to confidence,
                    "lineCount" to lines.size,
                )
                mainHandler.post { result.success(payload) }
            } catch (error: Throwable) {
                Log.e(TAG, "read failed", error)
                mainHandler.post {
                    result.error("ocr_failed", error.message ?: error.javaClass.simpleName, null)
                }
            }
        }
    }

    private fun decodeBitmap(path: String): Bitmap {
        val decoded = BitmapFactory.decodeFile(path)
            ?: throw IllegalStateException("Could not decode the receipt image")
        if (decoded.width <= 0 || decoded.height <= 0) {
            decoded.recycle()
            throw IllegalStateException("The receipt image is empty")
        }
        if (decoded.config == Bitmap.Config.ARGB_8888) return decoded
        val converted = decoded.copy(Bitmap.Config.ARGB_8888, true)
        decoded.recycle()
        return converted ?: throw IllegalStateException("Could not convert the receipt image")
    }

    @Synchronized
    private fun engine(): OCREngine {
        cachedEngine?.let { return it }
        if (!OpenCVUtils.init(appContext)) {
            throw IllegalStateException("The OpenCV native library could not be loaded")
        }
        val created = OCREngine(
            appContext,
            RECEIPT_CONFIG,
            EngineConfig(numThreads = 4),
            detModelAsset = DET_MODEL,
            recModelAsset = REC_MODEL,
            recConfigAsset = REC_CONFIG,
        )
        cachedEngine = created
        return created
    }

    companion object {
        const val CHANNEL = "sundial/receipt_ocr"

        private const val TAG = "SundialReceiptOcr"
        private const val DET_MODEL = "ppocr/det/inference.onnx"
        private const val REC_MODEL = "ppocr/rec/inference.onnx"
        private const val REC_CONFIG = "ppocr/rec/inference.yml"

        /**
         * PP-OCRv6's own inference settings, with detection sized for dense
         * thermal receipts rather than a 736 px thumbnail. The detection input
         * has a 4000 px hard cap and the recognizer batches six crops at once.
         */
        private val RECEIPT_CONFIG = PaddleOCRConfig(
            detImgMode = "BGR",
            detLimitSideLen = 960,
            detLimitType = "max",
            detMaxSideLimit = 4000,
            detThresh = 0.2f,
            detBoxThresh = 0.45f,
            detUnclipRatio = 1.4f,
            detMaxCandidates = 3000,
            detUseDilation = false,
            detScoreMode = "fast",
            detBoxType = "quad",
            recScoreThresh = 0.5f,
            // One crop at a time: batching pads every crop to the widest line
            // and multiplies the [batch, steps, 18710] output tensor, which
            // can exceed a phone heap on long receipts. Rows are already
            // processed in reading order, so the latency cost is modest.
            recBatchSize = 1,
        )

        private var cachedEngine: OCREngine? = null

        private val worker = Executors.newSingleThreadExecutor { runnable ->
            Thread(runnable, "sundial-receipt-ocr").apply { isDaemon = true }
        }

        /** Releases the native sessions and their memory arena after any in-flight OCR. */
        fun release() {
            worker.execute {
                try {
                    cachedEngine?.release()
                } catch (error: Throwable) {
                    Log.w(TAG, "release failed", error)
                }
                cachedEngine = null
            }
        }
    }
}
