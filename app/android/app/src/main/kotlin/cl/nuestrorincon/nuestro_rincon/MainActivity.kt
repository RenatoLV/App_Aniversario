package cl.nuestrorincon.nuestro_rincon

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.net.Uri
import java.io.File
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import io.flutter.plugin.common.EventChannel
import android.os.Build
import android.view.Surface
import android.view.WindowManager

class MainActivity : FlutterActivity() {
    private var tiltSink: EventChannel.EventSink? = null
    private val sensors by lazy { getSystemService(SENSOR_SERVICE) as SensorManager }
    private val tiltListener = object : SensorEventListener {
        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        override fun onSensorChanged(event: SensorEvent) {
            val rotation = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display?.rotation ?: Surface.ROTATION_0
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay.rotation
            }
            val x = when (rotation) {
                Surface.ROTATION_90 -> -event.values[1]
                Surface.ROTATION_180 -> -event.values[0]
                Surface.ROTATION_270 -> event.values[1]
                else -> event.values[0]
            }
            tiltSink?.success(x.toDouble())
        }
    }
    private fun startTilt() {
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_GRAVITY)
            ?: sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        if (sensor == null || !sensors.registerListener(tiltListener, sensor, SensorManager.SENSOR_DELAY_GAME)) {
            tiltSink?.error("unavailable", "Sensor no disponible", null)
        }
    }
    override fun onPause() {
        sensors.unregisterListener(tiltListener)
        super.onPause()
    }
    override fun onResume() {
        super.onResume()
        if (tiltSink != null) startTilt()
    }
    private val updater by lazy { AppUpdater(applicationContext) }

    // With the screen off Android stops the app and the download with it.
    private val golf = lazy {
        UncannyDownloader(applicationContext) { busy ->
            if (busy) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }
    private var pendingAr: MethodChannel.Result? = null
    private var textureFile: File? = null
    private var backTextureFile: File? = null
    private var animatedTextureFile: File? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        updater.cleanUp()
        // Left behind when the system closed the app in the middle of an AR session.
        val yesterday = System.currentTimeMillis() - 86_400_000L
        cacheDir.listFiles { file -> file.name.startsWith("ar-") && file.lastModified() < yesterday }
            ?.forEach { it.delete() }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "anivermaru/uncanny_golf")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "status" -> result.success(golf.value.status())
                        "download" -> {
                            golf.value.start()
                            result.success(null)
                        }
                        "cancelDownload" -> {
                            golf.value.cancel()
                            result.success(null)
                        }
                        "remove" -> {
                            golf.value.remove()
                            result.success(golf.value.status())
                        }
                        "launch" -> if (golf.value.store.isReady()) {
                            startActivity(Intent(this, UncannyGolfActivity::class.java))
                            result.success(null)
                        } else {
                            result.error("missing", "Falta descargar el juego o quedó incompleto.", null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error(
                        "unavailable",
                        if (call.method == "remove") "No se pudieron borrar los datos de Golf."
                        else "No se pudo abrir el juego original.",
                        null,
                    )
                }
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "anivermaru/uncanny_golf_progress")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    golf.value.setProgressSink(events)
                }
                override fun onCancel(arguments: Any?) {
                    golf.value.setProgressSink(null)
                }
            })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "anivermaru/updates")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "version" -> {
                        @Suppress("DEPRECATION")
                        val info = packageManager.getPackageInfo(packageName, 0)
                        @Suppress("DEPRECATION")
                        val code = if (android.os.Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                        result.success(
                            mapOf(
                                "name" to info.versionName,
                                "code" to code,
                                "canInstall" to updater.canRequestPackageInstalls(),
                            ),
                        )
                    }
                    "canInstall" -> result.success(updater.canRequestPackageInstalls())
                    "openInstallSettings" -> {
                        try {
                            updater.openInstallPermissionSettings()
                            result.success(null)
                        } catch (_: Exception) {
                            result.error("settings", "No se pudieron abrir los ajustes de instalación.", null)
                        }
                    }
                    "startDownload" -> {
                        val url = call.argument<String>("url") ?: ""
                        val sha256 = call.argument<String>("sha256")
                        try {
                            updater.startDownload(url, sha256)
                            result.success(null)
                        } catch (_: Exception) {
                            result.error("url", "Descarga no válida", null)
                        }
                    }
                    "startPatch" -> {
                        try {
                            updater.startPatch(call.argument<String>("url") ?: "", call.argument<String>("sha256") ?: "")
                            result.success(null)
                        } catch (_: Exception) {
                            result.error("url", "Descarga no válida", null)
                        }
                    }
                    "cancelDownload" -> {
                        updater.cancelDownload()
                        result.success(null)
                    }
                    "installApk" -> {
                        try {
                            result.success(updater.installApk())
                        } catch (_: Exception) {
                            result.error("install", "No pudimos abrir el instalador.", null)
                        }
                    }
                    "openDownload" -> {
                        val url = call.argument<String>("url") ?: ""
                        if (!UpdateSecurity.isValidDownloadUrl(url)) {
                            result.error("url", "Descarga no válida", null)
                        } else try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                            result.success(null)
                        } catch (_: Exception) { result.error("browser", "No se pudo abrir la descarga", null) }
                    }
                    else -> result.notImplemented()
                }
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "anivermaru/update_progress")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    updater.setProgressSink(events)
                }
                override fun onCancel(arguments: Any?) {
                    updater.setProgressSink(null)
                }
            })
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "anivermaru/tilt")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    tiltSink = events
                    startTilt()
                }
                override fun onCancel(arguments: Any?) {
                    sensors.unregisterListener(tiltListener)
                    tiltSink = null
                }
            })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rincon/card_ar")
            .setMethodCallHandler { call, result ->
                if (call.method == "privacy") {
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://policies.google.com/privacy")))
                        result.success(null)
                    } catch (_: Exception) { result.error("privacy", "No se pudo abrir la política de privacidad.", null) }
                    return@setMethodCallHandler
                }
                if (call.method != "open") { result.notImplemented(); return@setMethodCallHandler }
                if (pendingAr != null) { result.error("busy", "Ya hay una sesión AR abierta.", null); return@setMethodCallHandler }
                val bytes = call.argument<ByteArray>("texture")
                val backBytes = call.argument<ByteArray>("backTexture")
                val animation = call.argument<ByteArray>("animatedTexture")
                val bounds = call.argument<List<Number>>("animatedRect")?.map { it.toFloat() }?.toFloatArray()
                if ((animation == null) != (bounds == null) ||
                    (animation?.size ?: 0) > 20_000_000 ||
                    (bounds != null && !ArtworkGeometry.validBounds(bounds))) {
                    result.error("animation", "No pudimos preparar la animación de la carta.", null)
                    return@setMethodCallHandler
                }
                if (bytes == null || bytes.size > 6_000_000 || (backBytes?.size ?: 0) > 6_000_000) {
                    result.error("texture", "No pudimos preparar la carta.", null)
                    return@setMethodCallHandler
                }
                try {
                    textureFile = File.createTempFile("ar-card-", ".png", cacheDir).apply { writeBytes(bytes) }
                    backTextureFile = backBytes?.let { content ->
                        File.createTempFile("ar-back-", ".png", cacheDir).apply { writeBytes(content) }
                    }
                    animatedTextureFile = animation?.let { content ->
                        File.createTempFile("ar-animation-", if (WebpTimeline.isWebp(content)) ".webp" else ".gif", cacheDir).apply { writeBytes(content) }
                    }
                    pendingAr = result
                    startActivityForResult(Intent(this, CameraCardActivity::class.java)
                        .putExtra("texturePath", textureFile!!.absolutePath)
                        .putExtra("backTexturePath", backTextureFile?.absolutePath)
                        .putExtra("animationPath", animatedTextureFile?.absolutePath)
                        .putExtra("animationBounds", bounds), 8421)
                } catch (e: Exception) {
                    pendingAr = null
                    textureFile?.delete()
                    backTextureFile?.delete()
                    animatedTextureFile?.delete()
                    result.error("ar", "No se pudo abrir la cámara AR.", null)
                }
            }
    }

    @Deprecated("Platform result bridge")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 8421) return
        val result = pendingAr
        pendingAr = null
        textureFile?.delete()
        textureFile = null
        backTextureFile?.delete()
        backTextureFile = null
        animatedTextureFile?.delete()
        animatedTextureFile = null
        val error = data?.getStringExtra("error")
        val path = data?.getStringExtra("photoPath")
        if (error != null) result?.error("ar", error, null)
        else if (path != null) {
            val photo = File(path)
            try { result?.success(photo.readBytes()) }
            catch (_: Exception) { result?.error("capture", "No pudimos leer la foto.", null) }
            finally { photo.delete() }
        } else result?.success(null)
    }

    override fun onDestroy() {
        updater.dispose()
        if (golf.isInitialized()) golf.value.dispose()
        super.onDestroy()
    }
}
