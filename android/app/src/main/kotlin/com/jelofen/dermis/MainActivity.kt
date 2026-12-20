package com.jelofen.dermis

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
                    call.method != "choose" -> result.notImplemented()
                    pending != null -> result.error("busy", null, null)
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
        if (requestCode != 71) return
        val reply = pending ?: return
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            pending = null
            reply.success(null)
            return
        }
        thread {
            val outcome = runCatching { analyze(uri) }
            runOnUiThread {
                pending = null
                if (!isDestroyed) outcome.fold(
                    { reply.success(it) },
                    { reply.error("analysis", null, null) }
                )
            }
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

    private fun skinPixels(bgr: Mat): ByteArray {
        val small = Mat()
        try {
            Imgproc.resize(bgr, small, Size(256.0, 256.0), 0.0, 0.0, Imgproc.INTER_AREA)
            Imgproc.cvtColor(small, small, Imgproc.COLOR_BGR2YCrCb)
            val pixels = ByteArray(256 * 256 * 3)
            check(small.get(0, 0, pixels) == pixels.size)
            return pixels
        } finally {
            small.release()
        }
    }

    private fun analyze(uri: Uri): Map<String, Any> {
        val engine = detector
        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(contentResolver, uri)) {
            decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val scale = 640.0 / max(info.size.width, info.size.height)
            decoder.setTargetSize(max(1, (info.size.width * scale).toInt()),
                max(1, (info.size.height * scale).toInt()))
        }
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
            val stream = ByteArrayOutputStream()
            check(bitmap.compress(Bitmap.CompressFormat.JPEG, 90, stream))
            return mapOf(
                "preview" to stream.toByteArray(),
                "width" to bitmap.width,
                "height" to bitmap.height,
                "points" to points,
                "pixels" to if (points.isEmpty()) ByteArray(0) else skinPixels(bgr),
                "faces" to bounds,
                "quality" to quality(bgr, faces)
            )
        } finally {
            faces.release()
            bgr.release()
            rgba.release()
            bitmap.recycle()
        }
    }
}
