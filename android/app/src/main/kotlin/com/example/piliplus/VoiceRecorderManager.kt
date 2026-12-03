package com.example.piliplus

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.MediaRecorder
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class VoiceRecorderManager(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    private var recorder: MediaRecorder? = null
    private var outputFile: File? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> {
                val granted = ContextCompat.checkSelfPermission(
                    activity,
                    Manifest.permission.RECORD_AUDIO,
                ) == PackageManager.PERMISSION_GRANTED
                if (!granted) {
                    ActivityCompat.requestPermissions(
                        activity,
                        arrayOf(Manifest.permission.RECORD_AUDIO),
                        10086,
                    )
                    result.success(false)
                    return
                }
                result.success(startRecording())
            }
            "stop" -> result.success(stopRecording(deleteFile = false))
            "cancel" -> {
                stopRecording(deleteFile = true)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun startRecording(): Boolean {
        stopRecording(deleteFile = true)
        return try {
            val file = File(activity.cacheDir, "ai_voice_cmd_${System.currentTimeMillis()}.m4a")
            outputFile = file
            val mr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(activity)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            mr.setAudioSource(MediaRecorder.AudioSource.VOICE_RECOGNITION)
            mr.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            mr.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            mr.setAudioSamplingRate(16000)
            mr.setAudioEncodingBitRate(64000)
            mr.setMaxDuration(30000)
            mr.setOutputFile(file.absolutePath)
            mr.prepare()
            mr.start()
            recorder = mr
            true
        } catch (_: Throwable) {
            stopRecording(deleteFile = true)
            false
        }
    }

    private fun stopRecording(deleteFile: Boolean): String? {
        val mr = recorder
        recorder = null
        var valid = false
        if (mr != null) {
            try {
                mr.stop()
                valid = true
            } catch (_: Throwable) {
            } finally {
                try {
                    mr.release()
                } catch (_: Throwable) {}
            }
        }
        val f = outputFile
        if (deleteFile || !valid || f == null || !f.exists() || f.length() < 800) {
            try {
                f?.delete()
            } catch (_: Throwable) {}
            outputFile = null
            return null
        }
        val path = f.absolutePath
        outputFile = null
        return path
    }

    fun dispose() {
        stopRecording(deleteFile = true)
    }
}
