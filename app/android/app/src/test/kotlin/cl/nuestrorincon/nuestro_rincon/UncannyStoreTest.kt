package cl.nuestrorincon.nuestro_rincon

import java.io.ByteArrayInputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.security.MessageDigest
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class UncannyStoreTest {
    @get:Rule val folder = TemporaryFolder()

    private val game = ByteArray(700_000) { (it * 7).toByte() }
    private val url = "${UpdateSecurity.RELEASE_PREFIX}uncanny/uncanny-mobile.pck"
    private val pack = UncannyPack(game.size.toLong(), hash(game), url)
    private val dir by lazy { File(folder.root, "uncanny") }

    private fun hash(bytes: ByteArray) =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }

    private fun store(free: Long = Long.MAX_VALUE) = UncannyStore(dir, pack) { free }

    private fun remote(from: Long, bytes: ByteArray = game) = UncannyStore.Remote(
        ByteArrayInputStream(bytes, from.toInt(), bytes.size - from.toInt()), bytes.size - from, from > 0,
    )

    /** The connection drops after [limit] bytes. */
    private fun broken(limit: Int): (Long) -> UncannyStore.Remote = { _ ->
        val head = ByteArrayInputStream(game, 0, limit)
        UncannyStore.Remote(object : InputStream() {
            override fun read() = head.read().also { if (it < 0) throw IOException("corte") }
            override fun read(b: ByteArray, off: Int, len: Int) =
                head.read(b, off, len).also { if (it < 0) throw IOException("corte") }
        }, game.size.toLong(), false)
    }

    private fun UncannyStore.run(open: (Long) -> UncannyStore.Remote, cancelled: () -> Boolean = { false }) =
        download(cancelled, open) { _, _ -> }

    @Test fun savesTheVerifiedGameAndRecognizesItLater() {
        val stages = mutableSetOf<UncannyStore.Stage>()
        assertFalse(store().isReady())
        assertTrue(store().download({ false }, { remote(it) }) { stage, _ -> stages += stage })
        assertEquals(UncannyStore.Stage.entries.toSet(), stages)
        // Another version of the app, or the process of the game.
        assertTrue(store().isReady())
        assertArrayEquals(game, store().file.readBytes())
        assertTrue(store().run({ throw AssertionError("ya estaba") }))
    }

    @Test fun continuesWhereTheConnectionDropped() {
        assertThrows(IOException::class.java) { store().run(broken(300_000)) }
        assertFalse(store().isReady())
        assertEquals(300_000, store().partial)
        var asked = -1L
        assertTrue(store().run({ asked = it; remote(it) }))
        assertEquals(300_000, asked)
        assertTrue(store().isReady())
        assertEquals(0, store().partial)
    }

    @Test fun startsOverWhenTheServerSendsEverythingAgain() {
        assertThrows(IOException::class.java) { store().run(broken(300_000)) }
        assertTrue(store().run({ remote(0) }))
        assertArrayEquals(game, store().file.readBytes())
    }

    @Test fun cancellingNeverLeavesAPlayableFile() {
        var checks = 0
        assertFalse(store().run({ remote(it) }, cancelled = { ++checks > 1 }))
        assertFalse(store().file.exists())
        assertTrue(store().partial > 0)
        store().remove()
        assertEquals(0, store().partial)
    }

    @Test fun rejectsAnotherContentOrSize() {
        val other = game.copyOf().also { it[5] = 99 }
        assertThrows(UncannyStore.Damaged::class.java) { store().run({ remote(it, other) }) }
        assertFalse(store().file.exists())
        assertEquals("lo dañado no se reanuda", 0, store().partial)
        assertThrows(IOException::class.java) { store().run({ remote(it, game + 1) }) }
        assertFalse(store().isReady())
    }

    @Test fun aChangedOrUnsealedFileDoesNotOpen() {
        store().run({ remote(it) })
        val file = store().file
        file.writeBytes(game.copyOf(500))
        assertFalse("tamaño", store().isReady())
        file.writeBytes(game.copyOf().also { it[5] = 99 })
        file.setLastModified(1_000_000)
        assertFalse("otro archivo del mismo tamaño", store().isReady())
        // Closed right after the rename: it is checked again, not downloaded.
        file.writeBytes(game)
        File(dir, "uncanny-mobile.ok").delete()
        assertFalse(store().isReady())
        assertTrue(store().run({ throw AssertionError("no debe bajar") }))
        assertTrue(store().isReady())
    }

    @Test fun asksOnlyForTheSpaceThatIsMissing() {
        val spare = ReleaseDownload.SPARE_BYTES
        val full = assertThrows(UncannyStore.NoSpace::class.java) { store(free = 10).run({ remote(it) }) }
        assertEquals(game.size + spare, full.needed)
        assertThrows(IOException::class.java) { store().run(broken(300_000)) }
        assertTrue(store(free = game.size - 300_000 + spare).run({ remote(it) }))
    }

    @Test fun removeFreesEverything() {
        store().run({ remote(it) })
        store().remove()
        assertFalse(store().isReady())
        assertEquals(0, dir.listFiles()!!.size)
    }

    @Test fun onlyAcceptsPacksFromOurReleases() {
        assertTrue(UpdateSecurity.isValidPackUrl(url))
        for (bad in listOf("https://evil.example/a.pck", "${UpdateSecurity.RELEASE_PREFIX}v1/a.apk", "${UpdateSecurity.RELEASE_PREFIX}../a.pck", url.replace("https", "http"))) {
            assertFalse(bad, UpdateSecurity.isValidPackUrl(bad))
            assertThrows(IllegalArgumentException::class.java) { UncannyPack(1, "a".repeat(64), bad) }
        }
        assertThrows(IllegalArgumentException::class.java) { UncannyPack(1, "abc", url) }
    }

    @Test fun readsTheManifestOfTheRepository() {
        val pack = UncannyPack.parse(File("../../tool/uncanny_pack.json").readText())
        assertEquals(553_807_328, pack.bytes)
        assertEquals(64, pack.sha256.length)
    }
}
