package com.arogyasaathi.app.core.audio

import android.content.Context
import android.media.MediaRecorder
import android.os.Build
import java.io.File

/** Records the teach-back answer. The file is deleted as soon as it is read: we never keep the patient's voice. */
class Recorder(private val ctx: Context) {
    private var recorder: MediaRecorder? = null
    private val file = File(ctx.cacheDir, "teach-back.m4a")

    fun start(): Boolean = runCatching {
        recorder = (if (Build.VERSION.SDK_INT >= 31) MediaRecorder(ctx) else @Suppress("DEPRECATION") MediaRecorder()).apply {
            setAudioSource(MediaRecorder.AudioSource.MIC)
            setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            setAudioSamplingRate(16_000)
            setAudioChannels(1)
            setOutputFile(file.path)
            prepare()
            start()
        }
        true
    }.getOrElse { recorder?.release(); recorder = null; false }

    fun stop(): ByteArray? {
        runCatching { recorder?.stop() }
        recorder?.release()
        recorder = null
        return runCatching { file.readBytes() }.getOrNull().also { file.delete() }
    }
}
