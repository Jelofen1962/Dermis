package com.jelofen.dermis

import android.content.Context
import java.io.File
import java.net.URL
import java.security.MessageDigest
import javax.net.ssl.HttpsURLConnection
import org.json.JSONObject

// Metadata is signed with the app. Only known files ever reach the runtime.
class ModelPack(context: Context) {
    private val meta = JSONObject(context.assets.open("flutter_assets/assets/pack.json")
        .bufferedReader().use { it.readText() })
    private val files = meta.getJSONObject("files")
    private val names = files.keys().asSequence().toSet()
    private val bytes = meta.getLong("bytes")
    private val sizes = names.associateWith { files.getJSONObject(it).getLong("size") }
    private val hashes = names.associateWith { files.getJSONObject(it).getString("sha256") }
    private val installedBytes = sizes.values.sum()
    private val prefs = context.getSharedPreferences("models", Context.MODE_PRIVATE)
    private val root = File(context.noBackupFilesDir, "models")
    private val folder = File(root, files.getJSONObject("segformer.onnx").getString("sha256").take(16) +
        "-" + sha(files.toString().toByteArray()).take(16))
    @Volatile private var progress = -1
    @Volatile private var cancelled = false
    @Volatile private var connection: HttpsURLConnection? = null
    private fun hex(data: ByteArray) = data.joinToString("") { "%02x".format(it) }
    private fun sha(data: ByteArray) = hex(MessageDigest.getInstance("SHA-256").digest(data))
    fun installed() = names.all {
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
            remote.inputStream.use { input ->
                ModelArchive.unpack(input, temp, bytes, meta.getString("sha256"), sizes, hashes) {
                    check(!cancelled)
                    progress = it
                }
            }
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

}
