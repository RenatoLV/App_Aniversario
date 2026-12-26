package cl.nuestrorincon.nuestro_rincon

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.DataOutputStream
import java.io.File
import java.io.IOException
import java.util.zip.GZIPOutputStream
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class UpdatePatchTest {
    private fun patch(total: Long, write: DataOutputStream.() -> Unit): ByteArray {
        val bytes = ByteArrayOutputStream()
        DataOutputStream(GZIPOutputStream(bytes)).use {
            it.write("AVMPATCH1".toByteArray())
            it.writeLong(total)
            it.write()
        }
        return bytes.toByteArray()
    }

    private fun DataOutputStream.copy(start: Long, size: Long) { writeByte(1); writeLong(start); writeLong(size) }
    private fun DataOutputStream.data(text: String) { writeByte(2); writeInt(text.length); write(text.toByteArray()) }

    private fun build(old: String, patch: ByteArray, keepGoing: Boolean = true): String? {
        val file = File.createTempFile("anivermaru-old", ".apk")
        try {
            file.writeText(old)
            val out = ByteArrayOutputStream()
            val done = UpdatePatch.apply(file, ByteArrayInputStream(patch), out) { _, _ -> keepGoing }
            return if (done) out.toString() else null
        } finally {
            file.delete()
        }
    }

    @Test fun mixesInstalledBytesWithNewOnes() {
        val patch = patch(13) { copy(5, 5); data("-new-"); copy(0, 3); writeByte(0) }
        assertEquals("golf!-new-abc", build("abcdegolf!", patch))
        assertNull(build("abcdegolf!", patch, keepGoing = false))
    }

    @Test fun rejectsDamagedOrOutOfRangePatches() {
        val broken = listOf(
            patch(5) { copy(8, 5); writeByte(0) },
            patch(5) { copy(-1, 5); writeByte(0) },
            patch(2) { data("largo"); writeByte(0) },
            patch(9) { data("corto"); writeByte(0) },
            patch(5) { writeByte(7) },
            patch(5) { data("corte") },
            "no es un parche".toByteArray(),
        )
        broken.forEachIndexed { i, patch ->
            assertThrows("caso $i", IOException::class.java) { build("abcdefghij", patch) }
        }
    }

    /** Golf left the APK: the new one weighs four times less than the installed. */
    @Test fun knowsTheSizeOfTheNewApkBeforeBuildingIt() {
        val patch = patch(176) { copy(0, 176); writeByte(0) }
        assertEquals(176, UpdatePatch.targetSize(ByteArrayInputStream(patch)))
        assertThrows(IOException::class.java) { UpdatePatch.targetSize(ByteArrayInputStream(patch(0) {})) }
        assertThrows(IOException::class.java) { UpdatePatch.targetSize(ByteArrayInputStream("no".toByteArray())) }
    }

    /** Con APK reales: PATCH_OLD, PATCH_FILE y PATCH_SHA. Se omite si faltan. */
    @Test fun rebuildsRealApk() {
        val old = System.getenv("PATCH_OLD")
        assumeTrue(old != null)
        val out = File.createTempFile("anivermaru-new", ".apk")
        try {
            File(System.getenv("PATCH_FILE")!!).inputStream().use { patch ->
                out.outputStream().use { assertTrue(UpdatePatch.apply(File(old!!), patch, it) { _, _ -> true }) }
            }
            assertEquals(System.getenv("PATCH_SHA"), UpdateSecurity.sha256Hex(out))
        } finally {
            out.delete()
        }
    }

    @Test fun acceptsOnlyPatchesFromOurReleases() {
        assertTrue(UpdateSecurity.isValidPatchUrl("${UpdateSecurity.RELEASE_PREFIX}v1.14.0/a.patch"))
        assertFalse(UpdateSecurity.isValidPatchUrl("${UpdateSecurity.RELEASE_PREFIX}v1.14.0/a.apk"))
        assertFalse(UpdateSecurity.isValidPatchUrl("https://evil.example/a.patch"))
    }
}
