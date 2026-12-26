package cl.nuestrorincon.nuestro_rincon

import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.atomic.AtomicBoolean

/** Cada descarga tiene su propia señal: cancelar una no revive otra anterior. */
class DownloadJob {
    val cancelled = AtomicBoolean(false)

    @Volatile
    var connection: HttpURLConnection? = null

    fun cancel() {
        cancelled.set(true)
        // A stalled read would otherwise wait for its 30 s limit.
        val open = connection ?: return
        Thread { open.disconnect() }.start()
    }
}

/** Descargas desde GitHub Releases, compartidas por el actualizador y Golf. */
object ReleaseDownload {
    const val SPARE_BYTES = 50_000_000L
    const val BUFFER_BYTES = 256 * 1024

    /** Con [from] mayor que cero pide solo lo que falta; la respuesta 206 dice que aceptó. */
    fun open(initialUrl: String, job: DownloadJob, from: Long = 0): HttpURLConnection {
        var currentUrl = initialUrl
        for (hop in 0..6) {
            val parsed = URL(currentUrl)
            require(UpdateSecurity.isTrustedHop(parsed)) { "Solo se permiten descargas de GitHub" }
            val conn = (parsed.openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 15_000
                readTimeout = 30_000
                setRequestProperty("Accept", "application/octet-stream")
                if (from > 0) {
                    setRequestProperty("Range", "bytes=$from-")
                    // Compressed bytes could not be joined to the ones already here.
                    setRequestProperty("Accept-Encoding", "identity")
                }
            }
            job.connection = conn
            if (job.cancelled.get()) throw IOException("Cancelada")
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
}
