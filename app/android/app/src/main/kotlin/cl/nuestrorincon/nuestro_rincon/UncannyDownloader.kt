package cl.nuestrorincon.nuestro_rincon

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import java.net.HttpURLConnection
import java.util.concurrent.Executors

/**
 * Baja el paquete de Golf y avisa el avance. Sigue aunque se cierre su pantalla;
 * si se cierra la app, la próxima vez continúa donde quedó.
 */
class UncannyDownloader(context: Context, private val onBusy: (Boolean) -> Unit) {
    val store by lazy { UncannyStore.of(context) }
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var sink: EventChannel.EventSink? = null

    /** Only the main thread changes it; not null while something is running. */
    private var job: DownloadJob? = null
    private var last = emptyMap<String, Any>()

    fun setProgressSink(value: EventChannel.EventSink?) {
        sink = value
    }

    fun status(): Map<String, Any> = mapOf(
        "installed" to (job == null && store.isReady()),
        "bytes" to store.pack.bytes,
        "received" to store.partial,
        "downloading" to (job != null),
    ) + if (job != null) last else emptyMap()

    fun start() {
        if (job != null) return
        val store = store
        val mine = DownloadJob()
        job = mine
        last = mapOf("stage" to "downloading", "received" to store.partial)
        onBusy(true)
        worker.execute {
            var lastEmit = 0L
            val end = try {
                val done = store.download(
                    cancelled = mine.cancelled::get,
                    open = { from ->
                        val conn = ReleaseDownload.open(store.pack.url, mine, from)
                        UncannyStore.Remote(
                            conn.inputStream, conn.contentLengthLong,
                            from > 0 && conn.responseCode == HttpURLConnection.HTTP_PARTIAL,
                        )
                    },
                ) { stage, bytes ->
                    val now = System.currentTimeMillis()
                    if (now - lastEmit >= 100) {
                        lastEmit = now
                        send(mine, mapOf("stage" to stage.name.lowercase(), "received" to bytes))
                    }
                }
                mapOf("stage" to if (done) "ready" else "cancelled")
            } catch (e: Exception) {
                if (mine.cancelled.get()) mapOf("stage" to "cancelled")
                else mapOf("stage" to "error", "message" to message(e))
            } finally {
                mine.connection?.disconnect()
            }
            send(mine, end + ("received" to store.partial), last = true)
        }
    }

    private fun message(e: Exception) = when (e) {
        is UncannyStore.NoSpace ->
            "Falta espacio en el teléfono. Deja libres unos ${(e.needed + 1_048_575) / 1_048_576} MB y vuelve a intentarlo."
        is UncannyStore.Damaged ->
            "El juego llegó dañado y lo borramos. Vuelve a descargarlo."
        else ->
            "Se cortó la descarga. Revisa tu conexión: lo que ya bajó queda guardado."
    }

    private fun send(from: DownloadJob, event: Map<String, Any>, last: Boolean = false) {
        main.post {
            if (from !== job) return@post
            if (last) {
                job = null
                onBusy(false)
            }
            this.last = event
            sink?.success(event)
        }
    }

    fun cancel() {
        job?.cancel()
    }

    fun remove() {
        check(job == null) { "Hay una descarga en curso" }
        store.remove()
    }

    fun dispose() {
        cancel()
        worker.shutdown()
    }
}
