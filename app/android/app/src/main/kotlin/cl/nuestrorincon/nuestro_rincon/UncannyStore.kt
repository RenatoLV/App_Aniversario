package cl.nuestrorincon.nuestro_rincon

import android.content.Context
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.security.MessageDigest
import org.json.JSONObject

/** El paquete original de Golf, tal como lo describe `tool/uncanny_pack.json`. */
data class UncannyPack(val bytes: Long, val sha256: String, val url: String) {
    init {
        require(bytes > 0) { "Tamaño inválido" }
        require(UpdateSecurity.isValidSha256(sha256)) { "SHA-256 inválido" }
        require(UpdateSecurity.isValidPackUrl(url)) { "Descarga no válida" }
    }

    companion object {
        fun parse(json: String) = JSONObject(json).let {
            UncannyPack(it.getLong("bytes"), it.getString("sha256").lowercase(), it.getString("url"))
        }
    }
}

/**
 * Guarda el paquete de Golf en [dir], fuera del APK y del caché: sobrevive a las
 * actualizaciones y solo se borra si la persona lo pide.
 */
class UncannyStore(
    private val dir: File,
    val pack: UncannyPack,
    private val freeSpace: () -> Long = { dir.usableSpace },
) {
    val file = File(dir, "uncanny-mobile.pck")
    private val part = File(dir, "uncanny-mobile.pck.part")
    private val seal = File(dir, "uncanny-mobile.ok")

    /** What the server answered: all of it, or only what was missing. */
    class Remote(val stream: InputStream, val length: Long, val resumed: Boolean)
    class NoSpace(val needed: Long) : IOException("Falta espacio")
    class Damaged : IOException("El SHA-256 no coincide")
    enum class Stage { DOWNLOADING, VERIFYING }

    /** Bytes already here from a download that did not finish. */
    val partial get() = if (part.exists()) part.length().coerceAtMost(pack.bytes) else 0L

    /**
     * Reading 528 MB each time the game opens would take seconds: the hash is
     * checked once and the seal ties it to this very file.
     */
    fun isReady() = try {
        file.length() == pack.bytes && seal.isFile && seal.readText() == sealText()
    } catch (_: IOException) {
        false
    }

    private fun sealText() = "${pack.sha256} ${pack.bytes} ${file.lastModified()}"

    fun remove() {
        // The seal goes first: a file without it is never opened.
        for (old in listOf(seal, file, part)) {
            if (old.exists() && !old.delete()) throw IOException("No se pudo borrar ${old.name}")
        }
    }

    /**
     * Downloads what is missing, checks it and only then puts it in place.
     * Returns `false` if cancelled. What was received stays for the next try,
     * unless it turns out to be damaged.
     */
    fun download(
        cancelled: () -> Boolean,
        open: (from: Long) -> Remote,
        onProgress: (Stage, Long) -> Unit,
    ): Boolean {
        if (isReady()) return true
        if (!dir.isDirectory && !dir.mkdirs()) throw IOException("No se pudo crear la carpeta")
        seal.delete()
        if (file.exists()) {
            // Closed between the rename and the seal, or a pack of another version.
            part.delete()
            if (!file.renameTo(part)) file.delete()
        }
        if (part.length() > pack.bytes) part.delete()
        if (part.length() < pack.bytes && !receive(cancelled, open, onProgress)) return false
        if (part.length() != pack.bytes) throw IOException("Descarga incompleta")
        val hash = hash(cancelled) { onProgress(Stage.VERIFYING, it) } ?: return false
        if (hash != pack.sha256) {
            part.delete()
            throw Damaged()
        }
        if (!part.renameTo(file)) throw IOException("No se pudo guardar")
        seal.writeText(sealText())
        return true
    }

    private fun receive(cancelled: () -> Boolean, open: (Long) -> Remote, onProgress: (Stage, Long) -> Unit): Boolean {
        var have = part.length()
        val needed = pack.bytes - have + ReleaseDownload.SPARE_BYTES
        if (freeSpace() < needed) throw NoSpace(needed)
        onProgress(Stage.DOWNLOADING, have)
        val remote = open(have)
        remote.stream.use { input ->
            if (!remote.resumed) have = 0
            if (remote.length >= 0 && have + remote.length != pack.bytes) throw IOException("Tamaño inesperado")
            FileOutputStream(part, remote.resumed).use { out ->
                val buffer = ByteArray(ReleaseDownload.BUFFER_BYTES)
                while (true) {
                    if (cancelled()) return false
                    val n = input.read(buffer)
                    if (n < 0) break
                    if (have + n > pack.bytes) throw IOException("Tamaño inesperado")
                    out.write(buffer, 0, n)
                    have += n
                    onProgress(Stage.DOWNLOADING, have)
                }
                out.fd.sync()
            }
        }
        return true
    }

    private fun hash(cancelled: () -> Boolean, onRead: (Long) -> Unit): String? {
        val digest = MessageDigest.getInstance("SHA-256")
        var done = 0L
        part.inputStream().use { input ->
            val buffer = ByteArray(ReleaseDownload.BUFFER_BYTES)
            while (true) {
                if (cancelled()) return null
                val n = input.read(buffer)
                if (n < 0) break
                digest.update(buffer, 0, n)
                done += n
                onRead(done)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    companion object {
        /** El manifiesto llega al APK copiado de `tool/uncanny_pack.json` al compilar. */
        fun of(context: Context) = UncannyStore(
            File(context.filesDir, "uncanny"),
            UncannyPack.parse(context.assets.open("uncanny/uncanny_pack.json").bufferedReader().use { it.readText() }),
        )
    }
}
