package cl.nuestrorincon.nuestro_rincon

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.EventChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.DigestOutputStream
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

object UpdateSecurity {
    const val RELEASE_PREFIX = "https://github.com/RenatoLV/App_Aniversario/releases/download/"

    fun isValidDownloadUrl(url: String?): Boolean {
        if (url == null) return false
        return url.startsWith(RELEASE_PREFIX) && url.endsWith(".apk")
    }

    fun isValidPatchUrl(url: String?): Boolean =
        url != null && url.startsWith(RELEASE_PREFIX) && url.endsWith(".patch")

    fun isValidSha256(hash: String?): Boolean {
        if (hash.isNullOrEmpty()) return true
        return hash.length == 64 && hash.all { it in '0'..'9' || it in 'a'..'f' || it in 'A'..'F' }
    }

    fun sha256Hex(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buf = ByteArray(16 * 1024)
            while (true) {
                val read = input.read(buf)
                if (read <= 0) break
                digest.update(buf, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }
}

class AppUpdater(private val context: Context) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val cancelled = AtomicBoolean(false)
    @Volatile
    private var progressSink: EventChannel.EventSink? = null

    fun setProgressSink(sink: EventChannel.EventSink?) {
        progressSink = sink
    }

    fun canRequestPackageInstalls(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || context.packageManager.canRequestPackageInstalls()

    fun openInstallPermissionSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val intent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${context.packageName}"),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
        }
    }

    fun startDownload(url: String, expectedSha256: String?) {
        require(UpdateSecurity.isValidDownloadUrl(url)) { "Descarga no válida" }
        require(UpdateSecurity.isValidSha256(expectedSha256)) { "SHA-256 inválido" }
        cancelled.set(false)
        worker.execute {
            val dir = File(context.cacheDir, "updates").apply { mkdirs() }
            val temp = File(dir, "update.apk.part")
            val dest = File(dir, "update.apk")
            temp.delete()
            var conn: HttpURLConnection? = null
            try {
                emit(mapOf("stage" to "connecting", "progress" to 0.0, "received" to 0L, "total" to -1L))
                conn = openHttpsWithRedirects(url)
                val total = conn.contentLengthLong
                val digest = MessageDigest.getInstance("SHA-256")
                var received = 0L
                var lastEmit = 0L

                conn.inputStream.use { input ->
                    FileOutputStream(temp).use { out ->
                        val buffer = ByteArray(16 * 1024)
                        while (true) {
                            if (cancelled.get()) {
                                temp.delete()
                                emit(mapOf("stage" to "cancelled"))
                                return@execute
                            }
                            val n = input.read(buffer)
                            if (n < 0) break
                            out.write(buffer, 0, n)
                            digest.update(buffer, 0, n)
                            received += n
                            val now = System.currentTimeMillis()
                            if (now - lastEmit >= 75) {
                                lastEmit = now
                                val ratio = if (total > 0) (received.toDouble() / total).coerceIn(0.0, 1.0) else null
                                emit(
                                    mapOf(
                                        "stage" to "downloading",
                                        "received" to received,
                                        "total" to total,
                                        "progress" to (ratio ?: 0.0),
                                        "indeterminate" to (ratio == null),
                                    ),
                                )
                            }
                        }
                        out.flush()
                    }
                }

                if (cancelled.get()) {
                    temp.delete()
                    emit(mapOf("stage" to "cancelled"))
                    return@execute
                }

                if (received < 100_000L) {
                    temp.delete()
                    emit(mapOf("stage" to "error", "message" to "La descarga quedó incompleta."))
                    return@execute
                }

                emit(mapOf("stage" to "verifying", "progress" to 1.0, "received" to received, "total" to total))
                val actualHash = digest.digest().joinToString("") { "%02x".format(it) }
                if (!expectedSha256.isNullOrEmpty() && !actualHash.equals(expectedSha256, ignoreCase = true)) {
                    temp.delete()
                    emit(mapOf("stage" to "error", "message" to "La verificación de integridad SHA-256 no coincidió."))
                    return@execute
                }

                if (dest.exists()) dest.delete()
                if (!temp.renameTo(dest)) {
                    temp.copyTo(dest, overwrite = true)
                    temp.delete()
                }
                emit(mapOf("stage" to "ready", "path" to dest.absolutePath, "sha256" to actualHash))
            } catch (_: Exception) {
                temp.delete()
                if (!cancelled.get()) {
                    emit(mapOf("stage" to "error", "message" to "No pudimos completar la descarga desde GitHub."))
                }
            } finally {
                conn?.disconnect()
            }
        }
    }

