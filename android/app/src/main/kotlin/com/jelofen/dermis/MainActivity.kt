package com.jelofen.dermis

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import java.nio.FloatBuffer
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.opencv.android.OpenCVLoader
import org.opencv.android.Utils
import org.opencv.core.Core
import org.opencv.core.CvType
import org.opencv.core.Mat
import org.opencv.core.MatOfDouble
import org.opencv.core.Rect
import org.opencv.core.Size
import org.opencv.imgproc.Imgproc
import org.opencv.objdetect.FaceDetectorYN
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.concurrent.thread
import kotlin.math.max

class MainActivity : FlutterActivity() {
    private var pendingPdf: ByteArray? = null
    private var pending: MethodChannel.Result? = null
    private val detector by lazy {
        check(OpenCVLoader.initLocal())
        val model = File(cacheDir, "yunet.onnx")
        assets.open("flutter_assets/assets/yunet.onnx").use { input ->
            model.outputStream().use { input.copyTo(it) }
        }
        FaceDetectorYN.create(model.path, "", Size(640.0, 640.0), 0.8f)
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "dermis/photo")
            .setMethodCallHandler { call, result ->
                when {
                    pending != null -> result.error("busy", null, null)
                    call.method == "historyPath" -> {
                        result.success(File(noBackupFilesDir, "history").path)
                    }
                    call.method == "saveReport" -> {
                        val bytes = call.arguments as? ByteArray
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("input", null, null)
                        } else {
                            pending = result
                            pendingPdf = bytes
                            try {
                                startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "application/pdf"
                                    putExtra(Intent.EXTRA_TITLE, "Dermis-report.pdf")
                                }, 72)
                            } catch (e: Exception) {
                                pendingPdf = null
                                pending = null
                                result.error("save", null, null)
                            }
                        }
                    }
                    call.method == "classify" -> {
                        val rgb = call.arguments as? ByteArray
                        if (rgb == null || rgb.size != 512 * 512 * 3) {
                            result.error("input", null, null)
                        } else {
                            pending = result
                            background(result) { classify(rgb) }
                        }
                    }
                    call.method != "choose" -> result.notImplemented()
                    else -> {
                        pending = result
                        try {
                            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                type = "image/*"
                                addCategory(Intent.CATEGORY_OPENABLE)
                            }, 71)
                        } catch (e: Exception) {
                            pending = null
                            result.error("picker", null, null)
                        }
                    }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val pdf = pendingPdf
        if (requestCode != (if (pdf == null) 71 else 72)) return
        pendingPdf = null
        val reply = pending ?: return
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            pending = null
            reply.success(null)
            return
        }
        if (pdf == null) {
            background(reply) { analyze(uri) }
        } else {
            background(reply) {
                val stream = checkNotNull(contentResolver.openOutputStream(uri, "w"))
                stream.use { it.write(pdf) }
                true
            }
        }
    }

    private fun background(reply: MethodChannel.Result, work: () -> Any) {
        thread {
            val outcome = runCatching(work)
            runOnUiThread {
                pending = null
                if (!isDestroyed) outcome.fold(
                    { reply.success(it) },
                    { reply.error("analysis", null, null) }
                )
            }
        }
    }

    private fun classify(rgb: ByteArray): Map<String, List<Double>> {
        val source = Mat(512, 512, CvType.CV_8UC3)
        val resized = Mat()
        val count = 384 * 384
        val input = FloatArray(3 * count)
        try {
            source.put(0, 0, rgb)
            Imgproc.resize(source, resized, Size(384.0, 384.0), 0.0, 0.0, Imgproc.INTER_LINEAR)
            val bytes = ByteArray(input.size)
            check(resized.get(0, 0, bytes) == bytes.size)
            for (p in 0 until count) {
                for (c in 0..2) {
                    input[c * count + p] = (bytes[p * 3 + c].toInt() and 255) / 127.5f - 1f
                }
            }
        } finally {
            source.release()
            resized.release()
        }
        return mapOf("acne" to 5, "wrinkles" to 2).mapValues { (name, classes) ->
            infer(name, "pixels", input, 384) { output ->
                val values = (output.value as Array<*>).single() as FloatArray
                check(values.size == classes && values.all { it.isFinite() })
                values.map { it.toDouble() }
            }
        }
    }

    private fun <T> infer(name: String, key: String, input: FloatArray, side: Long,
                          read: (OnnxTensor) -> T): T {
        val env = OrtEnvironment.getEnvironment()
        val shape = longArrayOf(1, 3, side, side)
        // Stream one network at a time through the private cache.
        val file = File.createTempFile("dermis", ".onnx", cacheDir)
        try {
            assets.open("flutter_assets/assets/$name.onnx").use { stream ->
                file.outputStream().use { stream.copyTo(it) }
            }
            OnnxTensor.createTensor(env, FloatBuffer.wrap(input), shape).use { tensor ->
                OrtSession.SessionOptions().use { options ->
                    options.setIntraOpNumThreads(2)
                    env.createSession(file.path, options).use { session ->
                        session.run(mapOf(key to tensor)).use { output ->
                            return read(output[0] as OnnxTensor)
                        }
                    }
                }
            }
        } finally {
            file.delete()
        }
    }

    private fun quality(bgr: Mat, faces: Mat): List<Double> {
        if (faces.rows() != 1) return emptyList()
        val x = faces.get(0, 0)[0]
        val y = faces.get(0, 1)[0]
        val w = faces.get(0, 2)[0]
        val h = faces.get(0, 3)[0]
        val left = (x + 0.1 * w).toInt().coerceAtLeast(0)
        val top = (y + 0.1 * h).toInt().coerceAtLeast(0)
        val right = (x + 0.9 * w).toInt().coerceAtMost(bgr.cols())
        val bottom = (y + 0.9 * h).toInt().coerceAtMost(bgr.rows())
        if (right <= left || bottom <= top) return emptyList()
        val crop = bgr.submat(Rect(left, top, right - left, bottom - top))
        val gray = Mat()
        val edges = Mat()
        val mean = MatOfDouble()
        val deviation = MatOfDouble()
        try {
            Imgproc.cvtColor(crop, gray, Imgproc.COLOR_BGR2GRAY)
            Imgproc.resize(gray, gray, Size(160.0, 160.0), 0.0, 0.0, Imgproc.INTER_AREA)
            Imgproc.Laplacian(gray, edges, CvType.CV_32F)
            Core.meanStdDev(edges, mean, deviation)
            val sigma = deviation.toArray()[0]
            return listOf(Core.mean(gray).`val`[0], sigma * sigma)
        } finally {
            deviation.release()
            mean.release()
            edges.release()
            gray.release()
            crop.release()
        }
    }

    private fun skinMask(rgb: ByteArray): ByteArray {
        val count = 512 * 512
        val mean = floatArrayOf(.485f, .456f, .406f)
        val std = floatArrayOf(.229f, .224f, .225f)
        val input = FloatArray(3 * count)
        for (c in 0..2) {
            for (p in 0 until count) {
                val value = (rgb[3 * p + c].toInt() and 255) / 255f
                input[c * count + p] = (value - mean[c]) / std[c]
            }
        }
        return infer("bisenet", "input", input, 512) { output ->
            check(output.info.shape.contentEquals(longArrayOf(1, 512, 512)))
            val labels = output.byteBuffer
            check(labels.remaining() == count)
            ByteArray(count) {
                val label = labels.get().toInt()
                check(label in 0..18)
                // BiSeNet separates nose (10) from face skin (1).
                if (label == 1 || label == 10) 1 else 0
            }
        }
    }

    private fun preview(source: Bitmap): ByteArray {
        val scale = (1536.0 / max(source.width, source.height)).coerceAtMost(1.0)
        val image = Bitmap.createScaledBitmap(source, max(1, (source.width * scale).toInt()),
            max(1, (source.height * scale).toInt()), true)
        try {
            val stream = ByteArrayOutputStream()
            check(image.compress(Bitmap.CompressFormat.JPEG, 95, stream))
            return stream.toByteArray()
        } finally {
            if (image !== source) image.recycle()
        }
    }

    private fun analyze(uri: Uri): Map<String, Any> {
        val engine = detector
        val source = ImageDecoder.decodeBitmap(ImageDecoder.createSource(contentResolver, uri)) {
            decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.setTargetColorSpace(android.graphics.ColorSpace.get(android.graphics.ColorSpace.Named.SRGB))
            val scale = (3072.0 / max(info.size.width, info.size.height)).coerceAtMost(1.0)
            decoder.setTargetSize(max(1, (info.size.width * scale).toInt()),
                max(1, (info.size.height * scale).toInt()))
        }
        val scale = 640.0 / max(source.width, source.height)
        val bitmap = Bitmap.createScaledBitmap(source, max(1, (source.width * scale).toInt()),
            max(1, (source.height * scale).toInt()), true)
        val rgba = Mat()
        val bgr = Mat()
        val faces = Mat()
        try {
            Utils.bitmapToMat(bitmap, rgba)
            Imgproc.cvtColor(rgba, bgr, Imgproc.COLOR_RGBA2BGR)
            engine.setInputSize(bgr.size())
            engine.detect(bgr, faces)
            val bounds = mutableListOf<Double>()
            for (row in 0 until faces.rows()) {
                for (col in 0..3) {
                    val extent = if (col % 2 == 0) bitmap.width else bitmap.height
                    bounds.add(faces.get(row, col)[0] / extent)
                }
            }
            val points = if (faces.rows() == 1) {
                (4..13).map { faces.get(0, it)[0] }
            } else emptyList()
            val pixels = if (points.isEmpty()) ByteArray(0) else ByteArray(512 * 512 * 3)
            var gray = ByteArray(0)
            val mask = if (points.isEmpty()) ByteArray(0) else {
                val rgb = Mat()
                val small = Mat()
                val detail = Mat()
                try {
                    // Start from the decoded source, never the detector thumbnail.
                    Utils.bitmapToMat(source, rgba)
                    Imgproc.resize(rgba, small, Size(512.0, 512.0), 0.0, 0.0, Imgproc.INTER_AREA)
                    Imgproc.cvtColor(small, rgb, Imgproc.COLOR_RGBA2RGB)
                    check(rgb.get(0, 0, pixels) == pixels.size)
                    if (max(source.width, source.height) > 640) {
                        Imgproc.cvtColor(rgba, detail, Imgproc.COLOR_RGBA2GRAY)
                        gray = ByteArray(source.width * source.height)
                        check(detail.get(0, 0, gray) == gray.size)
                    }
                    rgba.release()
                    detail.release()
                    skinMask(pixels)
                } finally {
                    detail.release()
                    small.release()
                    rgb.release()
                }
            }
            return mapOf(
                "gray" to gray,
                "detailWidth" to source.width,
                "detailHeight" to source.height,
                "preview" to preview(source),
                "width" to bitmap.width,
                "height" to bitmap.height,
                "points" to points,
                "mask" to mask,
                "rgb" to pixels,
                "faces" to bounds,
                "quality" to quality(bgr, faces)
            )
        } finally {
            faces.release()
            bgr.release()
            rgba.release()
            bitmap.recycle()
            if (source !== bitmap) source.recycle()
        }
    }
}
