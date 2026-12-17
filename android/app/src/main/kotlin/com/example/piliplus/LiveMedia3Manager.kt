package com.example.piliplus

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.view.Surface
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.VideoSize
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.exoplayer.upstream.DefaultLoadErrorHandlingPolicy
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry

class LiveMedia3Manager(
    private val context: Context,
    private val textureRegistry: TextureRegistry,
    private val channel: MethodChannel,
) : MethodChannel.MethodCallHandler {

    private var player: ExoPlayer? = null
    private var textureEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var surface: Surface? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var autoRetryCount = 0
    private val maxAutoRetries = 4
    private var pendingRetryRunnable: Runnable? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> {
                val url = call.argument<String>("url")
                if (url.isNullOrEmpty()) {
                    result.error("INVALID_URL", "Live stream URL is empty", null)
                    return
                }
                val userAgent = call.argument<String>("userAgent")
                    ?: "Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36"
                val referer = call.argument<String>("referer") ?: ""
                val autoplay = call.argument<Boolean>("autoplay") ?: true
                val texId = openStream(url, userAgent, referer, autoplay)
                result.success(texId)
            }
            "play" -> {
                player?.playWhenReady = true
                player?.play()
                result.success(null)
            }
            "pause" -> {
                player?.playWhenReady = false
                player?.pause()
                result.success(null)
            }
            "setVolume" -> {
                val vol = call.argument<Double>("volume")?.toFloat() ?: 1.0f
                player?.volume = vol.coerceIn(0f, 1f)
                result.success(null)
            }
            "dispose" -> {
                dispose()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun openStream(
        url: String,
        userAgent: String,
        referer: String,
        autoplay: Boolean,
    ): Long {
        dispose()
        autoRetryCount = 0

        val entry = textureRegistry.createSurfaceTexture()
        textureEntry = entry
        val surf = Surface(entry.surfaceTexture())
        surface = surf

        val httpFactory = DefaultHttpDataSource.Factory()
            .setUserAgent(userAgent)
            .setAllowCrossProtocolRedirects(true)
            .setConnectTimeoutMs(10000)
            .setReadTimeoutMs(12000)

        val headers = mutableMapOf<String, String>()
        if (referer.isNotEmpty()) {
            headers["Referer"] = referer
            headers["Origin"] = referer.trimEnd('/')
        }
        if (headers.isNotEmpty()) {
            httpFactory.setDefaultRequestProperties(headers)
        }

        val loadControl = DefaultLoadControl.Builder()
            .setBufferDurationsMs(3000, 15000, 350, 600)
            .setPrioritizeTimeOverSizeThresholds(true)
            .build()

        val mediaSourceFactory = DefaultMediaSourceFactory(httpFactory)
            .setLoadErrorHandlingPolicy(DefaultLoadErrorHandlingPolicy(6))

        val audioAttrs = AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA)
            .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
            .build()

        val exo = ExoPlayer.Builder(context)
            .setMediaSourceFactory(mediaSourceFactory)
            .setLoadControl(loadControl)
            .setAudioAttributes(audioAttrs, true)
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_NETWORK)
            .build()

        exo.setVideoSurface(surf)
        exo.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(playbackState: Int) {
                if (playbackState == Player.STATE_READY) {
                    autoRetryCount = 0
                }
                notifyState(exo, playbackState)
            }

            override fun onIsPlayingChanged(isPlaying: Boolean) {
                notifyState(exo, exo.playbackState)
            }

            override fun onVideoSizeChanged(videoSize: VideoSize) {
                if (videoSize.width > 0 && videoSize.height > 0) {
                    entry.surfaceTexture().setDefaultBufferSize(videoSize.width, videoSize.height)
                    mainHandler.post {
                        channel.invokeMethod(
                            "onVideoSize",
                            mapOf("width" to videoSize.width, "height" to videoSize.height),
                        )
                    }
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                if (error.errorCode == PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW) {
                    exo.seekToDefaultPosition()
                    exo.prepare()
                    return
                }
                if (autoRetryCount < maxAutoRetries) {
                    autoRetryCount += 1
                    val r = Runnable {
                        if (player === exo) {
                            exo.prepare()
                            exo.playWhenReady = autoplay
                        }
                    }
                    pendingRetryRunnable = r
                    mainHandler.postDelayed(r, 500L * autoRetryCount)
                    return
                }
                mainHandler.post {
                    channel.invokeMethod(
                        "onError",
                        mapOf("message" to (error.localizedMessage ?: error.errorCodeName)),
                    )
                }
            }
        })

        val mediaItemBuilder = MediaItem.Builder().setUri(url)
val liveConfig = MediaItem.LiveConfiguration.Builder()
    .setTargetOffsetMs(2500L)
.setMinOffsetMs(1200L)
.setMaxOffsetMs(6000L)
.setMinPlaybackSpeed(0.97f)
.setMaxPlaybackSpeed(1.04f)
.build()
mediaItemBuilder.setLiveConfiguration(liveConfig)
        if (url.contains(".m3u8", ignoreCase = true) || url.contains("hls", ignoreCase = true)) {
            mediaItemBuilder.setMimeType(MimeTypes.APPLICATION_M3U8)
        }
        exo.setMediaItem(mediaItemBuilder.build())
        exo.playWhenReady = autoplay
        exo.prepare()
        player = exo
        return entry.id()
    }

    private fun notifyState(exo: ExoPlayer, state: Int) {
        val buffering = state == Player.STATE_BUFFERING
        val playing = exo.isPlaying
        val ready = state == Player.STATE_READY
        mainHandler.post {
            channel.invokeMethod(
                "onStateChanged",
                mapOf("buffering" to buffering, "playing" to playing, "ready" to ready),
            )
        }
    }

    fun dispose() {
        pendingRetryRunnable?.let { mainHandler.removeCallbacks(it) }
        pendingRetryRunnable = null
        player?.release()
        player = null
        surface?.release()
        surface = null
        textureEntry?.release()
        textureEntry = null
    }
}