    /**
     * Descarga solo los cambios y arma el APK nuevo con el que ya está instalado.
     * Si el resultado no es idéntico al publicado emite `patchFailed`, y la app
     * ofrece la descarga completa.
     */
    fun startPatch(url: String, expectedSha256: String) {
        require(UpdateSecurity.isValidPatchUrl(url)) { "Descarga no válida" }
        require(expectedSha256.isNotEmpty() && UpdateSecurity.isValidSha256(expectedSha256)) { "SHA-256 inválido" }
        cancelled.set(false)
        worker.execute {
            val dir = File(context.cacheDir, "updates").apply { mkdirs() }
            val patch = File(dir, "update.patch")
            val temp = File(dir, "update.apk.part")
            val dest = File(dir, "update.apk")
            // El APK de la actualización anterior ocupa cientos de MB.
            temp.delete()
            dest.delete()
            try {
                emit(mapOf("stage" to "connecting"))
                if (!downloadPatch(url, patch)) {
                    emit(mapOf("stage" to "cancelled"))
                    return@execute
                }
            } catch (_: Exception) {
                patch.delete()
                emit(mapOf("stage" to if (cancelled.get()) "cancelled" else "error", "message" to "No pudimos descargar los cambios desde GitHub."))
                return@execute
            }
            try {
                val installed = File(context.applicationInfo.sourceDir)
                val needed = installed.length() + 50_000_000L
                if (dir.usableSpace < needed) {
                    emit(
                        mapOf(
                            "stage" to "error",
                            "message" to "Falta espacio para armar la actualización. Deja libres unos ${needed / 1_000_000} MB y vuelve a intentarlo.",
                        ),
                    )
                    return@execute
                }
                val digest = MessageDigest.getInstance("SHA-256")
                var lastEmit = 0L
                val finished = DigestOutputStream(FileOutputStream(temp), digest).use { out ->
                    UpdatePatch.apply(installed, patch.inputStream(), out) { written, total ->
                        val now = System.currentTimeMillis()
                        if (now - lastEmit >= 75) {
                            lastEmit = now
                            emit(mapOf("stage" to "building", "progress" to written.toDouble() / total))
                        }
                        !cancelled.get()
                    }
                }
                if (!finished) {
                    emit(mapOf("stage" to "cancelled"))
                    return@execute
                }
                val actual = digest.digest().joinToString("") { "%02x".format(it) }
                if (!actual.equals(expectedSha256, ignoreCase = true) || !temp.renameTo(dest)) {
                    emit(mapOf("stage" to "patchFailed"))
                    return@execute
                }
                emit(mapOf("stage" to "ready", "path" to dest.absolutePath, "sha256" to actual))
            } catch (_: Exception) {
                emit(mapOf("stage" to if (cancelled.get()) "cancelled" else "patchFailed"))
            } finally {
                patch.delete()
                temp.delete()
            }
        }
    }

    /** Devuelve `false` si la persona canceló. */
    private fun downloadPatch(url: String, file: File): Boolean {
        val conn = openHttpsWithRedirects(url)
        try {
            val total = conn.contentLengthLong
            var received = 0L
            var lastEmit = 0L
            conn.inputStream.use { input ->
                FileOutputStream(file).use { out ->
                    val buffer = ByteArray(16 * 1024)
                    while (true) {
                        if (cancelled.get()) {
                            file.delete()
                            return false
                        }
                        val n = input.read(buffer)
                        if (n < 0) break
                        out.write(buffer, 0, n)
                        received += n
                        val now = System.currentTimeMillis()
                        if (now - lastEmit >= 75) {
                            lastEmit = now
                            emit(
                                mapOf(
                                    "stage" to "downloading",
                                    "received" to received,
                                    "total" to total,
                                    "progress" to if (total > 0) received.toDouble() / total else 0.0,
                                    "indeterminate" to (total <= 0),
                                ),
                            )
                        }
                    }
                }
            }
            if (total > 0 && received != total) throw java.io.IOException("Descarga incompleta")
            return true
        } finally {
            conn.disconnect()
        }
    }

    fun cancelDownload() {
        cancelled.set(true)
    }

    fun installApk(): String {
        val apk = File(File(context.cacheDir, "updates"), "update.apk")
        if (!apk.exists() || apk.length() < 100_000L) {
            return "missing"
        }
        if (!canRequestPackageInstalls()) {
            return "permission"
        }
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.updates.fileprovider", apk)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
        return "started"
    }

    fun dispose() {
        cancelled.set(true)
        worker.shutdownNow()
    }

    private fun openHttpsWithRedirects(initialUrl: String): HttpURLConnection {
        var currentUrl = initialUrl
        for (hop in 0..6) {
            val parsed = URL(currentUrl)
            require(parsed.protocol.equals("https", ignoreCase = true)) { "Solo se permiten descargas HTTPS" }
            val conn = (parsed.openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 15_000
                readTimeout = 30_000
                setRequestProperty("Accept", "application/octet-stream")
            }
            val code = conn.responseCode
            if (code in 300..399) {
                val location = conn.getHeaderField("Location")
                conn.disconnect()
                require(!location.isNullOrBlank()) { "Redirección vacía" }
                currentUrl = URL(parsed, location).toString()
                continue
            }
            require(code in 200..299) { "Error HTTP $code" }
            return conn
        }
        throw IllegalStateException("Demasiadas redirecciones")
    }

    private fun emit(event: Map<String, Any>) {
        mainHandler.post { progressSink?.success(event) }
    }
}
