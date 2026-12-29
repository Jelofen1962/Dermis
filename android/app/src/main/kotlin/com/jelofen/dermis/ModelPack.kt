package com.jelofen.dermis

import android.content.Context
import java.io.File
import java.io.InputStream
import java.net.URL
import java.security.DigestInputStream
import java.security.MessageDigest
import java.util.zip.ZipInputStream
import javax.net.ssl.HttpsURLConnection
import org.json.JSONObject

// Metadata is signed with the app. Only known files ever reach the runtime.
class ModelPack(context: Context) {
    private val meta = JSONObject(context.assets.open("flutter_assets/assets/pack.json")
        .bufferedReader().use { it.readText() })
    private val files = meta.getJSONObject("files")
    private val names = files.keys().asSequence().toSet()
    private val bytes = meta.getLong("bytes")
    private val installedBytes = names.sumOf { files.getJSONObject(it).getLong("size") }
    private val prefs = context.getSharedPreferences("models", Context.MODE_PRIVATE)
    private val root = File(context.noBackupFilesDir, "models")
    private val folder = File(root, files.getJSONObject("segformer.onnx").getString("sha256").take(16) +
        "-" + sha(files.toString().toByteArray()).take(16))
    @Volatile private var progress = -1
    @Volatile private var cancelled = false
    @Volatile private var connection: HttpsURLConnection? = null
    private fun hex(data: ByteArray) = data.joinToString("") { "%02x".format(it) }
    private fun sha(data: ByteArray) = hex(MessageDigest.getInstance("SHA-256").digest(data))
    private fun installed() = names.all {
        File(folder, it).length() == files.getJSONObject(it).getLong("size")
    }
    private fun enabled() = prefs.getBoolean("enabled", true)
    fun ready() = enabled() && installed()
    fun file(name: String): File {
        check(enabled() && "$name.onnx" in names)
        return File(folder, "$name.onnx").also { check(it.isFile) }
    }

    fun status() = mapOf("installed" to installed(), "enabled" to enabled(),
        "bytes" to bytes, "space" to installedBytes, "progress" to progress)

    fun toggle(value: Boolean) {
        check(installed())
        prefs.edit().putBoolean("enabled", value).apply()
    }

    fun cancel() {
        cancelled = true
        val current = connection
        kotlin.concurrent.thread { current?.disconnect() }
    }

    @Synchronized fun download(): String {
        if (installed()) {
            toggle(true)
            return "ok"
        }
        cancelled = false
        progress = 0
        val temp = File(root, "partial")
        try {
            root.mkdirs()
            root.listFiles()?.forEach { it.deleteRecursively() }
            if (root.usableSpace < installedBytes + 32L * 1024 * 1024) return "space"
            check(temp.mkdir())
            val remote = URL(meta.getString("url")).openConnection() as HttpsURLConnection
            connection = remote
            remote.connectTimeout = 20000
            remote.readTimeout = 45000
            remote.setRequestProperty("Accept-Encoding", "identity")
            check(remote.responseCode == 200 && remote.url.protocol == "https")
            check(remote.contentLengthLong == -1L || remote.contentLengthLong == bytes)
            remote.inputStream.buffered(131072).use { input -> unpack(input, temp) }
            check(!cancelled && temp.renameTo(folder))
            toggle(true)
            return "ok"
        } catch (_: Exception) {
            return if (cancelled) "cancel" else "error"
        } finally {
            connection?.disconnect()
            connection = null
            temp.deleteRecursively()
            progress = -1
        }
    }

    private fun unpack(input: InputStream, temp: File) {
        val hash = MessageDigest.getInstance("SHA-256")
        var count = 0L
        val source = object : DigestInputStream(input, hash) {
            override fun read(b: ByteArray, off: Int, len: Int): Int {
                check(!cancelled)
                val n = super.read(b, off, len)
                if (n > 0) {
                    count += n
                    check(count <= bytes)
                    progress = (99 * count / bytes).toInt()
                }
                return n
            }
        }
        val remaining = names.toMutableSet()
        val buffer = ByteArray(65536)
        ZipInputStream(source.buffered(65536)).use { zip ->
            while (true) {
                val entry = zip.nextEntry ?: break
                val name = entry.name
                if (name !in names) {
                    check(name in setOf("LICENSE", "LICENSE-Skintelligent.txt", "NOTICE-Spatial.txt", "manifest.json"))
                    check(entry.size in 0L..1048576L)
                    zip.closeEntry()
                    continue
                }
                check(remaining.remove(name))
                val expected = files.getJSONObject(name)
                val length = expected.getLong("size")
                val digest = MessageDigest.getInstance("SHA-256")
                var written = 0L
                File(temp, name).outputStream().use { out ->
                    while (true) {
                        check(!cancelled)
                        val n = zip.read(buffer)
                        if (n < 0) break
                        written += n
                        check(written <= length)
                        digest.update(buffer, 0, n)
                        out.write(buffer, 0, n)
                    }
                }
                check(written == length && hex(digest.digest()) == expected.getString("sha256"))
            }
            // Include the central directory and trailing bytes in the archive digest.
            while (source.read(buffer, 0, buffer.size) >= 0) {}
            check(remaining.isEmpty() && count == bytes && hex(hash.digest()) == meta.getString("sha256"))
        }
    }
}
