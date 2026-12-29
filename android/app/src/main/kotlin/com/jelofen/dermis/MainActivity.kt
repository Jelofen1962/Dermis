package com.jelofen.dermis

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import java.nio.FloatBuffer
import android.app.ActivityManager
import android.os.PowerManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.IntentFilter
import android.view.WindowManager
import android.provider.MediaStore
import androidx.core.content.FileProvider
import android.content.ClipData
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

private const val GRID = 1024

class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    private val onlineCapture by lazy { File(cacheDir, "capture/online.jpg") }
    private var cameraUri: Uri? = null
    private val capture by lazy { File(cacheDir, "capture/scan.jpg") }
    @Volatile private var cancelled = false
    private var running = false
    private var permissionTimes: List<Int>? = null
    private val savingPower get() = getSystemService(PowerManager::class.java).isPowerSaveMode
    private val powerChange = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (running && savingPower) {
                cancelled = true
                channel.invokeMethod("powerStop", null)
                finishScan(true)
            }
        }
    }

    private fun progress(percent: Int) {
        check(!cancelled && !savingPower)
        runOnUiThread { if (running) channel.invokeMethod("progress", percent) }
    }

    // Hand the large arrays to the measurement isolate exactly once.
    private val scanData = java.util.concurrent.atomic.AtomicReference<Map<String, Any>?>(null)
    private var classifierInput: ByteArray? = null
    private var scanSource: Uri? = null

    private fun forget() {
        scanSource = null
        cameraUri?.let { revokeUriPermission(it, Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION) }
        cameraUri = null
        capture.delete()
    }

    private fun finishScan(discard: Boolean) {
        scanData.set(null)
        classifierInput = null
        if (running) {
            running = false
            unregisterReceiver(powerChange)
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            stopService(Intent(this, ScanService::class.java))
        }
        if (discard) forget()
    }

    override fun onDestroy() {
        cancelled = true
        closing = true
        pack.cancel()
        releaseModels()
        finishScan(true)
        super.onDestroy()
    }

    private fun reminders(times: List<Int>, reply: MethodChannel.Result) {
        if (times.any { it >= 0 } && android.os.Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission("android.permission.POST_NOTIFICATIONS") != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            pending = reply
            permissionTimes = times
            requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 82)
            return
        }
        val manager = getSystemService(android.app.NotificationManager::class.java)
        if (times.any { it >= 0 } && !manager.areNotificationsEnabled()) {
            reply.success(false)
            return
        }
        val editor = getSharedPreferences("alarms", MODE_PRIVATE).edit()
        times.forEachIndexed { i, value ->
            CareAlarm.schedule(this, i, value)
            editor.putInt(i.toString(), value)
        }
        editor.apply()
        reply.success(true)
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, permissions, grants)
        if (code != 82) return
        val reply = pending ?: return
        val times = permissionTimes ?: return
        pending = null
        permissionTimes = null
        if (grants.firstOrNull() == android.content.pm.PackageManager.PERMISSION_GRANTED) reminders(times, reply)
        else reply.success(false)
    }

    private var document: ByteArray? = null
    private var picker = 0
    private var pending: MethodChannel.Result? = null
    private val pack by lazy { ModelPack(applicationContext) }
    private val detector by lazy {
        check(OpenCVLoader.initLocal())
        FaceDetectorYN.create(pack.file("yunet").path, "", Size(640.0, 640.0), 0.8f)
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        onlineCapture.delete()
        capture.delete() // Remove a camera draft left by process death.
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "dermis/photo")
        channel
            .setMethodCallHandler { call, result ->
                when {
                    call.method == "cancelScan" || call.method == "endScan" -> {
                        cancelled = call.method == "cancelScan"
                        finishScan(cancelled || call.arguments == true)
                        result.success(null)
                    }
                    call.method == "powerSaver" -> result.success(savingPower)
                    call.method == "modelStatus" -> result.success(pack.status())
                    call.method == "cancelModels" -> {
                        pack.cancel()
                        result.success(null)
                    }
                    pending != null -> result.error("busy", null, null)
                    call.method == "downloadModels" && !running -> {
                        pending = result
                        background(result) { pack.download() }
                    }
                    call.method == "enableModels" && !running -> {
                        if (!pack.installed()) {
                            result.error("missing", null, null)
                        } else {
                            pack.toggle(call.arguments == true)
                            if (call.arguments != true) releaseModels()
                            result.success(pack.status())
                        }
                    }
                    (call.method == "camera" || call.method == "choose") && !pack.ready() ->
                        result.error("models", null, null)
                    call.method == "originalPhoto" -> {
                        val uri = scanSource
                        if (uri == null) {
                            result.error("no_photo", null, null)
                        } else {
                            pending = result
                            background(result) {
                                checkNotNull(contentResolver.openInputStream(uri)).use { stream ->
                                    val bytes = ByteArrayOutputStream()
                                    val chunk = ByteArray(65536)
                                    while (true) {
                                        val n = stream.read(chunk)
                                        if (n < 0) break
                                        require(bytes.size() + n <= 8 * 1024 * 1024)
                                        bytes.write(chunk, 0, n)
                                    }
                                    bytes.toByteArray()
                                }
                            }
                        }
                    }
                    call.method == "reminders" -> {
                        val times = (call.arguments as List<*>).map { it as Int }
                        require(times.size == 2 && times.all { it in -1..1439 })
                        reminders(times, result)
                    }
                    call.method == "avatar" -> pick(result, 74, Intent(Intent.ACTION_OPEN_DOCUMENT).apply { type = "image/*" })
                    (call.method == "choose" || call.method == "camera") && savingPower -> result.error("power", null, null)
                    call.method == "onlineGallery" -> pick(result, 76,
                        Intent(Intent.ACTION_OPEN_DOCUMENT).apply { type = "image/*" })
                    call.method == "onlineCamera" -> {
                        onlineCapture.parentFile!!.mkdirs()
                        val uri = FileProvider.getUriForFile(this, "$packageName.capture", onlineCapture)
                        pick(result, 77, Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                            putExtra(MediaStore.EXTRA_OUTPUT, uri)
                            clipData = ClipData.newRawUri("portrait", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                        })
                    }
                    call.method == "camera" -> {
                        forget()
                        capture.parentFile!!.mkdirs()
                        val uri = FileProvider.getUriForFile(this, "$packageName.capture", capture)
                        cameraUri = uri
                        pick(result, 75, Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                            putExtra(MediaStore.EXTRA_OUTPUT, uri)
                            clipData = ClipData.newRawUri("portrait", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                        })
                    }
                    call.method == "historyPath" -> {
                        result.success(File(noBackupFilesDir, "history").path)
                    }
                    call.method == "saveReport" -> {
                        val bytes = call.arguments as? ByteArray
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("input", null, null)
                        } else {
                            document = bytes
                            pick(result, 72, Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                type = "application/pdf"
                                putExtra(Intent.EXTRA_TITLE,
                                    "Dermis-report.pdf")
                            })
                        }
                    }
                    call.method == "forgetPhoto" -> {
                        forget()
                        result.success(null)
                    }
                    call.method == "takeScan" -> {
                        val data = scanData.getAndSet(null)
                        if (data == null || !running || cancelled) {
                            result.error("cancelled", null, null)
                        } else {
                            classifierInput = data["rgb"] as ByteArray
                            // MethodChannel.Result is thread safe. Encode off the platform thread.
                            thread { result.success(data) }
                        }
                    }
                    call.method == "classify" -> {
                        val rgb = classifierInput
                        classifierInput = null
                        if (rgb == null || rgb.size != GRID * GRID * 3) {
                            result.error("input", null, null)
                        } else {
                            pending = result
                            background(result) { progress(90); classify(rgb) }
                        }
                    }
                    call.method == "choose" -> {
                        pick(result, 71, Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            type = "image/*"
                        })
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun pick(reply: MethodChannel.Result, code: Int, intent: Intent) {
        pending = reply
        picker = code
        try {
            if (code != 75 && code != 77) intent.addCategory(Intent.CATEGORY_OPENABLE)
            startActivityForResult(intent, code)
        } catch (e: Exception) {
            pending = null
            document = null
            picker = 0
            reply.error("picker", null, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (picker == 0 || requestCode != picker) return
        val reply = pending ?: return
        val bytes = document
        document = null
        picker = 0
        val uri = when (requestCode) {
            75 -> cameraUri
            77 -> FileProvider.getUriForFile(this, "$packageName.capture", onlineCapture)
            else -> data?.data
        }
        if (resultCode != RESULT_OK || uri == null) {
            if (requestCode == 75) forget()
            if (requestCode == 77) onlineCapture.delete()
            pending = null
            reply.success(null)
            return
        }
        when (requestCode) {
            76, 77 -> background(reply) {
                try {
                    val image = ImageDecoder.decodeBitmap(ImageDecoder.createSource(contentResolver, uri)) { decoder, info, _ ->
                        val scale = minOf(1.0, 1600.0 / max(info.size.width, info.size.height))
                        decoder.setTargetSize(max(1, (info.size.width * scale).toInt()), max(1, (info.size.height * scale).toInt()))
                        decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                        decoder.setTargetColorSpace(android.graphics.ColorSpace.get(android.graphics.ColorSpace.Named.SRGB))
                    }
                    try { preview(image) } finally { image.recycle() }
                } finally {
                    if (requestCode == 77) {
                        revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                        onlineCapture.delete()
                    }
                }
            }
            74 -> background(reply) {
                val image = ImageDecoder.decodeBitmap(ImageDecoder.createSource(contentResolver, uri)) { decoder, info, _ ->
                    val scale = minOf(1.0, 512.0 / max(info.size.width, info.size.height))
                    decoder.setTargetSize(max(1, (info.size.width * scale).toInt()), max(1, (info.size.height * scale).toInt()))
                    decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                }
                try { preview(image) } finally { image.recycle() }
            }
            71, 75 -> {
                if (requestCode == 71) forget()
                if (savingPower) {
                    forget()
                    pending = null
                    reply.error("power", null, null)
                    return
                }
                cancelled = false
                try {
                    registerReceiver(powerChange, IntentFilter(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED))
                    running = true
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    startForegroundService(Intent(this, ScanService::class.java))
                    scanSource = uri
                    background(reply) {
                        val data = analyze(uri)
                        scanData.set(data)
                        if (cancelled) scanData.set(null)
                        true
                    }
                } catch (e: Exception) {
                    finishScan(true)
                    pending = null
                    reply.error("scan", null, null)
                }
            }
            72 -> background(reply) {
                val stream = checkNotNull(contentResolver.openOutputStream(uri, "wt"))
                stream.use { it.write(checkNotNull(bytes)) }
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
        val source = Mat(GRID, GRID, CvType.CV_8UC3)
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
        return withModel(name) { run(it, key, input, side, read) }
    }

    private fun <T> run(session: OrtSession, key: String, input: FloatArray, side: Long,
                        read: (OnnxTensor) -> T): T {
        val env = OrtEnvironment.getEnvironment()
        val shape = longArrayOf(1, 3, side, side)
        OnnxTensor.createTensor(env, FloatBuffer.wrap(input), shape).use { tensor ->
            session.run(mapOf(key to tensor)).use { output ->
                return read(output[0] as OnnxTensor)
            }
        }
    }

    private val warmSessions = mutableMapOf<String, OrtSession>()
    @Volatile private var closing = false

    private fun releaseModels() {
        thread {
            synchronized(warmSessions) {
                warmSessions.values.forEach { it.close() }
                warmSessions.clear()
            }
        }
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= android.content.ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW) releaseModels()
    }

    private fun <T> withModel(name: String, work: (OrtSession) -> T): T = synchronized(warmSessions) {
        check(!closing && !cancelled)
        val cached = warmSessions[name]
        if (cached != null) return@synchronized work(cached)
        val file = pack.file(name)
        val session = OrtSession.SessionOptions().use { options ->
            options.setIntraOpNumThreads(2)
            if (name == "segformer") {
                options.setCPUArenaAllocator(false)
                options.setMemoryPatternOptimization(false)
            }
            OrtEnvironment.getEnvironment().createSession(file.path, options)
        }
        if (name != "segformer" && file.length() <= 32L * 1024 * 1024 &&
            android.os.Process.is64Bit() && !getSystemService(ActivityManager::class.java).isLowRamDevice) {
            warmSessions[name] = session
            work(session)
        } else session.use(work)
    }

    // One session, one crop in memory at a time. Keep positions in the oriented
    // image frame so overlapping views can be filtered together on the worker.
    private fun spots(source: Bitmap, bounds: List<Double>): FloatArray = withModel("spots") { session ->
        val width = source.width
        val height = source.height
        val x0 = ((bounds[0] - .08 * bounds[2]) * width).toInt().coerceIn(0, width - 1)
        val y0 = ((bounds[1] - .15 * bounds[3]) * height).toInt().coerceIn(0, height - 1)
        val w = ((bounds[0] + 1.08 * bounds[2]) * width).toInt().coerceIn(x0 + 1, width) - x0
        val h = ((bounds[1] + 1.06 * bounds[3]) * height).toInt().coerceIn(y0 + 1, height) - y0
        val windows = mutableListOf(Rect(x0, y0, w, h))
        for (u in 0..1) for (v in 0..1) {
            windows.add(Rect(x0 + u * (w / 3), y0 + v * (h / 3), w - w / 3, h - h / 3))
        }
        val candidates = ArrayList<Float>()
        val tile = Bitmap.createBitmap(640, 640, Bitmap.Config.ARGB_8888)
        val canvas = android.graphics.Canvas(tile)
        val paint = android.graphics.Paint(android.graphics.Paint.FILTER_BITMAP_FLAG)
        val n = 640 * 640
        val rgb = IntArray(n)
        val input = FloatArray(n * 3)
        try {
            for ((view, crop) in windows.withIndex()) {
                progress(50 + view * 4)
                val scale = 640f / max(crop.width, crop.height)
                val dx = (640 - scale * crop.width) / 2
                val dy = (640 - scale * crop.height) / 2
                tile.eraseColor(android.graphics.Color.rgb(114, 114, 114))
                canvas.drawBitmap(source, android.graphics.Rect(crop.x, crop.y,
                    crop.x + crop.width, crop.y + crop.height),
                    android.graphics.RectF(dx, dy, 640 - dx, 640 - dy), paint)
                tile.getPixels(rgb, 0, 640, 0, 0, 640, 640)
                for (i in rgb.indices) {
                    input[i] = ((rgb[i] shr 16) and 255) / 255f
                    input[i+n] = ((rgb[i] shr 8) and 255) / 255f
                    input[i+2*n] = (rgb[i] and 255) / 255f
                }
                run(session, "images", input, 640) { output ->
                    check(output.info.shape.contentEquals(longArrayOf(1, 5, 8400)))
                    val data = output.floatBuffer
                    for (i in 0 until 8400) {
                        val score = data.get(33600 + i)
                        if (score < .15f) continue
                        val x = (data.get(i) - dx) / scale
                        val y = (data.get(8400+i) - dy) / scale
                        if (x < 0 || y < 0 || x >= crop.width || y >= crop.height) continue
                        candidates.add((x + crop.x) / width)
                        candidates.add((y + crop.y) / height)
                        candidates.add(data.get(16800+i) / scale / width)
                        candidates.add(data.get(25200+i) / scale / height)
                        candidates.add(score)
                        candidates.add(view.toFloat())
                    }
                }
            }
        } finally {
            tile.recycle()
        }
        candidates.toFloatArray()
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

    private fun skinMask(rgb: ByteArray, side: Int): ByteArray {
        val count = side * side
        val mean = floatArrayOf(.485f, .456f, .406f)
        val std = floatArrayOf(.229f, .224f, .225f)
        val input = FloatArray(3 * count)
        for (c in 0..2) {
            for (p in 0 until count) {
                val value = (rgb[3 * p + c].toInt() and 255) / 255f
                input[c * count + p] = (value - mean[c]) / std[c]
            }
        }
        return infer("segformer", "pixel_values", input, side.toLong()) { output ->
            check(output.info.shape.contentEquals(longArrayOf(1, 1024, 1024)))
            val labels = output.byteBuffer
            check(labels.remaining() == GRID * GRID)
            ByteArray(GRID * GRID) {
                val label = labels.get().toInt()
                check(label in 0..18)
                // Dart uses the eye labels for quality control and exports the raw mask.
                label.toByte()
            }
        }
    }

    private fun preview(source: Bitmap): ByteArray {
        val stream = ByteArrayOutputStream()
        check(source.compress(Bitmap.CompressFormat.JPEG, 96, stream))
        return stream.toByteArray()
    }

    private fun analyze(uri: Uri): Map<String, Any> {
        val started = android.os.SystemClock.elapsedRealtime()
        progress(12)
        val engine = detector
        var originalWidth = 0
        var originalHeight = 0
        val source = ImageDecoder.decodeBitmap(ImageDecoder.createSource(contentResolver, uri)) {
            decoder, info, _ ->
            originalWidth = info.size.width
            originalHeight = info.size.height
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.setTargetColorSpace(android.graphics.ColorSpace.get(android.graphics.ColorSpace.Named.SRGB))
            // Decode the document directly. Bound allocations for untrusted images.
            val longest = max(originalWidth, originalHeight)
            val pixels = originalWidth.toLong() * originalHeight
            val scale = minOf(1.0, 8192.0 / longest, kotlin.math.sqrt(24000000.0 / pixels))
            if (scale < 1.0) {
                decoder.setTargetSize(max(1, (originalWidth * scale).toInt()),
                    max(1, (originalHeight * scale).toInt()))
            }
        }
        val memory = ActivityManager.MemoryInfo()
        getSystemService(ActivityManager::class.java).getMemoryInfo(memory)
        val parser = if (android.os.Process.is64Bit() && !memory.lowMemory &&
            memory.availMem >= 3200L * 1024 * 1024) GRID else 512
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
            val pixels = if (points.isEmpty()) ByteArray(0) else ByteArray(GRID * GRID * 3)
            var gray = ByteArray(0)
            progress(32)
            val mask = if (points.isEmpty()) ByteArray(0) else {
                val rgb = Mat()
                val small = Mat()
                val detail = Mat()
                try {
                    // Start from the decoded source, never the detector thumbnail.
                    Utils.bitmapToMat(source, rgba)
                    Imgproc.resize(rgba, small, Size(GRID.toDouble(), GRID.toDouble()), 0.0, 0.0, Imgproc.INTER_AREA)
                    Imgproc.cvtColor(small, rgb, Imgproc.COLOR_RGBA2RGB)
                    check(rgb.get(0, 0, pixels) == pixels.size)
                    if (max(source.width, source.height) > 640) {
                        Imgproc.cvtColor(rgba, detail, Imgproc.COLOR_RGBA2GRAY)
                        gray = ByteArray(source.width * source.height)
                        check(detail.get(0, 0, gray) == gray.size)
                    }
                    rgba.release()
                    detail.release()
                    if (parser == GRID) skinMask(pixels, parser) else {
                        Imgproc.resize(rgb, small, Size(512.0, 512.0), 0.0, 0.0, Imgproc.INTER_AREA)
                        val compact = ByteArray(parser * parser * 3)
                        check(small.get(0, 0, compact) == compact.size)
                        skinMask(compact, parser)
                    }
                } finally {
                    detail.release()
                    small.release()
                    rgb.release()
                }
            }
            val detections = if (points.isEmpty()) null else try {
                spots(source, bounds)
            } catch (e: Exception) {
                null // An unavailable detector must not appear as a negative result.
            }
            progress(70)
            val portrait = preview(source)
            return mapOf(
                "originalWidth" to originalWidth,
                "originalHeight" to originalHeight,
                "parserSide" to parser,
                "spots" to (detections ?: FloatArray(0)),
                "detectorAvailable" to (detections != null),
                "nativeMs" to (android.os.SystemClock.elapsedRealtime() - started),
                "gray" to gray,
                "detailWidth" to source.width,
                "detailHeight" to source.height,
                "preview" to portrait,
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
