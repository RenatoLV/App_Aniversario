package cl.nuestrorincon.nuestro_rincon

import java.io.DataInputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.io.RandomAccessFile
import java.util.zip.GZIPInputStream

/**
 * Arma el APK nuevo con el instalado más un parche de `tool/update_patch.cjs`.
 * No valida el contenido: quien llama debe comparar el SHA-256 del resultado.
 */
object UpdatePatch {
    private const val MAGIC = "AVMPATCH1"
    private const val MAX_DATA = 1 shl 20
    private const val MAX_TOTAL = 1_500_000_000L

    /** [onProgress] recibe los bytes escritos y devuelve `false` para cancelar. */
    fun apply(oldApk: File, patch: InputStream, out: OutputStream, onProgress: (Long, Long) -> Boolean): Boolean =
        DataInputStream(GZIPInputStream(patch, 64 * 1024)).use { build(oldApk, it, out, onProgress) }

    /** Lo que pesará el APK armado; se lee sin descomprimir el resto. */
    fun targetSize(patch: InputStream): Long = DataInputStream(GZIPInputStream(patch)).use(::header)

    private fun header(input: DataInputStream): Long {
        val magic = ByteArray(MAGIC.length).also(input::readFully)
        if (String(magic, Charsets.US_ASCII) != MAGIC) throw IOException("Parche inválido")
        val total = input.readLong()
        if (total !in 1L..MAX_TOTAL) throw IOException("Parche inválido")
        return total
    }

    private fun build(oldApk: File, input: DataInputStream, out: OutputStream, onProgress: (Long, Long) -> Boolean): Boolean {
        val total = header(input)
        var written = 0L
        val buffer = ByteArray(256 * 1024)
        RandomAccessFile(oldApk, "r").use { old ->
            fun write(size: Int): Boolean {
                out.write(buffer, 0, size)
                written += size
                return onProgress(written, total)
            }
            while (true) {
                when (input.readByte().toInt()) {
                    0 -> break
                    1 -> {
                        val start = input.readLong()
                        var left = input.readLong()
                        if (start < 0 || left < 0 || left > old.length() - start || left > total - written) {
                            throw IOException("Parche inválido")
                        }
                        old.seek(start)
                        while (left > 0) {
                            val size = minOf(left, buffer.size.toLong()).toInt()
                            old.readFully(buffer, 0, size)
                            if (!write(size)) return false
                            left -= size
                        }
                    }
                    2 -> {
                        var left = input.readInt()
                        if (left < 0 || left > MAX_DATA || left > total - written) throw IOException("Parche inválido")
                        while (left > 0) {
                            val size = minOf(left, buffer.size)
                            input.readFully(buffer, 0, size)
                            if (!write(size)) return false
                            left -= size
                        }
                    }
                    else -> throw IOException("Parche inválido")
                }
            }
        }
        if (written != total) throw IOException("Parche incompleto")
        return true
    }
}
