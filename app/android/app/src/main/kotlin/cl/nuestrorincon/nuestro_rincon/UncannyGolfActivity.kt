package cl.nuestrorincon.nuestro_rincon

import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.content.pm.ActivityInfo
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.WindowManager
import androidx.activity.OnBackPressedCallback
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import android.view.View
import android.widget.FrameLayout
import org.godotengine.godot.GodotActivity
import org.godotengine.godot.Godot

/** Runs the original Godot scenes in their own process; no Flutter redrawing. */
class UncannyGolfActivity : GodotActivity() {
    override fun getGodotAppLayout() = R.layout.uncanny_golf
    override fun getCommandLine() = mutableListOf(
        // The pack is a real file. The scene is not inside it: Godot looks for
        // `res://` files in the pack and then among the assets of the APK.
        "--main-pack", store.file.path, "--rendering-method", "gl_compatibility",
        "res://uncanny/mobile_landscape.tscn"
    )

    private val store by lazy { UncannyStore.of(this) }
    private lateinit var game: FrameLayout
    override fun onCreate(savedInstanceState: Bundle?) {
        if (!store.isReady()) {
            // Android can bring this screen back after the pack was removed.
            // GodotActivity.onCreate would start the engine without a game.
            finish()
            android.os.Process.killProcess(android.os.Process.myPid())
            return
        }
        super.onCreate(savedInstanceState)
        game = findViewById(org.godotengine.godot.R.id.godot_fragment_container)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
        enterFullscreen()
        keepClearOfCutout()
        // Godot handles direct aiming; only translucent buttons intercept touches.
        bindKey(R.id.ucg_overlay_pause, KeyEvent.KEYCODE_ESCAPE)
        bindKey(R.id.ucg_overlay_retry, KeyEvent.KEYCODE_R)
        bindKey(R.id.ucg_overlay_parry, KeyEvent.KEYCODE_SHIFT_LEFT)
        bindKey(R.id.ucg_overlay_exit, KeyEvent.KEYCODE_F10)
        // Android 13+ predictive back otherwise backgrounds the task without
        // reaching GodotActivity's legacy onBackPressed implementation.
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() = sendKey(KeyEvent.KEYCODE_ESCAPE)
        })
    }

    /** In landscape the notch or camera hole would cover the side buttons. */
    private fun keepClearOfCutout() {
        val left = findViewById<View>(R.id.ucg_overlay_left)
        val right = findViewById<View>(R.id.ucg_overlay_right)
        ViewCompat.setOnApplyWindowInsetsListener(left.parent as View) { _, insets ->
            // The bars only pass by on a swipe: they must not move the buttons.
            val cutout = insets.getInsets(WindowInsetsCompat.Type.displayCutout())
            left.translationX = cutout.left.toFloat()
            right.translationX = -cutout.right.toFloat()
            insets
        }
    }

    override fun onDestroy() {
        val closing = isFinishing
        super.onDestroy()
        // However it was closed: Godot cannot start twice in one process.
        if (closing) android.os.Process.killProcess(android.os.Process.myPid())
    }

    override fun onGodotForceQuit(instance: Godot) {
        // Only closes this screen. Its process ends in onDestroy, once Android
        // has gone back to the Flutter task: killing it here cut that short.
        runOnUiThread { finish() }
    }

    override fun onGodotMainLoopStarted() {
        runOnUiThread {
            requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
            enterFullscreen()
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) window.decorView.postDelayed({ enterFullscreen() }, 300)
    }

    private fun enterFullscreen() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            hide(WindowInsetsCompat.Type.systemBars())
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
    }

    /** The key lasts as long as the finger; accessibility clicks send a short one. */
    @Suppress("ClickableViewAccessibility")
    private fun bindKey(id: Int, code: Int) {
        findViewById<View>(id).apply {
            setOnClickListener { sendKey(code) }
            setOnTouchListener { view, event ->
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        view.isPressed = true
                        // A quick second tap: the first release is still waiting
                        // and would let go of this one.
                        releases.remove(code)?.let {
                            game.removeCallbacks(it)
                            key(code, false)
                        }
                        key(code, true)
                    }
                    MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                        view.isPressed = false
                        // Never shorter than a physics frame.
                        val held = event.eventTime - event.downTime
                        release(code, (60 - held).coerceAtLeast(0))
                    }
                }
                true
            }
        }
    }

    private fun key(code: Int, down: Boolean) {
        val now = SystemClock.uptimeMillis()
        val input = godot?.renderView?.inputHandler ?: return
        val action = if (down) KeyEvent.ACTION_DOWN else KeyEvent.ACTION_UP
        val event = KeyEvent(now, now, action, code, 0)
        if (down) input.onKeyDown(code, event) else input.onKeyUp(code, event)
    }

    private fun sendKey(code: Int) {
        key(code, true)
        release(code, 60)
    }

    private val releases = mutableMapOf<Int, Runnable>()

    private fun release(code: Int, delay: Long) {
        releases.remove(code)?.let(game::removeCallbacks)
        val up = Runnable {
            releases.remove(code)
            key(code, false)
        }
        releases[code] = up
        game.postDelayed(up, delay)
    }
}
