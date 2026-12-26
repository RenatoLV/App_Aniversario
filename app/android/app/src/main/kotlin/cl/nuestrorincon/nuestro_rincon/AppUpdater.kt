package cl.nuestrorincon.nuestro_rincon

import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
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

    // Tag and file only: no room for "..", "%2e" or a query.
    private val FILE = Regex("[A-Za-z0-9][\\w.+-]*/[A-Za-z0-9][\\w.+-]*")

    private fun isReleaseFile(url: String?, extension: String) =
        url != null && url.startsWith(RELEASE_PREFIX) && url.endsWith(extension) &&
            FILE.matches(url.substring(RELEASE_PREFIX.length))

    fun isValidDownloadUrl(url: String?): Boolean = isReleaseFile(url, ".apk")

    fun isValidPatchUrl(url: String?): Boolean = isReleaseFile(url, ".patch")

    /** GitHub entrega los archivos desde sus propios servidores. */
    fun isTrustedHop(url: URL): Boolean {
        val host = url.host.lowercase()
        return url.protocol.equals("https", ignoreCase = true) && url.userInfo == null &&
            (url.port == -1 || url.port == 443) &&
            (host == "github.com" || host.endsWith(".githubusercontent.com"))
    }

    fun isValidSha256(hash: String?): Boolean {
        if (hash == null) return false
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

    /** Cada descarga tiene su propia señal: cancelar una no revive otra anterior. */
    private class Job {
        val cancelled = AtomicBoolean(false)
        @Volatile var connection: HttpURLConnection? = null
    }
    @Volatile
    private var job = Job()

    private fun newJob(): Job {
        cancelDownload()
        return Job().also { job = it }
    }

    private val dir get() = File(context.cacheDir, "updates").apply { mkdirs() }

    /** Un APK ya instalado o a medias ocupa cientos de MB y nadie lo volverá a usar. */
    fun cleanUp() {
        worker.execute {
            try {
                File(dir, "update.apk.part").delete()
                File(dir, "update.patch").delete()
                val apk = File(dir, "update.apk")
                if (!apk.exists()) return@execute
                val packages = context.packageManager
                val saved = packages.getPackageArchiveInfo(apk.path, 0)
                if (saved == null || code(saved) <= code(packages.getPackageInfo(context.packageName, 0))) apk.delete()
            } catch (_: Exception) {
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun code(info: PackageInfo) =
        if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()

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
        val job = newJob()
        val cancelled = job.cancelled
        worker.execute {
            val temp = File(dir, "update.apk.part")
            val dest = File(dir, "update.apk")
            temp.delete()
            dest.delete()
            var conn: HttpURLConnection? = null
            try {
                emit(job, mapOf("stage" to "connecting", "progress" to 0.0, "received" to 0L, "total" to -1L))
                conn = openHttpsWithRedirects(url, job)
                val total = conn.contentLengthLong
                if (total > 0 && dir.usableSpace < total + SPARE_BYTES) {
                    emit(job, mapOf("stage" to "error", "message" to spaceMessage(total + SPARE_BYTES)))
                    return@execute
                }
                val digest = MessageDigest.getInstance("SHA-256")
                var received = 0L
                var lastEmit = 0L

                conn.inputStream.use { input ->
                    FileOutputStream(temp).use { out ->
                        val buffer = ByteArray(BUFFER_BYTES)
                        while (true) {
                            if (cancelled.get()) {
                                temp.delete()
                                emit(job, mapOf("stage" to "cancelled"))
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
                                    job,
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
                    emit(job, mapOf("stage" to "cancelled"))
                    return@execute
                }

                if (received < 100_000L || (total > 0 && received != total)) {
                    temp.delete()
                    emit(job, mapOf("stage" to "error", "message" to "La descarga quedó incompleta."))
                    return@execute
                }

                emit(job, mapOf("stage" to "verifying", "progress" to 1.0, "received" to received, "total" to total))
                val actualHash = digest.digest().joinToString("") { "%02x".format(it) }
                if (!actualHash.equals(expectedSha256, ignoreCase = true)) {
                    temp.delete()
                    emit(job, mapOf("stage" to "error", "message" to "La verificación de integridad SHA-256 no coincidió."))
                    return@execute
                }

                if (!temp.renameTo(dest)) {
                    temp.copyTo(dest, overwrite = true)
                    temp.delete()
                }
                emit(job, mapOf("stage" to "ready", "path" to dest.absolutePath, "sha256" to actualHash))
            } catch (_: Exception) {
                temp.delete()
                emit(
                    job,
                    if (cancelled.get()) mapOf("stage" to "cancelled")
                    else mapOf("stage" to "error", "message" to "No pudimos completar la descarga desde GitHub."),
                )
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
        require(UpdateSecurity.isValidSha256(expectedSha256)) { "SHA-256 inválido" }
        val job = newJob()
        val cancelled = job.cancelled
        worker.execute {
            val patch = File(dir, "update.patch")
            val temp = File(dir, "update.apk.part")
            val dest = File(dir, "update.apk")
            // El APK de la actualización anterior ocupa cientos de MB.
            temp.delete()
            dest.delete()
            try {
                emit(job, mapOf("stage" to "connecting"))
                if (!downloadPatch(url, patch, job)) {
                    emit(job, mapOf("stage" to "cancelled"))
                    return@execute
                }
            } catch (_: Exception) {
                patch.delete()
                emit(job, mapOf("stage" to if (cancelled.get()) "cancelled" else "error", "message" to "No pudimos descargar los cambios desde GitHub."))
                return@execute
            }
            try {
                val installed = File(context.applicationInfo.sourceDir)
                val needed = installed.length() + SPARE_BYTES
                if (dir.usableSpace < needed) {
                    emit(
                        job,
                        mapOf(
                            "stage" to "error",
                            "message" to spaceMessage(needed),
                        ),
                    )
                    return@execute
                }
                val digest = MessageDigest.getInstance("SHA-256")
                var lastEmit = 0L
                val finished = DigestOutputStream(FileOutputStream(temp).buffered(BUFFER_BYTES), digest).use { out ->
                    patch.inputStream().use { changes ->
                        UpdatePatch.apply(installed, changes, out) { written, total ->
                            val now = System.currentTimeMillis()
                            if (now - lastEmit >= 75) {
                                lastEmit = now
                                emit(job, mapOf("stage" to "building", "progress" to written.toDouble() / total))
                            }
                            !cancelled.get()
                        }
                    }
                }
                if (!finished) {
                    emit(job, mapOf("stage" to "cancelled"))
                    return@execute
                }
                val actual = digest.digest().joinToString("") { "%02x".format(it) }
                if (!actual.equals(expectedSha256, ignoreCase = true) || !temp.renameTo(dest)) {
                    emit(job, mapOf("stage" to "patchFailed"))
                    return@execute
                }
                emit(job, mapOf("stage" to "ready", "path" to dest.absolutePath, "sha256" to actual))
            } catch (_: Exception) {
                emit(job, mapOf("stage" to if (cancelled.get()) "cancelled" else "patchFailed"))
            } finally {
                patch.delete()
                temp.delete()
            }
        }
    }

    /** Devuelve `false` si la persona canceló. */
    private fun downloadPatch(url: String, file: File, job: Job): Boolean {
        val conn = openHttpsWithRedirects(url, job)
        try {
            val total = conn.contentLengthLong
            var received = 0L
            var lastEmit = 0L
            conn.inputStream.use { input ->
                FileOutputStream(file).use { out ->
                    val buffer = ByteArray(BUFFER_BYTES)
                    while (true) {
                        if (job.cancelled.get()) {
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
                                job,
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
        val current = job
        current.cancelled.set(true)
        // A stalled read would otherwise wait for its 30 s limit.
        val connection = current.connection ?: return
        Thread { connection.disconnect() }.start()
    }

    private fun spaceMessage(needed: Long) =
        "Falta espacio para la actualización. Deja libres unos ${needed / 1_000_000} MB y vuelve a intentarlo."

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
        cancelDownload()
        worker.shutdownNow()
    }

    private fun openHttpsWithRedirects(initialUrl: String, job: Job): HttpURLConnection {
        var currentUrl = initialUrl
        for (hop in 0..6) {
            val parsed = URL(currentUrl)
            require(UpdateSecurity.isTrustedHop(parsed)) { "Solo se permiten descargas de GitHub" }
            val conn = (parsed.openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 15_000
                readTimeout = 30_000
                setRequestProperty("Accept", "application/octet-stream")
            }
            job.connection = conn
            if (job.cancelled.get()) throw java.io.IOException("Cancelada")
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

    /** Una descarga ya reemplazada no puede avisar sobre la nueva. */
    private fun emit(from: Job, event: Map<String, Any>) {
        mainHandler.post { if (from === job) progressSink?.success(event) }
    }

    private companion object {
        const val SPARE_BYTES = 50_000_000L
        const val BUFFER_BYTES = 256 * 1024
    }
}
