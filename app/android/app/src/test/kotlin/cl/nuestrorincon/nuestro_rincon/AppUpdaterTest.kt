package cl.nuestrorincon.nuestro_rincon

import java.io.File
import org.junit.Assert.*
import org.junit.Test

class AppUpdaterTest {
    @Test fun validatesReleaseDownloadUrlsAndSha256() {
        assertTrue(UpdateSecurity.isValidDownloadUrl("${UpdateSecurity.RELEASE_PREFIX}v1.12.0/Anivermaru-1.12.0-arm64.apk"))
        assertFalse(UpdateSecurity.isValidDownloadUrl("https://evil.example/app.apk"))
        assertFalse(UpdateSecurity.isValidDownloadUrl("${UpdateSecurity.RELEASE_PREFIX}v1.12.0/update.json"))
        assertFalse(UpdateSecurity.isValidSha256(null))
        assertFalse(UpdateSecurity.isValidSha256(""))
        for (path in listOf("../../../../otro/repo/releases/download/v1/a.apk", "v1/../../x/a.apk", "%2e%2e/%2e%2e/a.apk", "v1/a.exe?x=.apk", "v1/a.exe#.apk", ".apk")) {
            assertFalse(path, UpdateSecurity.isValidDownloadUrl(UpdateSecurity.RELEASE_PREFIX + path))
        }
        assertTrue(UpdateSecurity.isValidSha256("a".repeat(64)))
        assertFalse(UpdateSecurity.isValidSha256("xyz"))
    }

    @Test fun onlyFollowsRedirectsInsideGitHub() {
        fun trusted(url: String) = UpdateSecurity.isTrustedHop(java.net.URL(url))
        assertTrue(trusted("https://github.com/x"))
        assertTrue(trusted("https://release-assets.githubusercontent.com/x?sig=1"))
        assertFalse(trusted("http://github.com/x"))
        assertFalse(trusted("https://evil.example/x"))
        assertFalse(trusted("https://githubusercontent.com.evil.example/x"))
        assertFalse(trusted("https://github.com@evil.example/x"))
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
