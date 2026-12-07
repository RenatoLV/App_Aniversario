package cl.nuestrorincon.nuestro_rincon

import java.io.File
import org.junit.Assert.*
import org.junit.Test

class AppUpdaterTest {
    @Test fun validatesReleaseDownloadUrlsAndSha256() {
        assertTrue(UpdateSecurity.isValidDownloadUrl("${UpdateSecurity.RELEASE_PREFIX}v1.12.0/Anivermaru-1.12.0-arm64.apk"))
        assertFalse(UpdateSecurity.isValidDownloadUrl("https://evil.example/app.apk"))
        assertFalse(UpdateSecurity.isValidDownloadUrl("${UpdateSecurity.RELEASE_PREFIX}v1.12.0/update.json"))
        assertTrue(UpdateSecurity.isValidSha256(null))
        assertTrue(UpdateSecurity.isValidSha256(""))
        assertTrue(UpdateSecurity.isValidSha256("a".repeat(64)))
        assertFalse(UpdateSecurity.isValidSha256("xyz"))
    }

    @Test fun computesExactFileSha256Digest() {
        val temp = File.createTempFile("anivermaru-hash", ".bin")
        try {
            temp.writeBytes("hola-michi".toByteArray())
            val digest = UpdateSecurity.sha256Hex(temp)
            assertEquals(64, digest.length)
            assertEquals(digest, UpdateSecurity.sha256Hex(temp))
        } finally {
            temp.delete()
        }
    }
}
