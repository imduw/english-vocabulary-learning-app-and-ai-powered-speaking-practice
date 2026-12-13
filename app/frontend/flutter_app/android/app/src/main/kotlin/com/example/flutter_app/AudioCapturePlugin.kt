package com.example.flutter_app

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

/**
 * Streams raw PCM16 from the microphone to Dart. It prefers 16 kHz mono and
 * reports the format actually opened; Dart converts when it differs.
 */
class AudioCapturePlugin(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val methods = MethodChannel(messenger, "lexi/audio_capture")
    private val events = EventChannel(messenger, "lexi/audio_capture/events")
    private val main = Handler(Looper.getMainLooper())
    private val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private var sink: EventChannel.EventSink? = null
    private var record: AudioRecord? = null
    private var reader: Thread? = null
    @Volatile private var reading = false
    private var bufferBytes = 0
    private var focusRequest: AudioFocusRequest? = null

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change < 0) main.post { if (record != null) sink?.success("interrupted") }
    }

    init {
        methods.setMethodCallHandler(this)
        events.setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "start" -> result.success(start())
                "pause" -> {
                    stopReading()
                    result.success(null)
                }
                "resume" -> {
                    startReading()
                    result.success(null)
                }
                "stop" -> {
                    release()
                    // Queued behind the last audio chunk so Dart receives it first.
                    main.post { result.success(null) }
                }
                else -> result.notImplemented()
            }
        } catch (error: Exception) {
            release()
            result.error("recorder_unavailable", "Cannot use the microphone", null)
        }
    }

    fun dispose() {
        release()
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
    }

    private fun start(): Map<String, Int> {
        check(
            Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
                PackageManager.PERMISSION_GRANTED,
        ) { "RECORD_AUDIO not granted" }
        release()
        check(requestFocus()) { "Audio focus refused" }
        val (opened, format) = open()
        record = opened
        startReading()
        return format
    }

    /** 16 kHz mono first; 44.1 kHz is the only rate every device guarantees. */
    private fun open(): Pair<AudioRecord, Map<String, Int>> {
        for (rate in intArrayOf(16000, 48000, 44100)) {
            for (mask in intArrayOf(AudioFormat.CHANNEL_IN_MONO, AudioFormat.CHANNEL_IN_STEREO)) {
                val minimum = AudioRecord.getMinBufferSize(rate, mask, AudioFormat.ENCODING_PCM_16BIT)
                if (minimum <= 0) continue
                val channels = if (mask == AudioFormat.CHANNEL_IN_MONO) 1 else 2
                // 100 ms per read keeps latency low without busy looping.
                val chunk = rate / 10 * channels * 2
                val candidate = try {
                    AudioRecord(
                        MediaRecorder.AudioSource.VOICE_RECOGNITION,
                        rate,
                        mask,
                        AudioFormat.ENCODING_PCM_16BIT,
                        maxOf(minimum, chunk * 2),
                    )
                } catch (error: IllegalArgumentException) {
                    continue
                }
                if (candidate.state != AudioRecord.STATE_INITIALIZED) {
                    candidate.release()
                    continue
                }
                bufferBytes = chunk
                return candidate to mapOf(
                    "sampleRate" to candidate.sampleRate,
                    "channels" to candidate.channelCount,
                )
            }
        }
        error("No supported recording format")
    }

    private fun startReading() {
        val active = record ?: error("Not started")
        if (reading) return
        active.startRecording()
        check(active.recordingState == AudioRecord.RECORDSTATE_RECORDING) { "Microphone busy" }
        reading = true
        reader = thread(name = "lexi-audio-capture") {
            val buffer = ByteArray(bufferBytes)
            while (reading) {
                val read = active.read(buffer, 0, buffer.size)
                if (read > 0) {
                    val chunk = buffer.copyOf(read)
                    main.post { sink?.success(chunk) }
                } else if (read < 0 && reading) {
                    reading = false
                    main.post { sink?.success("error") }
                }
            }
        }
    }

    private fun stopReading() {
        reading = false
        // stop() unblocks a pending read before the thread is joined.
        record?.let { if (it.recordingState == AudioRecord.RECORDSTATE_RECORDING) it.stop() }
        reader?.join(500)
        reader = null
    }

    private fun release() {
        try {
            stopReading()
        } finally {
            record?.release()
            record = null
            abandonFocus()
        }
    }

    private fun requestFocus(): Boolean {
        val status = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                .setOnAudioFocusChangeListener(focusListener)
                .build()
            focusRequest = request
            audioManager.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audioManager.requestAudioFocus(
                focusListener,
                AudioManager.STREAM_VOICE_CALL,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE,
            )
        }
        return status == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun abandonFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            audioManager.abandonAudioFocus(focusListener)
        }
    }
}
