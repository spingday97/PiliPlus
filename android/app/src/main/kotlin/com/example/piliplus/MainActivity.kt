package com.example.piliplus

import android.content.Intent
import android.content.ComponentName
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.view.WindowManager.LayoutParams
import com.ryanheise.audioservice.AudioService
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.net.Uri
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.view.PixelCopy
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import java.io.ByteArrayOutputStream

class MainActivity : AudioServiceActivity() {
    private var lifecycleChannel: MethodChannel? = null
    private var liveMedia3Manager: LiveMedia3Manager? = null
    private var voiceRecorderManager: VoiceRecorderManager? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        lifecycleChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "piliplus/lifecycle",
        )
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "piliplus/install",
        ).setMethodCallHandler { call, result ->
            if (call.method == "installApk") {
                val filePath = call.argument<String>("filePath")
                if (filePath.isNullOrEmpty()) {
                    result.error("INVALID_PATH", "APK file path is empty", null)
                    return@setMethodCallHandler
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                    !packageManager.canRequestPackageInstalls()
                ) {
                    val intent = Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName"),
                    ).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(false)
                    return@setMethodCallHandler
                }
                val file = File(filePath)
                if (!file.exists()) {
                    result.error("FILE_NOT_FOUND", "APK file not found", null)
                    return@setMethodCallHandler
                }
                val uri = FileProvider.getUriForFile(
                    this,
                    "$packageName.fileprovider",
                    file,
                )
                val intent = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, "application/vnd.android.package-archive")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                startActivity(intent)
                result.success(true)
} else if (call.method == "setAppIcon") {
val alias = call.argument<String>("alias") ?: "LauncherDefault"
val aliases = listOf(
"LauncherDefault",
"LauncherSlate",
"LauncherCoral",
"LauncherCeramic",
"LauncherOled",
)
if (!aliases.contains(alias)) {
result.error("INVALID_ALIAS", "Unknown icon alias", null)
return@setMethodCallHandler
}
for (name in aliases) {
val state = if (name == alias) {
PackageManager.COMPONENT_ENABLED_STATE_ENABLED
} else {
PackageManager.COMPONENT_ENABLED_STATE_DISABLED
}
packageManager.setComponentEnabledSetting(
ComponentName(this@MainActivity, "$packageName.$name"),
state,
PackageManager.DONT_KILL_APP,
)
}
result.success(true)
} else if (call.method == "getAnimatorDurationScale") {
            val scale = android.provider.Settings.Global.getFloat(
                contentResolver,
                android.provider.Settings.Global.ANIMATOR_DURATION_SCALE,
                1.0f
                ).toDouble()
            result.success(scale)
            } else {
                result.notImplemented()
            }
        }

        val media3Channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "piliplus/live_media3"
        )
        liveMedia3Manager = LiveMedia3Manager(
            this,
            flutterEngine.renderer,
            media3Channel,
        ).also { media3Channel.setMethodCallHandler(it) }
        voiceRecorderManager = VoiceRecorderManager(this).also {
            MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                "piliplus/voice_recorder",
            ).setMethodCallHandler(it)
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "piliplus/screen_capture",
        ).setMethodCallHandler { call, result ->
            if (call.method == "captureWindow") {
                captureWindowJpeg(result)
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (AndroidHelper.isFoldable) {
            AndroidHelper.ToDart.onConfigurationChanged?.run()
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes.layoutInDisplayCutoutMode =
                LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        AndroidHelper.ToDart.onUserLeaveHint?.run()
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration?,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        AndroidHelper.isPipMode = isInPictureInPictureMode
    }

    override fun onDestroy() {
        if (!isChangingConfigurations) {
            lifecycleChannel?.invokeMethod("onDestroy", null)
            stopService(Intent(this, AudioService::class.java))
            liveMedia3Manager?.dispose()
            voiceRecorderManager?.dispose()
        }
        super.onDestroy()
    }

    private fun findLargestSurfaceView(root: View): SurfaceView? {
        var best: SurfaceView? = null
        var bestArea = 0
        fun walk(v: View) {
            if (v is SurfaceView && v.visibility == View.VISIBLE && v.width > 0 && v.height > 0) {
                val surf = v.holder?.surface
                if (surf != null && surf.isValid) {
                    val area = v.width * v.height
                    if (area > bestArea) {
                        bestArea = area
                        best = v
                    }
                }
            }
            if (v is ViewGroup) {
                for (i in 0 until v.childCount) {
                    walk(v.getChildAt(i))
                }
            }
        }
        walk(root)
        return best
    }

    private fun captureWindowJpeg(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success(null)
            return
        }
        val view = window?.decorView ?: run {
            result.success(null)
            return
        }
        val surfaceView = findLargestSurfaceView(view)
        val w = surfaceView?.width?.takeIf { it > 0 } ?: view.width
        val h = surfaceView?.height?.takeIf { it > 0 } ?: view.height
        if (w <= 0 || h <= 0) {
            result.success(null)
            return
        }
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val listener = PixelCopy.OnPixelCopyFinishedListener { copyResult ->
            if (copyResult == PixelCopy.SUCCESS) {
                Thread {
                    try {
                        val maxSide = 960
                        val scaled = if (w > maxSide || h > maxSide) {
                            val ratio = maxSide.toFloat() / maxOf(w, h).toFloat()
                            val tw = maxOf(1, (w * ratio).toInt())
                            val th = maxOf(1, (h * ratio).toInt())
                            Bitmap.createScaledBitmap(bitmap, tw, th, true)
                        } else {
                            bitmap
                        }
                        val out = ByteArrayOutputStream()
                        scaled.compress(Bitmap.CompressFormat.JPEG, 82, out)
                        if (scaled !== bitmap) scaled.recycle()
                        bitmap.recycle()
                        val bytes = out.toByteArray()
                        runOnUiThread { result.success(bytes) }
                    } catch (_: Throwable) {
                        bitmap.recycle()
                        runOnUiThread { result.success(null) }
                    }
                }.start()
            } else {
                bitmap.recycle()
                result.success(null)
            }
        }
        try {
            val handler = Handler(Looper.getMainLooper())
            if (surfaceView != null) {
                PixelCopy.request(surfaceView, bitmap, listener, handler)
            } else {
                PixelCopy.request(window, bitmap, listener, handler)
            }
        } catch (_: Throwable) {
            bitmap.recycle()
            result.success(null)
        }
    }
}
