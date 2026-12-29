package com.example.liva

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.zip.GZIPInputStream
import kotlin.concurrent.thread

/** Microphone (16 kHz mono PCM16) and model files for the offline engine. */
class VoiceChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private var permission: MethodChannel.Result? = null
    private var recorder: AudioRecord? = null
    private var worker: Thread? = null
    @Volatile private var recording = false
    @Volatile private var level = 0.0
    private val pcm get() = File(activity.cacheDir, "voice.pcm")
    private val main = Handler(Looper.getMainLooper())

    init {
        MethodChannel(messenger, "com.example.liva/voice").setMethodCallHandler { call, result ->
            when (call.method) {
                "request" -> request(result)
                "start" -> try {
                    start()
                    result.success(null)
                } catch (e: Exception) {
                    result.error("MIC", e.message, null)
                }
                "level" -> result.success(level)
                "stop" -> {
                    stop()
                    result.success(pcm.path)
                }
                "cancel" -> {
                    stop()
                    pcm.delete()
                    result.success(null)
                }
                "models" -> thread {
                    try {
                        val files = mapOf("asr" to unpack("fa_tzf.bin", "fa.tzf"), "vad" to unpack("vad_onnx.bin", "vad.onnx"))
                        main.post { result.success(files) }
                    } catch (e: Exception) {
                        main.post { result.error("MODEL", e.message, null) }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun granted() =
        activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    private fun request(result: MethodChannel.Result) {
        if (granted()) return result.success(true)
        permission?.success(false)
        permission = result
        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQUEST)
    }

    fun onPermission(code: Int) {
        if (code != REQUEST) return
        permission?.success(granted())
        permission = null
    }

    @Suppress("MissingPermission")
    private fun start() {
        stop()
        val min = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val r = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION, RATE,
            AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(min, 8192),
        )
        check(r.state == AudioRecord.STATE_INITIALIZED) { "microphone unavailable" }
        r.startRecording()
        recorder = r
        recording = true
        worker = thread {
            val buffer = ByteArray(4096)
            var total = 0
            pcm.outputStream().use { out ->
                // Stops by itself after two minutes.
                while (recording && total < RATE * 2 * 120) {
                    val n = r.read(buffer, 0, buffer.size)
                    if (n <= 0) break
                    out.write(buffer, 0, n)
                    var peak = 0
                    for (i in 0 until n - 1 step 2) {
                        val sample = ((buffer[i + 1].toInt() shl 8) or (buffer[i].toInt() and 0xff)).toShort()
                        peak = maxOf(peak, kotlin.math.abs(sample.toInt()))
                    }
                    level = kotlin.math.sqrt(peak / 32768.0)
                    total += n
                }
            }
        }
    }

    fun stop() {
        recording = false
        worker?.join()
        worker = null
        recorder?.let {
            it.stop()
            it.release()
        }
        recorder = null
    }

    /** Models ship gzipped in the APK and are unpacked once. */
    @Synchronized
    private fun unpack(asset: String, name: String): String {
        val out = File(activity.filesDir, "voice_v1/$name")
        if (!out.exists()) {
            out.parentFile!!.mkdirs()
            val part = File(out.path + ".part")
            GZIPInputStream(activity.assets.open("voice/$asset")).use { input ->
                part.outputStream().use { input.copyTo(it) }
            }
            check(part.renameTo(out)) { "cannot save the model" }
        }
        return out.path
    }

    private companion object {
        const val RATE = 16000
        const val REQUEST = 72
    }
}
